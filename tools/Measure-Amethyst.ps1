# Amethyst idle benchmark. Run in an elevated PowerShell on the SAME VM, before and after the
# playbook, under the same conditions (see the checklist in AUDIT-AND-TESTING.md):
#
#   powershell -ExecutionPolicy Bypass -File .\Measure.ps1 -Label before
#   powershell -ExecutionPolicy Bypass -File .\Measure.ps1 -Label after
#   powershell -ExecutionPolicy Bypass -File .\Measure.ps1 -Compare before.json,after.json
#
# Better: measure three times per state, with a restart before each run, and compare the groups:
#   ... -Label before-1   (before-2, before-3), then after-1, after-2, after-3
#   ... -Compare "before-*.json,after-*.json"
#
# Frame times of a game, recorded with PresentMon, CapFrameX or FrameView as CSV:
#   ... -Frames "before-*.csv,after-*.csv" [-App game.exe]
#
# A change only counts when the two groups do not overlap and the difference is larger than what the value
# moves by itself. Everything else is reported as "within noise".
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
    [string[]]$Compare,
    [string[]]$Frames,
    [string]$App
)
$ErrorActionPreference = 'Stop'

function Get-Median([double[]]$v) { $s = $v | Sort-Object; $n = $s.Count; if ($n % 2) { $s[[int][math]::Floor($n/2)] } else { ($s[$n/2-1] + $s[$n/2]) / 2 } }

# Verdict on two groups of measurements. Floor = differences up to this size say nothing.
function Get-Verdict([double[]]$Before, [double[]]$After, [double]$Floor, [bool]$LowerIsBetter = $true) {
    $x = @($Before | Sort-Object); $y = @($After | Sort-Object); if (-not $x.Count -or -not $y.Count) { return 'no data' }
    $d = (Get-Median $y) - (Get-Median $x)
    $apart = $y[0] -gt $x[-1] -or $y[-1] -lt $x[0]
    if (-not $apart -or [math]::Abs($d) -le $Floor) { return 'within noise' }
    if (($d -lt 0) -eq $LowerIsBetter) { 'better' } else { 'worse' }
}
function Write-Verdicts($Rows) {
    $n = { param($v) @($Rows | Where-Object Verdict -eq $v).Count }
    Write-Host "Result: $(& $n 'better') better, $(& $n 'worse') worse, $(& $n 'within noise') within noise."
}
# "a.json,b.json": each side can be a pattern that matches several runs.
function Resolve-Sides([string[]]$List, [string]$Usage) {
    $s = @($List | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })   # powershell.exe -File passes one string
    if ($s.Count -ne 2) { throw "Use $Usage" }
    foreach ($p in $s) { $f = @(Get-ChildItem -Path $p -File -ErrorAction SilentlyContinue | Sort-Object Name | ForEach-Object FullName); if (-not $f.Count) { throw "no file matches '$p'" }; , $f }
}

# Frame times in milliseconds -> the usual figures. The lows are the average of the slowest 1% and 0.1% of all frames.
function Get-FrameStats([double[]]$Ms) {
    $s = @($Ms | Sort-Object -Descending); $n = $s.Count; if ($n -lt 100) { throw "only $n frames: record at least one minute" }
    $low = { param($share) $k = [math]::Max(1, [int][math]::Floor($n * $share)); 1000 / ($s[0..($k - 1)] | Measure-Object -Average).Average }
    $avg = ($s | Measure-Object -Average).Average; $var = 0.0; foreach ($v in $s) { $var += ($v - $avg) * ($v - $avg) }
    [pscustomobject]@{ Frames = $n; Average = 1000 / $avg; Low1 = & $low 0.01; Low01 = & $low 0.001; Spread = [math]::Sqrt($var / $n) }
}
function Read-Frames([string]$File, [string]$App) {
    $rows = @(Import-Csv -LiteralPath $File); if (-not $rows.Count) { throw "'$File' is empty" }
    $cols = @($rows[0].PSObject.Properties.Name); $c = @('MsBetweenPresents', 'FrameTime', 'MsBetweenAppStart' | Where-Object { $cols -contains $_ })[0]
    if (-not $c) { throw "'$File' has no column with frame times (MsBetweenPresents or FrameTime)" }
    if ($cols -contains 'Application') {
        $apps = @($rows | Group-Object Application | Sort-Object Count -Descending)
        if ($App) { $rows = @($rows | Where-Object Application -eq $App); if (-not $rows.Count) { throw "'$File' has no frames of '$App', but of: $($apps.Name -join ', ')" } }
        elseif ($apps.Count -gt 1) { throw "'$File' contains several programs, choose one with -App: $($apps.Name -join ', ')" }
    }
    $inv = [Globalization.CultureInfo]::InvariantCulture; $v = 0.0
    @(foreach ($r in $rows) { if ([double]::TryParse(([string]$r.$c), [Globalization.NumberStyles]::Float, $inv, [ref]$v) -and $v -gt 0) { $v } })
}

if ($Frames) {
    $a, $b = Resolve-Sides $Frames '-Frames before.csv,after.csv'
    $sa = @($a | ForEach-Object { Get-FrameStats (Read-Frames $_ $App) }); $sb = @($b | ForEach-Object { Get-FrameStats (Read-Frames $_ $App) })
    $single = $sa.Count -lt 3 -or $sb.Count -lt 3
    $rows = foreach ($m in @('Average', 'Average FPS', $false), @('Low1', '1% low FPS', $false), @('Low01', '0.1% low FPS', $false), @('Spread', 'Frame time spread (ms)', $true)) {
        $x = [double[]]@($sa | ForEach-Object { $_.($m[0]) }); $y = [double[]]@($sb | ForEach-Object { $_.($m[0]) }); $mx = Get-Median $x; $my = Get-Median $y
        [pscustomobject]@{ Metric = $m[1]; Before = [math]::Round($mx, 2); After = [math]::Round($my, 2); Percent = '{0:+0.0;-0.0;0}%' -f (100 * ($my - $mx) / $mx)
            Verdict = $(if ($single) { 'too few runs' } else { Get-Verdict $x $y ([math]::Abs($mx) * 0.01) $m[2] }) }
    }
    $rows | Format-Table -AutoSize
    Write-Host "Runs: $($sa.Count) before, $($sb.Count) after."
    if ($single) { Write-Host 'Record at least three runs of the same scene per state. The same scene easily differs by a few percent from run to run.' } else { Write-Verdicts $rows }
    exit 0
}

if ($Compare) {
    $fa, $fb = Resolve-Sides $Compare '-Compare before.json,after.json'
    $la = @($fa | ForEach-Object { Get-Content -LiteralPath $_ -Raw | ConvertFrom-Json }); $lb = @($fb | ForEach-Object { Get-Content -LiteralPath $_ -Raw | ConvertFrom-Json })
    $a = $la[-1]; $b = $lb[-1]
    if (@($la + $lb | ForEach-Object Build | Select-Object -Unique).Count -gt 1) { Write-Warning "Different Windows builds ($($a.Build) vs $($b.Build)) - results are not comparable." }
    if (@($la + $lb | ForEach-Object TotalMB | Select-Object -Unique).Count -gt 1) { Write-Warning "Different RAM sizes ($($a.TotalMB) vs $($b.TotalMB) MB) - results are not comparable." }
    # metric -> smallest difference that means anything; 0 = judged by nothing (free cache is neither good nor bad)
    $floor = [ordered]@{ InUseMB = 100; CommittedMB = 100; StandbyMB = 0; CompressedMB = 50; Processes = 3; SvchostProcesses = 2; RunningServices = 2; StartupEntries = 0.5; CpuIdlePercentBusy = 0.3; DpcPercent = 0.1; InterruptPercent = 0.1; BootTimeMs = 3000 }
    $rows = foreach ($k in $floor.Keys) {
        # All samples of a run when the file has them (files of older versions do not), otherwise the one value.
        $get = { param($runs) foreach ($r in $runs) { if ($r.Samples -and $r.Samples.$k) { $r.Samples.$k } elseif ($null -ne $r.$k) { $r.$k } } }
        $x = [double[]]@(& $get $la); $y = [double[]]@(& $get $lb); $has = $x.Count -and $y.Count
        if ($has) { $mx = Get-Median $x; $my = Get-Median $y }
        [pscustomobject]@{ Metric = $k; Before = $(if ($x.Count) { [math]::Round((Get-Median $x), 2) }); After = $(if ($y.Count) { [math]::Round((Get-Median $y), 2) })
            Change = $(if ($has) { '{0:+#,0.##;-#,0.##;0}' -f ($my - $mx) } else { 'n/a' }); Percent = $(if ($has -and $mx) { '{0:+0.0;-0.0;0}%' -f (100 * ($my - $mx) / $mx) } else { 'n/a' })
            Verdict = $(if (-not $has) { 'no data' } elseif ($k -eq 'StandbyMB') { 'cache, not judged' } else { Get-Verdict $x $y $floor[$k] }) }
    }
    $rows | Format-Table -AutoSize
    Write-Verdicts $rows
    if ($la.Count -lt 3 -or $lb.Count -lt 3) { Write-Host "Based on $($la.Count) run(s) before and $($lb.Count) after. Three each, with a restart before every run, show whether a difference lasts." }
    Write-Host 'Fewer processes or less used memory do not make a PC faster by themselves. For games, compare frame times with -Frames.'
    # Which services account for the difference (only names; nothing is hidden or filtered).
    $na = @($a.RunningServiceList); $nb = @($b.RunningServiceList)
    $gone = @($na | Where-Object { $_ -notin $nb }); $new = @($nb | Where-Object { $_ -notin $na })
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
$cpu = New-Object System.Collections.Generic.List[double]; $dpc = New-Object System.Collections.Generic.List[double]; $int = New-Object System.Collections.Generic.List[double]
$prev = Get-CimInstance -ClassName Win32_PerfRawData_PerfOS_Processor -Filter "Name='_Total'"
for ($i = 0; $i -lt 5; $i++) {
    Start-Sleep -Seconds $interval
    $m = Get-CimInstance -ClassName Win32_PerfRawData_PerfOS_Memory
    foreach ($k in $map.Keys) { $mem[$k].Add([double]$m.($map[$k])) }
    $p = Get-CimInstance -ClassName Win32_PerfRawData_PerfOS_Processor -Filter "Name='_Total'"
    $dt = [double]$p.Timestamp_Sys100NS - [double]$prev.Timestamp_Sys100NS
    if ($dt -gt 0) { $cpu.Add([math]::Max(0, [math]::Min(100, (1 - (([double]$p.PercentProcessorTime - [double]$prev.PercentProcessorTime) / $dt)) * 100))) }
    if ($dt -gt 0) {
        $dpc.Add([math]::Max(0, 100 * ([double]$p.PercentDPCTime - [double]$prev.PercentDPCTime) / $dt))
        $int.Add([math]::Max(0, 100 * ([double]$p.PercentInterruptTime - [double]$prev.PercentInterruptTime) / $dt))
    }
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
    DpcPercent         = $(if ($dpc.Count) { [math]::Round((Get-Median $dpc.ToArray()), 3) })
    InterruptPercent   = $(if ($int.Count) { [math]::Round((Get-Median $int.ToArray()), 3) })
    BootTimeMs         = $bootMs
    Samples            = [ordered]@{
        InUseMB            = @($mem['\Memory\Available MBytes'] | ForEach-Object { [int]($totalMB - $_) })
        CommittedMB        = @($mem['\Memory\Committed Bytes'] | ForEach-Object { [int]($_ / 1MB) })
        CpuIdlePercentBusy = @($cpu | ForEach-Object { [math]::Round($_, 3) })
        DpcPercent         = @($dpc | ForEach-Object { [math]::Round($_, 3) })
        InterruptPercent   = @($int | ForEach-Object { [math]::Round($_, 3) })
    }
    TopPrivateMemory   = @($procs | Sort-Object PrivateMemorySize64 -Descending | Select-Object -First 15 |
                           ForEach-Object { '{0} ({1}) {2} MB' -f $_.Name, $_.Id, [int]($_.PrivateMemorySize64 / 1MB) })
    RunningServiceList = @(Get-Service | Where-Object Status -eq 'Running' | Sort-Object Name | ForEach-Object Name)
}

New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
$file = Join-Path $OutDir "$Label.json"
$result | ConvertTo-Json -Depth 3 | Set-Content -Path $file -Encoding UTF8
$result.GetEnumerator() | Where-Object { $_.Key -notin 'TopPrivateMemory','RunningServiceList','Samples' } | ForEach-Object { '{0,-20} {1}' -f $_.Key, $_.Value }
Write-Host "`nSaved: $file"
if (-not $bootMs) { Write-Host 'BootTimeMs: n/a (Diagnostics-Performance log has no boot event; use the same uptime/settle time for both runs).' }
