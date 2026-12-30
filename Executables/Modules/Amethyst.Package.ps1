# Amethyst configurations: export the tweaks you use as .json or .apbx, and import them on another PC.
#
# An import only ever reads the list of tweak ids from the file. Scripts, registry values or anything else in it
# is ignored: what is applied always comes from the tweaks installed on this PC. So a file from a stranger can
# choose tweaks, but cannot bring its own code. You see the list and confirm it before anything changes.

$script:AmSelectionFile = 'amethyst-selection.json'

function New-AmSelection([string]$Name, [string[]]$Ids) {
    $l = @($Ids | Select-Object -Unique)
    [pscustomobject][ordered]@{ Format = 'amethyst-selection'; Version = 1; Name = $Name; Created = (Get-Date).ToString('s'); Tweaks = $l; Check = (Get-AmSelectionCheck $l)
        # Everything below is for the reader. An import does not use it: it takes the values from the tweaks on the PC.
        Compatibility = [ordered]@{ Windows = 'Windows 11 24H2, 25H2, 26H1, 26H2'; Builds = @(26100, 26200, 26300, 28000); Hardware = 'Every tweak checks the PC itself and is skipped where it does not fit.' }
        Dependencies = @(if ($l -contains 'shell-winrust') { $w = Get-AmWinRustConfig; [ordered]@{ Name = 'WinRust'; Version = $w.version; Url = $w.url; Sha256 = $w.sha256; Size = $w.size; License = $w.license; Included = $false; Parts = @($w.components | ForEach-Object { $_.name }) } })
        Rollback = 'Original values are recorded in C:\AmethystBackup before the first change. Undo: C:\AmethystBackup\Amethyst-Tweaks.cmd, or Tweaks.ps1 -Mode Undo -Run last.'
        Contents = @(foreach ($i in $l) { $t = $AmTweaks | Where-Object { $_.Id -ceq $i } | Select-Object -First 1; if ($t) { [ordered]@{ Id = $i; Name = $t.Name; Category = $t.Category; Risk = (Get-AmRisk $t); Restart = $t.Restart; Undo = $t.Reversible } } }) }
}
# Finds a damaged or half edited list. It is no protection against a person who wants to change it.
function Get-AmSelectionCheck([string[]]$Ids) {
    $h = [Security.Cryptography.SHA256]::Create(); try { -join ($h.ComputeHash([Text.Encoding]::UTF8.GetBytes((@($Ids) -join "`n"))) | ForEach-Object { $_.ToString('x2') }) } finally { $h.Dispose() }
}
# Checks a selection from a file. Returns the usable ids and the rejected ones with the reason.
function Test-AmSelection([string]$Json) {
    if ($Json.Length -gt 200KB) { throw 'the file is too large to be an Amethyst configuration' }
    try { $s = $Json | ConvertFrom-Json } catch { throw 'the file is not an Amethyst configuration' }
    if ($s.Format -ne 'amethyst-selection') { throw 'the file is not an Amethyst configuration' }
    if ([string]$s.Version -ne '1') { throw "the file was made by a newer version of Amethyst (format $($s.Version))" }
    if ($s.Check -and [string]$s.Check -cne (Get-AmSelectionCheck @($s.Tweaks | ForEach-Object { [string]$_ }))) { throw 'the list of tweaks is damaged or was changed by hand. Export it again, or delete the line "Check"' }
    $ok = @(); $bad = @()
    foreach ($id in @($s.Tweaks | Select-Object -Unique)) {
        $t = $AmTweaks | Where-Object { $_.Id -ceq [string]$id } | Select-Object -First 1
        if (-not $t) { $bad += [pscustomobject]@{ Id = ([string]$id -replace '[^\w\-]', '?'); Why = 'unknown in this version' } }
        elseif ($t.Tier -eq 'Retired') { $bad += [pscustomobject]@{ Id = $t.Id; Why = 'no longer offered' } }
        elseif ($t.Tier -eq 'Experimental') { $bad += [pscustomobject]@{ Id = $t.Id; Why = 'experimental: apply it yourself with -AllowExperimental' } }
        elseif ($t.Reversible -eq 'No') { $bad += [pscustomobject]@{ Id = $t.Id; Why = 'one-time action' } }
        else { $ok += $t.Id }
    }
    [pscustomobject]@{ Name = ([string]$s.Name -replace '[^\w\-. ]', '_'); Ids = $ok; Rejected = $bad }
}
function Get-Am7Zip { foreach ($p in (Join-Path $env:ProgramFiles '7-Zip\7z.exe'), (Join-Path ${env:ProgramFiles(x86)} '7-Zip\7z.exe')) { if ($p -and (Test-Path -LiteralPath $p)) { return $p } } }

# Files of a stand-alone playbook that applies the selection: path inside the package -> text.
function Get-AmPackageText($Selection) {
    $md5 = [Security.Cryptography.MD5]::Create(); $guid = [guid]$md5.ComputeHash([Text.Encoding]::UTF8.GetBytes("amethyst-selection|$($Selection.Name)")); $md5.Dispose()
    $esc = [Security.SecurityElement]::Escape($Selection.Name); $n = $Selection.Tweaks.Count; $net = if (@($Selection.Dependencies).Count) { "`n    <Requirements>`n        <Requirement>Internet</Requirement>`n    </Requirements>" }; $dep = if ($net) { ' Downloads WinRust from its GitHub release and checks it before use.' }
    $conf = @"
<?xml version="1.0" encoding="utf-8"?>
<Playbook>
    <Name>AmethystConfiguration</Name>
    <Username>Amethyst</Username>
    <UniqueId>$guid</UniqueId>
    <Title>Amethyst configuration: $esc</Title>
    <ShortDescription>$n tweaks, exported from Amethyst OS.</ShortDescription>
    <Description>Applies $n tweaks of Amethyst OS. Original values are recorded first in C:\AmethystBackup. Undo them with C:\AmethystBackup\Amethyst-Tweaks.cmd.$dep</Description>
    <Version>1.0.0</Version>
    <SupportedBuilds>
        <string>26100</string>
        <string>26200</string>
        <string>26300</string>
        <string>28000</string>
    </SupportedBuilds>$net
    <Overhaul>false</Overhaul>
    <UseKernelDriver>false</UseKernelDriver>
    <EstimatedMinutes>2</EstimatedMinutes>
</Playbook>
"@
    $main = @'
title: Amethyst configuration
description: Applies the tweaks listed in Executables\amethyst-selection.json
privilege: trustedInstaller
actions:
  - !status: {status: 'Preparing the undo tools'}
  - !powerShell:
      command: '& .\Install-Engine.ps1; exit $LASTEXITCODE'
      exeDir: true
      runas: currentUserElevated
      wait: true
      weight: 1
      handleExitCodes: {'!0': halt}
  - !status: {status: 'Applying your configuration'}
  - !powerShell:
      command: '& .\Tweaks.ps1 -Mode Import -Path .\amethyst-selection.json -Yes; exit $LASTEXITCODE'
      exeDir: true
      runas: currentUserElevated
      wait: true
      weight: 10
      handleExitCodes: {'!0': error}
'@
    # Puts the engine next to the records, so that Undo works on a PC that never had Amethyst OS.
    # An engine that is already there is kept: it may be newer.
    $inst = @'
. "$PSScriptRoot\Common.ps1"
$script:AmComponent = 'Configuration'
try {
    # Keep an engine only when the folder belongs to the administrators; anyone could have prepared any other one.
    $owner = (Get-Acl -LiteralPath $script:AmBackupRoot).GetOwner([Security.Principal.SecurityIdentifier]).Value
    if ($owner -in 'S-1-5-32-544', 'S-1-5-18' -and (Test-Path -LiteralPath (Join-Path $script:AmBackupRoot 'Modules\Amethyst.Engine.ps1'))) { exit 0 }
    & icacls.exe $script:AmBackupRoot /setowner '*S-1-5-32-544' /T /C /Q 2>&1 | Out-Null
    foreach ($f in 'Common.ps1', 'ServiceList.ps1', 'Tweaks.ps1', 'TweakCatalog.ps1', 'Amethyst-Tweaks.cmd', 'Install.ps1') { Copy-Item -LiteralPath (Join-Path $PSScriptRoot $f) -Destination $script:AmBackupRoot -Force -ErrorAction Stop }
    foreach ($d in 'Modules', 'Catalog', 'Config') { Copy-Item -LiteralPath (Join-Path $PSScriptRoot $d) -Destination $script:AmBackupRoot -Recurse -Force -ErrorAction Stop }
    # These scripts are started as administrator: only administrators may change them.
    $o = & icacls.exe $script:AmBackupRoot /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' /Q 2>&1
    if ($LASTEXITCODE -ne 0) { throw "$o" }
    & icacls.exe "$script:AmBackupRoot\*" /reset /T /C /Q 2>&1 | Out-Null
} catch { Write-AmLog FAILED "The undo tools could not be installed, nothing was changed: $($_.Exception.Message)"; exit 1 }
exit 0
'@
    @{ 'playbook.conf' = $conf; 'Configuration\main.yml' = $main; 'Executables\Install-Engine.ps1' = $inst; "Executables\$script:AmSelectionFile" = ($Selection | ConvertTo-Json -Depth 5) }
}
function Export-AmSelection([string]$Path, [string]$Name, [string[]]$Ids) {
    if (-not $Ids.Count) { throw 'there is nothing to export: no tweak is applied or selected' }
    if (Test-Path -LiteralPath $Path) { throw "'$Path' already exists" }
    $Path = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
    $sel = New-AmSelection $Name $Ids
    if ($Path -like '*.json') { [IO.File]::WriteAllText($Path, ($sel | ConvertTo-Json -Depth 5)); return $Path }
    if ($Path -notlike '*.apbx') { throw 'the file name has to end with .json or .apbx' }
    $z = Get-Am7Zip; if (-not $z) { throw 'an .apbx needs 7-Zip (https://www.7-zip.org). Export as .json instead.' }
    $work = Join-Path $env:TEMP "amethyst-export-$([guid]::NewGuid().ToString('N'))"
    try {
        New-Item -ItemType Directory -Path (Join-Path $work 'Configuration'), (Join-Path $work 'Executables') -Force | Out-Null
        foreach ($f in 'Common.ps1', 'ServiceList.ps1', 'Tweaks.ps1', 'TweakCatalog.ps1', 'Amethyst-Tweaks.cmd', 'Install.ps1') { Copy-Item -LiteralPath (Join-Path $script:AmRoot $f) -Destination (Join-Path $work 'Executables') -ErrorAction Stop }
        foreach ($d in 'Modules', 'Catalog', 'Config') { Copy-Item -LiteralPath (Join-Path $script:AmRoot $d) -Destination (Join-Path $work 'Executables') -Recurse -ErrorAction Stop }
        $files = Get-AmPackageText $sel
        foreach ($f in $files.Keys) { [IO.File]::WriteAllText((Join-Path $work $f), ($files[$f] -replace "`r?`n", "`r`n")) }
        $out = & $z a -t7z -mx=5 '-pmalte' $Path (Join-Path $work 'playbook.conf') (Join-Path $work 'Configuration') (Join-Path $work 'Executables') 2>&1   # the password every AME playbook uses
        if ($LASTEXITCODE -ne 0) { throw "7-Zip ended with code ${LASTEXITCODE}: $(@($out) | Select-Object -Last 2)" }
    } finally { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
    $Path
}
function Import-AmSelection([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "'$Path' does not exist" }
    $Path = (Get-Item -LiteralPath $Path -Force).FullName; $len = (Get-Item -LiteralPath $Path -Force).Length   # a full path can never look like a switch of 7-Zip
    if ($len -gt 20MB -or ($Path -like '*.json' -and $len -gt 200KB)) { throw 'the file is too large to be an Amethyst configuration' }
    if ($Path -like '*.json') { return (Test-AmSelection (Get-Content -LiteralPath $Path -Raw -Encoding UTF8)) }
    if ($Path -notlike '*.apbx') { throw 'choose a .json or .apbx file' }
    $z = Get-Am7Zip; if (-not $z) { throw 'reading an .apbx needs 7-Zip (https://www.7-zip.org)' }
    # Size first: a prepared package could unpack to more than the memory of the PC.
    $size = (& $z l -slt '-pmalte' $Path "Executables\$script:AmSelectionFile" 2>$null | Out-String)
    if ($size -match '(?m)^Size = (\d+)' -and [long]$Matches[1] -gt 200KB) { throw 'the file is too large to be an Amethyst configuration' }
    # Printed to the screen output of 7-Zip (-so): nothing from the package is written to the drive.
    $text = (& $z e -so '-pmalte' $Path "Executables\$script:AmSelectionFile" 2>$null | Out-String)
    if ($LASTEXITCODE -ne 0 -or -not $text.Trim()) { throw 'this .apbx is not a configuration exported by Amethyst OS. Open other playbooks with AME Wizard.' }
    Test-AmSelection $text
}
