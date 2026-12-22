# Applies and undoes every tweak that has no script of its own, on the pretend PC. Afterwards everything has to be as before.
. "$PSScriptRoot\Fakes.ps1"
$text = [IO.File]::ReadAllText((Join-Path $script:Src 'Catalog\60-Repair.ps1')) + [IO.File]::ReadAllText((Join-Path $script:Src 'Catalog\75-Components.ps1'))
$script:TaskNames = @([regex]::Matches($text, "'(\\Microsoft\\Windows\\[^'*]+[^'*\\]|\\Microsoft\\Office\\[^'*]+)'") | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique) + '\Microsoft\Office\OfficeTelemetryAgentLogOn2016'
$names = { param($f) @([regex]::Matches($text, "$f @?\(?([^)}]+?)\)? '(enabled|disabled|auto|demand)'") | ForEach-Object { [regex]::Matches($_.Groups[1].Value, "'([^']+)'") } | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique) }
$script:FeatureNames = & $names 'New-AmFeatureSet'; $script:ServiceNames = & $names 'New-AmServiceSet'
function Initialize-State([bool]$Messy) {
    New-FakePC
    foreach ($t in $AmTweaks) { foreach ($r in @($t.Reg | Where-Object { $_ })) {
        $tg = @(Resolve-AmRegTargets $r.Key -CurrentOnly)[0]; if ($r.RequireKey) { [void]$tg.Root.CreateSubKey($tg.Sub) }
        if (-not $Messy) { continue }
        $k = $tg.Root.CreateSubKey($tg.Sub)   # another tool or the user has already set something else
        if ($r.Delete) { $k.SetValue($r.Name, 77, 'DWord') } else { switch ($r.Type) { 'DWord' { $k.SetValue($r.Name, 77, 'DWord') } 'QWord' { $k.SetValue($r.Name, 77, 'QWord') } 'Binary' { $k.SetValue($r.Name, [byte[]](7, 7), 'Binary') } 'MultiString' { $k.SetValue($r.Name, [string[]]('x', 'y'), 'MultiString') } 'ExpandString' { $k.SetValue($r.Name, '%x%', 'ExpandString') } default { $k.SetValue($r.Name, 'other', 'String') } } } } }
    # Tasks, features and services the tweaks name: on for one state, off for the other.
    foreach ($n in $script:TaskNames) { $script:PC.Tasks[$n] = $(if ($Messy) { 'Disabled' } else { 'Ready' }) }
    foreach ($n in $script:FeatureNames) { $script:PC.Features[$n] = $(if ($Messy) { 'Disabled' } else { 'Enabled' }) }
    foreach ($n in $script:ServiceNames) { $script:FHKLM.CreateSubKey("SYSTEM\CurrentControlSet\Services\$n").SetValue('Start', $(if ($Messy) { 2 } else { 3 }), 'DWord') }
    if ($Messy) { $script:PC.Plan = $script:High; $script:PC.Tcp.AutoTuningLevelLocal = 'Disabled'; $script:PC.Rss = 'Disabled'; $script:PC.Rsc = 'Disabled'
        foreach ($v in 'CpuPriorityClass', 'IoPriority') { $script:FHKLM.CreateSubKey('SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\game.exe\PerfOptions').SetValue($v, 3, 'DWord') } }
    if ($Messy) { foreach ($g in $script:Nic.InterfaceGuid, $script:Wlan.InterfaceGuid) { $k = $script:FHKLM.CreateSubKey("SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$g"); foreach ($n in 'TcpAckFrequency', 'TCPNoDelay', 'TcpDelAckTicks') { $k.SetValue($n, 1, 'DWord') } } }
}
$done = @{}
foreach ($hw in 'Desktop', 'Laptop') { foreach ($messy in $false, $true) {
    Set-FakeHardware $hw; Reset-Test; Initialize-State $messy; $start = Get-Dump
    foreach ($t in $AmTweaks | Where-Object { -not $_.Apply -and $_.Tier -ne 'Retired' }) {
        if ((Get-AmSupport $t) -or (Get-AmTweakState $t) -eq 'Applied') { continue }
        Test-That "$hw, $(if ($messy) { 'changed' } else { 'clean' }): $($t.Id)" {
            Invoke-AmTweakApply $t; $l = $script:LastLog; $s = Get-AmTweakState $t; $mid = Get-Dump
            Invoke-AmTweakUndo $t; $end = Get-Dump
            if ($l -notlike 'APPLIED*') { throw $l }; if ($s -ne 'Applied') { throw "state after applying: $s" }; if ($mid -eq $start) { throw 'nothing changed' }
            if ($end -ne $start) { $a = $start -split "`n"; $b = $end -split "`n"; throw "not as before: $((Compare-Object $a $b | Select-Object -First 3 | ForEach-Object { $_.SideIndicator + $_.InputObject }) -join ' ')" }
            if ($script:AmOrig.Count + $script:AmSetOrig.Count) { throw 'a record was left over' }; $done[$t.Id] = 1; $true
        }
        if ((Get-Dump) -ne $start) { Reset-Test; Initialize-State $messy; $start = Get-Dump }
    }
} }
$no = @($AmTweaks | Where-Object { -not $_.Apply -and $_.Tier -ne 'Retired' -and -not $done[$_.Id] } | ForEach-Object { $_.Id })
$sc = @($AmTweaks | Where-Object { $_.Apply -and $_.Tier -ne 'Retired' } | ForEach-Object { $_.Id })
[Console]::WriteLine("NOTE  $($done.Count) tweaks tested. Not reached on the pretend PCs: $($no -join ', ')"); [Console]::WriteLine("NOTE  With a script of their own, only checked statically: $($sc -join ', ')")
Complete-Tests
