# Amethyst idle benchmark. Run in an elevated PowerShell on the SAME VM, before and after the
# playbook, under the same conditions (see the checklist in AUDIT-AND-TESTING.md):
#
#   powershell -ExecutionPolicy Bypass -File .\Measure.ps1 -Label before
#   powershell -ExecutionPolicy Bypass -File .\Measure.ps1 -Label after
#   powershell -ExecutionPolicy Bypass -File .\Measure.ps1 -Compare before.json,after.json
#
# Memory is reported the way Task Manager does, separating categories so that caching does not
# masquerade as savings:
#   InUseMB       = Total - Available        (Available = free + zero + STANDBY cache)
#   CommittedMB   = commit charge            (what processes have actually reserved)
#   StandbyMB     = cache, freely reclaimable (NOT counted as used)
#   CompressedMB  = Memory Compression store working set (already included in In use)
# Idle settle: waits until the system has been up -SettleMinutes and then samples 5 times over
# -SampleSeconds, reporting the median, so one-off spikes do not skew the result.
param(
    [string]$Label = 'run',
    [int]$SettleMinutes = 10,
    [int]$SampleSeconds = 60,
    [string]$OutDir = (Join-Path $env:PUBLIC 'Documents\AmethystBench'),
    [string[]]$Compare
)
$ErrorActionPreference = 'Stop'

function Get-Median([double[]]$v) { $s = $v | Sort-Object; $n = $s.Count; if ($n % 2) { $s[[int][math]::Floor($n/2)] } else { ($s[$n/2-1] + $s[$n/2]) / 2 } }

if ($Compare) {
    # powershell.exe -File passes "a.json,b.json" as ONE string; split it.
    $Compare = @($Compare | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    if ($Compare.Count -ne 2) { throw 'Use -Compare before.json,after.json' }
    $a = Get-Content $Compare[0] -Raw | ConvertFrom-Json
    $b = Get-Content $Compare[1] -Raw | ConvertFrom-Json
    if ($a.Build -ne $b.Build) { Write-Warning "Different Windows builds ($($a.Build) vs $($b.Build)) - results are not comparable." }
    if ($a.TotalMB -ne $b.TotalMB) { Write-Warning "Different RAM sizes ($($a.TotalMB) vs $($b.TotalMB) MB) - results are not comparable." }
    $rows = foreach ($k in 'InUseMB','CommittedMB','StandbyMB','CompressedMB','Processes','SvchostProcesses','RunningServices','StartupEntries','CpuIdlePercentBusy','BootTimeMs') {
        $x = $a.$k; $y = $b.$k
        [pscustomobject]@{ Metric = $k; Before = $x; After = $y
            Change = if ($null -ne $x -and $null -ne $y) { '{0:+#;-#;0}' -f ([double]$y - [double]$x) } else { 'n/a' }
            Percent = if ($x -and $null -ne $y) { '{0:+0.0;-0.0;0}%' -f ((([double]$y - [double]$x) / [double]$x) * 100) } else { 'n/a' } }
    }
    $rows | Format-Table -AutoSize
    # Which services account for the difference (only names; nothing is hidden or filtered).
    $sa = @($a.RunningServiceList); $sb = @($b.RunningServiceList)
    $gone = @($sa | Where-Object { $_ -notin $sb }); $new = @($sb | Where-Object { $_ -notin $sa })
    Write-Host ("Running before but not after ({0}): {1}" -f $gone.Count, ($(if ($gone.Count) { $gone -join ', ' } else { '-' })))
    Write-Host ("Running after but not before ({0}): {1}" -f $new.Count, ($(if ($new.Count) { $new -join ', ' } else { '-' })))
    exit 0
}

$os = Get-CimInstance Win32_OperatingSystem
$uptime = (Get-Date) - $os.LastBootUpTime
if ($uptime.TotalMinutes -lt $SettleMinutes) {
    $wait = [math]::Ceiling(($SettleMinutes - $uptime.TotalMinutes) * 60)
    Write-Host "System up $([int]$uptime.TotalMinutes) min; waiting $wait s for background start-up work to settle. Do not use the VM meanwhile."
    Start-Sleep -Seconds $wait
}

# Counters are read through the WMI performance classes (language-neutral class/property names).
# Get-Counter needs LOCALIZED counter paths and failed on non-English Windows (2026-12-05 audit).
# The memory counters are plain raw counts; CPU busy % is computed from the idle-time counter delta.
$map = [ordered]@{
    '\Memory\Available MBytes'                    = 'AvailableMBytes'
    '\Memory\Committed Bytes'                     = 'CommittedBytes'
    '\Memory\Standby Cache Normal Priority Bytes' = 'StandbyCacheNormalPriorityBytes'
    '\Memory\Standby Cache Reserve Bytes'         = 'StandbyCacheReserveBytes'
    '\Memory\Standby Cache Core Bytes'            = 'StandbyCacheCoreBytes'
    '\Memory\Modified Page List Bytes'            = 'ModifiedPageListBytes'
}
Write-Host "Sampling for $SampleSeconds s..."
$interval = [math]::Max(1, [int]($SampleSeconds / 5))
$mem = @{}; foreach ($k in $map.Keys) { $mem[$k] = New-Object System.Collections.Generic.List[double] }
$cpu = New-Object System.Collections.Generic.List[double]
$prev = Get-CimInstance -ClassName Win32_PerfRawData_PerfOS_Processor -Filter "Name='_Total'"
for ($i = 0; $i -lt 5; $i++) {
    Start-Sleep -Seconds $interval
    $m = Get-CimInstance -ClassName Win32_PerfRawData_PerfOS_Memory
    foreach ($k in $map.Keys) { $mem[$k].Add([double]$m.($map[$k])) }
    $p = Get-CimInstance -ClassName Win32_PerfRawData_PerfOS_Processor -Filter "Name='_Total'"
    $dt = [double]$p.Timestamp_Sys100NS - [double]$prev.Timestamp_Sys100NS
    if ($dt -gt 0) { $cpu.Add([math]::Max(0, [math]::Min(100, (1 - (([double]$p.PercentProcessorTime - [double]$prev.PercentProcessorTime) / $dt)) * 100))) }
    $prev = $p
}
$val = @{}
foreach ($k in $map.Keys) { $val[$k] = Get-Median $mem[$k].ToArray() }
$val['\Processor(_Total)\% Processor Time'] = if ($cpu.Count) { Get-Median $cpu.ToArray() } else { 0 }

$totalMB = [math]::Round($os.TotalVisibleMemorySize / 1KB)
$memComp = Get-Process -Name MemCompression -ErrorAction SilentlyContinue
$procs = Get-Process
$bootEvt = Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 100 } -MaxEvents 1 -ErrorAction SilentlyContinue
$bootMs = if ($bootEvt) { [int](([xml]$bootEvt.ToXml()).Event.EventData.Data | Where-Object Name -eq 'BootTime').'#text' } else { $null }

$result = [ordered]@{
    Label              = $Label
    Timestamp          = (Get-Date).ToString('s')
    Build              = '{0}.{1}' -f $os.BuildNumber, (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').UBR
    UptimeMinutes      = [int]((Get-Date) - $os.LastBootUpTime).TotalMinutes
    TotalMB            = $totalMB
    InUseMB            = [int]($totalMB - $val['\Memory\Available MBytes'])
    CommittedMB        = [int]($val['\Memory\Committed Bytes'] / 1MB)
    StandbyMB          = [int](($val['\Memory\Standby Cache Normal Priority Bytes'] + $val['\Memory\Standby Cache Reserve Bytes'] + $val['\Memory\Standby Cache Core Bytes']) / 1MB)
    ModifiedMB         = [int]($val['\Memory\Modified Page List Bytes'] / 1MB)
    CompressedMB       = if ($memComp) { [int]($memComp.WorkingSet64 / 1MB) } else { 0 }
    Processes          = $procs.Count
    SvchostProcesses   = @($procs | Where-Object Name -eq 'svchost').Count
    RunningServices    = @(Get-Service | Where-Object Status -eq 'Running').Count
    StartupEntries     = @(Get-CimInstance Win32_StartupCommand).Count
    CpuIdlePercentBusy = [math]::Round($val['\Processor(_Total)\% Processor Time'], 2)
    BootTimeMs         = $bootMs
    TopPrivateMemory   = @($procs | Sort-Object PrivateMemorySize64 -Descending | Select-Object -First 15 |
                           ForEach-Object { '{0} ({1}) {2} MB' -f $_.Name, $_.Id, [int]($_.PrivateMemorySize64 / 1MB) })
    RunningServiceList = @(Get-Service | Where-Object Status -eq 'Running' | Sort-Object Name | ForEach-Object Name)
}

New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
$file = Join-Path $OutDir "$Label.json"
$result | ConvertTo-Json -Depth 3 | Set-Content -Path $file -Encoding UTF8
$result.GetEnumerator() | Where-Object { $_.Key -notin 'TopPrivateMemory','RunningServiceList' } | ForEach-Object { '{0,-20} {1}' -f $_.Key, $_.Value }
Write-Host "`nSaved: $file"
if (-not $bootMs) { Write-Host 'BootTimeMs: n/a (Diagnostics-Performance log has no boot event; use the same uptime/settle time for both runs).' }
