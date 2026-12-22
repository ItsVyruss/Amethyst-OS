# Amethyst self-test. Run it in an elevated PowerShell on the PC where you test:
#
#   powershell -ExecutionPolicy Bypass -File .\SelfTest.ps1
#
# By default it changes no Windows setting. It reads every setting that Amethyst knows, and tries writing,
# undoing and failing only on its own key HKCU\Software\AmethystSelfTest and in a temporary folder; all are deleted at the end.
#
#   -RoundTrip   additionally applies and undoes every LOW risk registry tweak that is not applied yet, and
#                checks that each value is back exactly as before. This does touch real settings for a moment.
#
# Result: Desktop\Amethyst-SelfTest.txt. It contains no personal files, names or addresses.
param([switch]$RoundTrip)
if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) { Write-Host 'Use the normal (64-bit) PowerShell.'; exit 1 }
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { Write-Host 'Run this from an elevated (Administrator) PowerShell.'; exit 1 }
$lock = New-Object Threading.Mutex($false, 'Global\AmethystEngine'); $got = $false
try { $got = $lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $got = $true }
if (-not $got) { Write-Host 'Another Amethyst change is still running.'; exit 1 }

$work = Join-Path $env:TEMP "AmethystSelfTest-$PID"; $env:AMETHYST_BACKUP_ROOT = $work; $testKey = 'Software\AmethystSelfTest'
$out = New-Object System.Collections.Generic.List[string]; $script:Bad = 0
function Out-Line([string]$t) { $out.Add($t); Microsoft.PowerShell.Utility\Write-Host $t }
function Test-That([string]$Name, [scriptblock]$Code) {
    $w = [Diagnostics.Stopwatch]::StartNew()
    try { $r = & $Code | Select-Object -Last 1; if ($r -is [bool] -and -not $r) { throw 'wrong result' }; Out-Line ("ok    {0} ({1} ms){2}" -f $Name, $w.ElapsedMilliseconds, $(if ($r -is [string]) { " - $r" })) }
    catch { $script:Bad++; Out-Line "FAIL  $Name - $($_.Exception.Message) [line $($_.InvocationInfo.ScriptLineNumber)]" }
}
function Test-Throws([scriptblock]$Code) { try { [void](& $Code); return $false } catch { return $true } }
try {
    . "$PSScriptRoot\Modules\Amethyst.Load.ps1"
    function Write-AmLog { param($Result, $Message) if ($script:AmCounts.ContainsKey($Result)) { $script:AmCounts[$Result]++ }; $script:LastLog = "$Result $Message" }   # keep the screen readable
    $hw = Get-AmHardware
    Out-Line "Amethyst self-test, build $($script:AmEnv.Build).$($script:AmEnv.UBR) $($script:AmEnv.Edition), $($hw.Cpu.Name), $(($hw.Gpus | ForEach-Object Name) -join ' + '), $($hw.RamGB) GB$(if ($hw.VM) { ', virtual machine' })"
    Out-Line "`n[Detection]"
    Test-That 'CPU layout' { if (-not $hw.Cpu.Sets.Count) { throw 'no CPU sets' }; if ($hw.Cpu.Sets.Count -ne $hw.Cpu.Logical) { throw "$($hw.Cpu.Sets.Count) sets, $($hw.Cpu.Logical) threads" }; "hybrid=$($hw.Cpu.Hybrid) P=$($hw.Cpu.PCores) E=$($hw.Cpu.ECores) L3=$(($hw.Cpu.L3 | ForEach-Object { [int]($_.Size / 1MB) }) -join '+') MB X3D=$($hw.Cpu.IsX3D) dual=$($hw.Cpu.DualX3D)" }
    Test-That 'Hardware report' { "$(@(Get-AmHardwareReport).Count) rows" }
    foreach ($c in $script:AmConditions.Keys | Sort-Object) { Test-That "Condition $c" { [string](Test-AmCondition $c) } }
    Out-Line "`n[Tweaks: read only]"
    Test-That 'Ids are unique' { @($AmTweaks | Group-Object { $_.Id } | Where-Object Count -gt 1).Count -eq 0 }
    foreach ($t in $AmTweaks) { Test-That $t.Id { foreach ($f in 'Name', 'Category', 'Tier', 'Description', 'Benefit', 'Drawback', 'Compat', 'Reversible', 'Restart') { if (-not $t[$f]) { throw "$f is missing" } }; $w = Get-AmSupport $t; if ($w) { "not for this PC: $w" } else { Get-AmTweakState $t } } }
    Out-Line "`n[Settings: read only]"
    foreach ($x in @(@('tcp', 'autotuning'), @('tcp', 'ecn'), @('tcp', 'timestamps'), @('tcp', 'rss'), @('tcp', 'rsc'), @('powerplan', 'active'), @('service', 'Spooler'), @('reservedstorage', 'state'), @('dxglobal', 'VRROptimizeEnable'))) { Test-That "$($x[0]) $($x[1])" { $v = Get-AmProviderValue $x[0] $x[1]; if ($null -eq $v) { 'not on this PC' } else { [string]$v } } }
    foreach ($n in $hw.Nics) { foreach ($x in @('nicpower', $n.InterfaceGuid), @('nicprop', "$($n.InterfaceGuid)|*EEE")) { Test-That "$($x[0]) $($n.Name)" { $v = Get-AmProviderValue $x[0] $x[1]; if ($null -eq $v) { 'not offered' } else { [string]$v } } } }
    foreach ($p in $script:AmPowerIds.Keys | Sort-Object) { Test-That "power $p" { $v = Get-AmProviderValue power "$(Get-AmActivePlan)|$($script:AmPowerIds[$p])|ac"; if ($null -eq $v) { 'not on this PC' } else { [string]$v } } }
    Test-That 'Missing service is not an error' { $null -eq (Get-AmProviderValue service 'AmethystDoesNotExist') }
    Test-That 'Missing network adapter is not an error' { $null -eq (Get-AmProviderValue nicpower '{00000000-0000-0000-0000-000000000000}') }
    Out-Line "`n[Reports and profiles: read only]"
    foreach ($f in 'Get-AmStatusRows', 'Get-AmChangedSettings') { Test-That $f { $ErrorActionPreference = 'Stop'; "$(@(& $f).Count) rows" } }
    foreach ($p in Get-AmProfiles) { Test-That "Profile $($p.id)" { $l = @(if ($p.tweaks.Count) { New-AmPlan $p.tweaks }); if (@($l | Where-Object Why -eq 'not a tweak of this version').Count) { throw 'contains an unknown tweak' }; "$(@($l | Where-Object Action -eq 'apply').Count) change, $(@($l | Where-Object Action -eq 'keep').Count) set, $(@($l | Where-Object Action -eq 'skip').Count) skipped" } }
    Out-Line "`n[Diagnosis and snapshot: read only]"
    $facts = Get-AmFacts
    foreach ($k in $script:AmFactReaders.Keys) { Test-That "Fact $k" { if ($null -eq $facts[$k]) { 'no data' } else { $s = (($facts[$k] | ConvertTo-Json -Compress -Depth 3) -replace '\s+', ' '); if ($k -eq 'Startup') { "$(@($facts[$k]).Count) entries" } else { $s.Substring(0, [math]::Min(150, $s.Length)) } } } }
    Test-That 'Diagnosis' { $d = Invoke-AmDiagnosis $facts; "$($d.Checked) checks: $(($d.Findings | ForEach-Object Id) -join ', ')" }
    Test-That 'Snapshot equals itself' { $s = New-AmSnapshot; $f = @(Compare-AmSnapshots $s ($s | ConvertTo-Json -Depth 4 | ConvertFrom-Json)); if ($f.Count) { throw "$($f.Count) differences, first: $($f[0].Area) $($f[0].Item)" }; $true }
    Test-That 'Every tweak can be explained' { foreach ($t in $AmTweaks | Where-Object Tier -ne 'Retired') { $i = Get-AmTweakInfo $t; if (-not $i.Default -or -not $i.Source) { throw "$($t.Id) has no default or source" } }; $true }

    Out-Line "`n[Protected areas]"
    foreach ($k in 'SOFTWARE\Policies\Microsoft\Windows Defender', 'SOFTWARE\Microsoft\Windows Defender\Exclusions', 'SYSTEM\CurrentControlSet\Services\WinDefend', 'SYSTEM\CurrentControlSet\Services\mpssvc', 'SYSTEM\CurrentControlSet\Services\wuauserv', 'SOFTWARE\Policies\Microsoft\WindowsFirewall', 'SYSTEM\CurrentControlSet\Control\DeviceGuard', 'SYSTEM\CurrentControlSet\Control\Lsa') { Test-That "Refused: $k" { Test-Throws { Assert-AmAllowed "HKEY_LOCAL_MACHINE\$k" 'Start' } } }
    Test-That 'Refused: SmartScreen value' { Test-Throws { Assert-AmAllowed 'HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableSmartScreen' } }
    Test-That 'Refused: service WinDefend' { Test-Throws { Set-AmProviderValue service WinDefend disabled } }
    Test-That 'No tweak touches a protected area' { foreach ($t in $AmTweaks) { foreach ($r in @($t.Reg | Where-Object { $_ })) { Assert-AmAllowed $r.Key $r.Name } }; $true }

    Out-Line "`n[Write, undo, fail: only in $testKey]"
    $cu = [Microsoft.Win32.Registry]::CurrentUser; $cu.DeleteSubKeyTree($testKey, $false)
    $k = $cu.CreateSubKey($testKey); $k.SetValue('Text', 'before', 'String'); $k.SetValue('Bytes', [byte[]](1, 2, 3), 'Binary'); $k.SetValue('List', [string[]]('a', 'b'), 'MultiString'); $k.Close()
    $mk = { param($id, $reg) @{ Id = $id; Name = $id; Category = 'Test'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'; Reg = $reg } }
    $a = & $mk 'st-a' @((New-AmReg "HKCU\$testKey" 'Number' 5), (New-AmReg "HKCU\$testKey" 'Text' 'after' 'String'), (New-AmReg "HKCU\$testKey" 'Bytes' ([byte[]](9, 9)) 'Binary'), (New-AmReg "HKCU\$testKey" 'List' ([string[]]('c')) 'MultiString'))
    Test-That 'Apply' { Invoke-AmTweakApply $a; if ((Get-AmTweakState $a) -ne 'Applied') { throw $script:LastLog }; $true }
    Test-That 'Apply again changes nothing' { Invoke-AmTweakApply $a; $script:LastLog -like 'ALREADY*' }
    Test-That 'Records survive a restart of the program' { $script:AmOrig = @{}; (Get-Content $script:AmOrigFile -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $script:AmOrig[$_.Name] = $_.Value }; $script:AmOrig.Count -eq 4 }
    Test-That 'Undo restores every original' { Invoke-AmTweakUndo $a; $r = { param($n) Read-AmRegValue $cu $testKey $n }; $l = & $r 'List'; $b = & $r 'Bytes'
        if ((& $r 'Number').Exists) { throw 'Number still exists' }; if ((& $r 'Text').Value -ne 'before') { throw 'Text' }; if ($b.Kind -ne 'Binary' -or ($b.Value -join ',') -ne '1,2,3') { throw 'Bytes' }; if ($l.Kind -ne 'MultiString' -or ($l.Value -join ',') -ne 'a,b') { throw 'List' }; $true }
    Test-That 'Undo again changes nothing' { Invoke-AmTweakUndo $a; $script:LastLog -like 'SKIPPED*' }
    $b = & $mk 'st-b' @((New-AmReg "HKCU\$testKey" 'Text' 'half' 'String'), (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows Defender' 'AmethystSelfTest' 1))
    Test-That 'A failing tweak puts its first change back' { Invoke-AmTweakApply $b; if ($script:LastLog -notlike 'FAILED*') { throw "expected a failure: $script:LastLog" }; if ((Read-AmRegValue $cu $testKey 'Text').Value -ne 'before') { throw 'the first change was left behind' }; $script:AmOrig.Count -eq 0 }
    Test-That 'Invalid values are refused' { (Test-Throws { Set-AmProviderValue tcp autotuning 'x' }) -and (Test-Throws { Set-AmProviderValue service Spooler 'x' }) }

    if ($RoundTrip) {
        Out-Line "`n[Apply and undo real low risk tweaks]"
        foreach ($t in $AmTweaks | Where-Object { $_.Option -eq 'control' -and $_.Reg -and -not $_.Apply -and (Get-AmRisk $_) -eq 'Low' }) {
            if ((Get-AmSupport $t) -or (Get-AmTweakState $t) -eq 'Applied') { continue }
            Test-That "Round trip $($t.Id)" {
                $snap = { foreach ($r in $t.Reg) { foreach ($tg in @(Resolve-AmRegTargets $r.Key -CurrentOnly)) { $v = Read-AmRegValue $tg.Root $tg.Sub $r.Name; "$($r.Name)=$($v.Exists)|$($v.Kind)|$($v.Value -join ',')" } } }
                $o = (& $snap) -join ';'; Invoke-AmTweakApply $t; $s = Get-AmTweakState $t; Invoke-AmTweakUndo $t; $n = (& $snap) -join ';'
                if ($n -ne $o) { throw "before '$o', after undo '$n'" }; if ($s -ne 'Applied') { throw "state after applying: $s" }; $true }
        }
    }
} catch { $script:Bad++; Out-Line "FAIL  the self-test stopped: $($_.Exception.Message) [$($_.InvocationInfo.ScriptName):$($_.InvocationInfo.ScriptLineNumber)]" }
finally {
    try { [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($testKey, $false) } catch { }
    # A value that could not be restored keeps its record: never delete the only copy of an original.
    if ($script:AmOrig.Count -or $script:AmSetOrig.Count) { Out-Line "NOTE  $($script:AmOrig.Count + $script:AmSetOrig.Count) original value(s) are still recorded in $work. The folder was kept." } else { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
    $env:AMETHYST_BACKUP_ROOT = $null; if ($got) { $lock.ReleaseMutex() }
}
Out-Line "`n$(if ($script:Bad) { "$script:Bad test(s) FAILED" } else { 'All tests passed' })"
$file = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Amethyst-SelfTest.txt'; $out | Set-Content -LiteralPath $file -Encoding UTF8; Microsoft.PowerShell.Utility\Write-Host "Result: $file"
exit [int]($script:Bad -gt 0)
