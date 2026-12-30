# Taskbar pins: made-up pin lists with the layout Windows uses, real files only in the test folder.
. "$PSScriptRoot\Fakes.ps1"
$TB = Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar'; $K = $script:AmTaskband
$script:Targets = @{}; $script:Restarts = 0; $script:OnRestart = $null
function Get-AmShortcutTarget([string]$Path) { $script:Targets[[IO.File]::ReadAllText($Path)] }
function Restart-AmExplorer { $script:Restarts++; if ($script:OnRestart) { & $script:OnRestart } }
function Join-Bytes { $m = New-Object IO.MemoryStream; foreach ($a in $args) { $b = [byte[]]$a; $m.Write($b, 0, $b.Length) }; , $m.ToArray() }
function New-Item2([string]$Name, [int]$Version = 9) {   # one file item with its extension block
    $n = [Text.Encoding]::Unicode.GetBytes("$Name`0"); $off = @{ 9 = 46; 8 = 42; 7 = 38 }[$Version]; $ext = New-Object byte[] ($off + $n.Length + 2)
    [BitConverter]::GetBytes([uint16]$ext.Length).CopyTo($ext, 0); [BitConverter]::GetBytes([uint16]$Version).CopyTo($ext, 2); ([byte[]](4, 0, 0xEF, 0xBE)).CopyTo($ext, 4); $n.CopyTo($ext, $off)
    $body = Join-Bytes ([byte[]](0x32, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10)) $ext; Join-Bytes ([BitConverter]::GetBytes([uint16]($body.Length + 2))) $body
}
function New-Pin([string]$Kind, [string]$Name) {
    $pidl = if ($Kind -eq 'file') { Join-Bytes (New-Item2 'TaskBar') (New-Item2 "$Name.lnk") ([byte[]](0, 0)) } else { $t = [Text.Encoding]::Unicode.GetBytes("$Name!App`0"); Join-Bytes ([BitConverter]::GetBytes([uint16]($t.Length + 4))) ([byte[]](0, 0)) $t ([byte[]](0, 0)) }
    $l = New-Object byte[] 90; $l[0] = 0x4C; [Text.Encoding]::ASCII.GetBytes($Name.Substring(0, [math]::Min(60, $Name.Length))).CopyTo($l, 24)
    @{ F = (Join-Bytes ([byte[]](0)) ([BitConverter]::GetBytes([int]$pidl.Length)) $pidl); R = (Join-Bytes ([BitConverter]::GetBytes([int]$l.Length)) $l) }
}
function New-List($Pins) { $f = [byte[]]@(); $r = [byte[]]@(); foreach ($p in $Pins) { $f = Join-Bytes $f $p.F; $r = Join-Bytes $r $p.R }; @{ F = (Join-Bytes $f ([byte[]](0xFF))); R = $r } }
function Set-List($Root, [string]$Prefix, $List) { $x = $Root.CreateSubKey("$Prefix$K"); $x.SetValue('Favorites', $List.F, 'Binary'); $x.SetValue('FavoritesResolve', $List.R, 'Binary') }
function Get-List([string]$Name = 'Favorites') { @((Read-AmRegValue $script:FHKCU $K $Name).Value) -join ',' }
function Add-Shortcut([string]$Folder, [string]$Name, [string]$Target) { [void][IO.Directory]::CreateDirectory($Folder); [IO.File]::WriteAllText((Join-Path $Folder "$Name.lnk"), $Name); $script:Targets[$Name] = $Target }
$gone = "$env:SystemDrive\Program Files (x86)\Microsoft\Edge-test-gone\msedge.exe"; $there = Join-Path $env:SystemRoot 'explorer.exe'
function Reset-Pins { Reset-Test; $script:Restarts = 0; $script:OnRestart = $null; Clear-AmState $script:AmPinTweak; if ([IO.Directory]::Exists($env:APPDATA)) { [IO.Directory]::Delete($env:APPDATA, $true) }
    Add-Shortcut $TB 'Browser' $there; Add-Shortcut $TB 'Microsoft Edge' $gone; Add-Shortcut $TB 'File Explorer' ''
    $script:A = New-Pin file 'Browser'; $script:E = New-Pin file 'Microsoft Edge'; $script:X = New-Pin file 'File Explorer'; $script:G = New-Pin app 'Good_abcdefgh12345'; $script:B = New-Pin app 'Gone_abcdefgh12345' }
$t = Get-AmTweak 'fix-taskbar-pins'

Test-That 'a list survives reading and writing byte for byte' { Reset-Pins; $l = New-List $A, $E, $G, $X; $p = @(ConvertFrom-AmPinList $l.F $l.R); $n = ConvertTo-AmPinList $p; Assert-Equal @($p | ForEach-Object { "$($_.Shortcut)$($_.Package)" }) @('Browser.lnk', 'Microsoft Edge.lnk', 'Good_abcdefgh12345', 'File Explorer.lnk'); Assert-Equal ($n.Favorites -join ',') ($l.F -join ','); Assert-Equal ($n.Resolve -join ',') ($l.R -join ',') }
Test-That 'older item versions are read' { foreach ($v in 7, 8, 9) { Assert-Equal @(Get-AmPinNames (Join-Bytes (New-Item2 'TaskBar' $v) (New-Item2 'x.lnk' $v) ([byte[]](0, 0)))) @('TaskBar', 'x.lnk') } }
Test-That 'Edge after its removal: pin and shortcut go, the rest keeps its order' { Reset-Pins; Set-List $script:FHKCU '' (New-List $A, $E, $G, $X); Assert-Equal (Get-AmTweakState $t) 'NotApplied'; Invoke-AmTweakApply $t; if ($script:LastLog -notlike 'APPLIED*') { throw $script:LastLog }
    $w = New-List $A, $G, $X; Assert-Equal (Get-List) ($w.F -join ','); Assert-Equal (Get-List 'FavoritesResolve') ($w.R -join ','); Assert-Equal $script:Restarts 1; Assert-Equal ([IO.File]::Exists((Join-Path $TB 'Microsoft Edge.lnk'))) $false; Assert-Equal ([IO.File]::Exists((Join-Path $TB 'Browser.lnk'))) $true; Assert-Equal (Get-AmTweakState $t) 'Applied' }
Test-That 'v1.3.0 leftovers: the shortcut was deleted, the pin stayed' { Reset-Pins; [IO.File]::Delete((Join-Path $TB 'Microsoft Edge.lnk')); Set-List $script:FHKCU '' (New-List $E, $A); Invoke-AmTweakApply $t; Assert-Equal (Get-List) ((New-List $A).F -join ',') }
Test-That 'a removed Store app goes, an installed one stays' { Reset-Pins; Set-List $script:FHKCU '' (New-List $B, $G); Invoke-AmTweakApply $t; Assert-Equal (Get-List) ((New-List $G).F -join ',') }
Test-That 'Store apps are left alone when Windows does not list them' { Reset-Pins; Set-List $script:FHKCU '' (New-List $B, $G); function Get-AppxPackage { throw 'no' }; Assert-Equal @(Get-AmDeadPins).Count 0 }
Test-That 'the last pin can go: an empty list is valid' { Reset-Pins; Set-List $script:FHKCU '' (New-List $E); Invoke-AmTweakApply $t; Assert-Equal (Get-List) '255'; Assert-Equal @(Get-AmDeadPins).Count 0 }
Test-That 'nothing to do: no write, no restart of Explorer' { Reset-Pins; Set-List $script:FHKCU '' (New-List $A, $X); $a0 = Get-Dump; Invoke-AmTweakApply $t; Assert-Equal (Get-Dump) $a0; Assert-Equal $script:Restarts 0; $script:LastLog -like 'ALREADY*' }
Test-That 'no pin list at all is fine' { Reset-Pins; Assert-Equal @(Get-AmDeadPins).Count 0; $true }
Test-That 'a program on another drive is not gone' { -not (Test-AmProgramGone 'Q:\Games\x.exe') -and -not (Test-AmProgramGone '') -and (Test-AmProgramGone $gone) }
Test-That 'damaged or unknown lists are refused and never changed' {
    $l = & { Reset-Pins; New-List $A, $E }
    $cut = [byte[]]$l.F[0..($l.F.Length - 9)]; $tail = Join-Bytes $l.F ([byte[]](1)); $mark = [byte[]]$l.F.Clone(); $mark[0] = 7; $len = [byte[]]$l.F.Clone(); $len[4] = 0x7F; $item = [byte[]]$l.F.Clone(); $item[5] = 1; $item[6] = 0
    foreach ($bad in $cut, $tail, $mark, $len, $item, ([byte[]]@())) { Reset-Pins; Set-List $script:FHKCU '' @{ F = $bad; R = $l.R }; $a0 = Get-Dump; Invoke-AmTweakApply $t; if ($script:LastLog -notlike 'FAILED*Unpin*') { throw $script:LastLog }; Assert-Equal (Get-Dump) $a0; Assert-Equal ([IO.File]::Exists((Join-Path $TB 'Microsoft Edge.lnk'))) $true; Assert-Equal $script:Restarts 0 }
    Reset-Pins; Set-List $script:FHKCU '' @{ F = $l.F; R = $A.R }; Invoke-AmTweakApply $t; $script:LastLog -like 'FAILED*do not match*' }
Test-That 'a refused write puts list and shortcut back' { Reset-Pins; Set-List $script:FHKCU '' (New-List $A, $E); $a0 = Get-Dump
    $script:FHKCU.IgnoreWrites = $true; Invoke-AmTweakApply $t; $script:FHKCU.IgnoreWrites = $false; if ($script:LastLog -notlike 'FAILED*') { throw $script:LastLog }; Assert-Equal (Get-Dump) $a0; [IO.File]::Exists((Join-Path $TB 'Microsoft Edge.lnk')) }
Test-That 'Explorer writes its old list back once: removed again' { Reset-Pins; $l = New-List $A, $E; Set-List $script:FHKCU '' $l; $script:OnRestart = { if ($script:Restarts -eq 1) { Set-List $script:FHKCU '' $l } }; Invoke-AmTweakApply $t; if ($script:LastLog -notlike 'APPLIED*') { throw $script:LastLog }; Assert-Equal $script:Restarts 2; Assert-Equal (Get-List) ((New-List $A).F -join ',') }
Test-That 'other accounts are repaired, their Explorer is left alone' { Reset-Pins; $o = Join-Path $script:Work 'Other'; $f = Join-Path $o 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar'; Add-Shortcut $f 'Browser' $there; Add-Shortcut $f 'Microsoft Edge' $gone
    foreach ($s in 'S-1-5-21-1-2-3-1009', 'AME_UserHive_1', 'S-1-5-18') { $script:FHKU.CreateSubKey("$s\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders").SetValue('AppData', $o, 'String') }
    Set-List $script:FHKU 'S-1-5-21-1-2-3-1009\' (New-List $E, $A); Invoke-AmTweakApply $t; Assert-Equal @((Read-AmRegValue $script:FHKU "S-1-5-21-1-2-3-1009\$K" 'Favorites').Value) @((New-List $A).F); Assert-Equal $script:Restarts 0; Assert-Equal @(Get-AmPinUsers | ForEach-Object User) @('you', 'AME_UserHive_1', 'S-1-5-21-1-2-3-1009') }
Test-That 'undo does not bring a blank icon back, but restores a pin whose program returned' { Reset-Pins; $l = New-List $A, $E, $X; Set-List $script:FHKCU '' $l; Invoke-AmTweakApply $t; Invoke-AmTweakUndo $t; Assert-Equal (Get-List) ((New-List $A, $X).F -join ',')
    $script:Targets['Microsoft Edge'] = $there; Invoke-AmTweakUndo $t; if ($script:LastLog -notlike 'APPLIED*') { throw $script:LastLog }; Assert-Equal (Get-List) ($l.F -join ','); Assert-Equal (Get-List 'FavoritesResolve') ($l.R -join ','); [IO.File]::Exists((Join-Path $TB 'Microsoft Edge.lnk')) }
Test-That 'undo leaves a taskbar alone that was changed since' { Reset-Pins; Set-List $script:FHKCU '' (New-List $A, $E); Invoke-AmTweakApply $t; Set-List $script:FHKCU '' (New-List $A, $G); $script:Targets['Microsoft Edge'] = $there; Invoke-AmTweakUndo $t; Assert-Equal (Get-List) ((New-List $A, $G).F -join ',') }

$c = Get-AmTweak 'taskbar-combine-always'; $adv = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; $pol = 'Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'
Test-That 'labels: "never combine" of v1.3.0 and the policy become "always"; undo returns' { Reset-Test; $script:FHKCU.CreateSubKey($adv).SetValue('TaskbarGlomLevel', 2, 'DWord'); $script:FHKCU.CreateSubKey($pol).SetValue('NoTaskGrouping', 1, 'DWord'); $a0 = Get-Dump; Invoke-AmTweakApply $c
    Assert-Equal (Read-AmRegValue $script:FHKCU $adv 'TaskbarGlomLevel').Value 0; Assert-Equal (Read-AmRegValue $script:FHKCU $adv 'MMTaskbarGlomLevel').Value 0; Assert-Equal (Read-AmRegValue $script:FHKCU $pol 'NoTaskGrouping').Exists $false; Assert-Equal (Get-AmTweakState $c) 'Applied'; Invoke-AmTweakUndo $c; Assert-Equal (Get-Dump) $a0 }
Test-That 'nothing in the playbook asks for labels' { $root = Split-Path $script:Src; $hit = @(Get-ChildItem (Join-Path $root 'Configuration'), $script:Src -Recurse -Include *.yml, *.ps1, *.bat, *.json | Select-String -Pattern "GlomLevel'?,? (value: |type: REG_DWORD, data: )?'?[12]\b" | ForEach-Object Path); if ($hit) { throw "$hit" }
    $y = [IO.File]::ReadAllText((Join-Path $root 'Configuration\tasks\registry.yml')); Assert-Equal ([regex]::Matches($y, "GlomLevel', type: REG_DWORD, data: '0'").Count) 2 }
Test-That 'the playbook removes the pins after Edge, and Edge.bat leaves the shortcut to it' { $root = Split-Path $script:Src; $y = [IO.File]::ReadAllText((Join-Path $root 'Configuration\tasks\components.yml')); $i = $y.IndexOf('-Id fix-taskbar-pins'); if ($i -lt $y.IndexOf('EDGE.bat') -or $i -lt $y.LastIndexOf('!file:')) { throw 'too early' }; -not ([IO.File]::ReadAllText((Join-Path $script:Src 'EDGE.bat')) -match '(?m)^\s*del .*User Pinned') }
Complete-Tests
