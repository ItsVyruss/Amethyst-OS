# Amethyst rollback (Windows must be running). Run from an elevated PowerShell:
#   powershell -ExecutionPolicy Bypass -File C:\AmethystBackup\Restore.ps1
# Options:
#   -AllServices     restore the start type of EVERY service that differs from the original
#                    snapshot (default: only services Amethyst can change)
#   -ResetPolicies   delete the policy keys and re-import the original export, removing
#                    policies the playbook ADDED (default: original values are re-imported only)
#
# What it restores: service/driver start types, scheduled task states, optional features,
# network bindings + NIC advanced properties, power plan, boot entry description, fsutil
# behaviours, branding values, and the exported registry keys.
# Also: optional capabilities (re-added from Windows Update) and every catalog tweak applied by
# Tweaks.ps1 (exact original values, moved Start shortcuts, Start layout, startup entries).
# What it CANNOT restore: removed AppX apps, Edge/OneDrive/Internet Explorer files, one-time
# cleanups (temp files, component store, Delivery Optimization cache). Use the
# System Restore point "Amethyst before playbook ..." or reinstall those apps.
param([switch]$AllServices, [switch]$ResetPolicies, [string]$BackupDir)

. "$PSScriptRoot\Common.ps1"
. "$PSScriptRoot\ServiceList.ps1"
$script:AmComponent = 'Restore'
$ErrorActionPreference = 'Continue'

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'Run this script from an elevated (Administrator) PowerShell.'; exit 1
}
if (-not $BackupDir) { $BackupDir = $script:AmOriginalDir }
if (-not (Test-Path (Join-Path $BackupDir 'services.csv'))) { Write-AmLog FAILED "No backup in $BackupDir"; exit 1 }
Write-AmLog INFO "Restoring from $BackupDir"

# ---- Rust shell: first, because its installer puts services and settings back that are restored below -------
$tw = Join-Path $PSScriptRoot 'Tweaks.ps1'
if (Test-Path (Join-Path $script:AmBackupRoot 'Tweaks\state\shell-winrust\state.json')) {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $tw -Mode Undo -Id shell-winrust
    if ($LASTEXITCODE -eq 0) { Write-AmLog APPLIED 'WinRust removed, File Explorer is the shell again' } else { Write-AmLog FAILED 'WinRust could not be removed completely (details in Amethyst-Apply.log)' }
}

# ---- Services ---------------------------------------------------------------------------------
$managed = foreach ($g in $AmServiceGroups.Values) { $g.Keys }
foreach ($row in Import-Csv (Join-Path $BackupDir 'services.csv')) {
    $base = ($row.Name -split '_')[0]
    if (-not $AllServices -and ($managed -notcontains $row.Name) -and ($managed -notcontains $base)) { continue }
    $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$($row.Name)"
    if (-not (Test-Path $key)) { continue }
    $cur = (Get-ItemProperty -Path $key -Name Start -ErrorAction SilentlyContinue).Start
    if ($null -eq $cur -or [int]$cur -eq [int]$row.Start) { continue }
    try {
        Set-ItemProperty -Path $key -Name Start -Value ([int]$row.Start) -Type DWord -ErrorAction Stop
        Write-AmLog APPLIED "$($row.Name) - Start $cur -> $($row.Start)"
    } catch {
        $mode = @{0='boot';1='system';2='auto';3='demand';4='disabled'}[[int]$row.Start]
        $out = & sc.exe config "$($row.Name)" start= $mode 2>&1
        if ($LASTEXITCODE -eq 0) { Write-AmLog APPLIED "$($row.Name) - Start $cur -> $($row.Start) (sc.exe)" }
        else { Write-AmLog FAILED "$($row.Name) - $out (protected service: use Restore-Offline.cmd from WinRE)" }
    }
}

# ---- Scheduled tasks ----------------------------------------------------------------------------
$taskCsv = Join-Path $BackupDir 'tasks.csv'
if (Test-Path $taskCsv) {
    foreach ($row in Import-Csv $taskCsv) {
        if ($row.State -eq 'Disabled') { continue }
        $t = Get-ScheduledTask -TaskPath $row.TaskPath -TaskName $row.TaskName -ErrorAction SilentlyContinue
        if ($t -and $t.State -eq 'Disabled') {
            try { Enable-ScheduledTask -TaskPath $row.TaskPath -TaskName $row.TaskName -ErrorAction Stop | Out-Null; Write-AmLog APPLIED "Task re-enabled: $($row.TaskPath)$($row.TaskName)" }
            catch { Write-AmLog FAILED "Task $($row.TaskPath)$($row.TaskName): $($_.Exception.Message)" }
        }
    }
}

# ---- Optional features --------------------------------------------------------------------------
$featCsv = Join-Path $BackupDir 'features.csv'
if (Test-Path $featCsv) {
    foreach ($row in Import-Csv $featCsv) {
        if ($row.State -ne 'Enabled') { continue }
        $f = Get-WindowsOptionalFeature -Online -FeatureName $row.FeatureName -ErrorAction SilentlyContinue
        if ($f -and $f.State -ne 'Enabled') {
            try { Enable-WindowsOptionalFeature -Online -FeatureName $row.FeatureName -NoRestart -All -ErrorAction Stop | Out-Null; Write-AmLog APPLIED "Feature re-enabled: $($row.FeatureName)" }
            catch { Write-AmLog FAILED "Feature $($row.FeatureName): $($_.Exception.Message)" }
        }
    }
}

# ---- Network bindings ---------------------------------------------------------------------------
$bindCsv = Join-Path $BackupDir 'netbindings.csv'
if (Test-Path $bindCsv) {
    foreach ($row in Import-Csv $bindCsv) {
        if ($row.Enabled -ne 'True') { continue }
        $b = Get-NetAdapterBinding -Name $row.Name -ComponentID $row.ComponentID -ErrorAction SilentlyContinue
        if ($b -and -not $b.Enabled) {
            try { Enable-NetAdapterBinding -Name $row.Name -ComponentID $row.ComponentID -ErrorAction Stop; Write-AmLog APPLIED "Binding re-enabled: $($row.Name) / $($row.ComponentID)" }
            catch { Write-AmLog FAILED "Binding $($row.Name) / $($row.ComponentID): $($_.Exception.Message)" }
        }
    }
}

# ---- Device power-saving values (only if v1.0.5 - v1.0.8 changed them) -------------------------
$psCsv = Join-Path $script:AmBackupRoot 'powersaving-original.csv'
if (Test-Path $psCsv) {
    foreach ($row in Import-Csv $psCsv) {
        try {
            Set-ItemProperty -Path "Registry::$($row.Key)" -Name $row.Value -Value ([int]$row.Data) -Type DWord -ErrorAction Stop
            Write-AmLog APPLIED "Device value restored: $($row.Key)\$($row.Value) = $($row.Data)"
        } catch { Write-AmLog FAILED "Device value $($row.Key)\$($row.Value): $($_.Exception.Message) (Enum keys may need TrustedInstaller)" }
    }
}

# ---- Registry exports ---------------------------------------------------------------------------
$policyMap = @{ 'policies-hklm.reg' = 'HKLM\SOFTWARE\Policies'; 'policies-hkcu.reg' = 'HKCU\Software\Policies' }
foreach ($reg in Get-ChildItem $BackupDir -Filter *.reg | Where-Object Name -ne 'services-offline.reg') {
    if ($ResetPolicies -and $policyMap.ContainsKey($reg.Name)) {
        & reg.exe delete $policyMap[$reg.Name] /f 2>&1 | Out-Null
    }
    $out = & reg.exe import $reg.FullName 2>&1
    if ($LASTEXITCODE -eq 0) { Write-AmLog APPLIED "Imported $($reg.Name)" } else { Write-AmLog FAILED "Import $($reg.Name): $out" }
}

# ---- Power plan -----------------------------------------------------------------------------------
$pwr = Join-Path $BackupDir 'power-active.txt'
if (Test-Path $pwr) {
    $guid = (Get-Content $pwr -Raw).Trim()
    # The recorded plan can be Amethyst's own (backup folder deleted between two runs): use Balanced.
    if ($guid -eq '11111111-1111-1111-1111-111111111111') { $guid = '381b4222-f694-41f0-9685-ff5bb260df2e' }
    & powercfg.exe /setactive $guid 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) {
        & powercfg.exe /import (Join-Path $BackupDir 'power-active.pow') $guid 2>&1 | Out-Null
        & powercfg.exe /setactive $guid 2>&1 | Out-Null
    }
    if ($LASTEXITCODE -eq 0) { Write-AmLog APPLIED "Power plan $guid re-activated" } else { Write-AmLog FAILED "Could not re-activate power plan $guid" }
}

# ---- Boot entry description, fsutil, branding ------------------------------------------------------
$bd = Join-Path $BackupDir 'boot-description.txt'
if (Test-Path $bd) {
    $d = (Get-Content $bd -Raw).Trim()
    & bcdedit.exe /set '{current}' description "$d" | Out-Null
    if ($LASTEXITCODE -eq 0) { Write-AmLog APPLIED "Boot entry description -> '$d'" } else { Write-AmLog FAILED 'bcdedit description restore failed' }
}
$vj = Join-Path $BackupDir 'values.json'
if (Test-Path $vj) {
    $v = Get-Content $vj -Raw | ConvertFrom-Json
    foreach ($b in 'disablecompression','encryptpagingfile','disableencryption') {
        $txt = [string]$v.Fsutil.$b
        if ($txt -match '=\s*(\d)') { & fsutil.exe behavior set $b $Matches[1] | Out-Null; Write-AmLog APPLIED "fsutil $b -> $($Matches[1])" }
    }
    $cvKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    # Only a value that Amethyst wrote is put back. Otherwise the version name from before a Windows feature
    # update (24H2) would replace the present one, or an owner name you entered since would be lost.
    $nowCv = Get-ItemProperty $cvKey
    foreach ($n in 'RegisteredOwner','RegisteredOrganization','EditionSubVersion','DisplayVersion') {
        if ($null -ne $v.$n -and [string]$nowCv.$n -like 'Amethyst*') { Set-ItemProperty -Path $cvKey -Name $n -Value $v.$n -ErrorAction SilentlyContinue; Write-AmLog APPLIED "$n -> '$($v.$n)'" }
    }
    if ($null -ne $v.SvcHostSplitThresholdInKB) {
        Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control' -Name SvcHostSplitThresholdInKB -Value ([uint32]$v.SvcHostSplitThresholdInKB) -Type DWord -ErrorAction SilentlyContinue
        Write-AmLog APPLIED "SvcHostSplitThresholdInKB -> $($v.SvcHostSplitThresholdInKB)"
    }
    $label = (Get-Volume -DriveLetter $env:SystemDrive.TrimEnd(':') -ErrorAction SilentlyContinue).FileSystemLabel
    if ($null -ne $v.SystemVolumeLabel -and [string]$label -like 'Amethyst*') {   # builds before v1.1.0 set it
        try { Set-Volume -DriveLetter $env:SystemDrive.TrimEnd(':') -NewFileSystemLabel $v.SystemVolumeLabel -ErrorAction Stop; Write-AmLog APPLIED "Volume label -> '$($v.SystemVolumeLabel)'" } catch { Write-AmLog FAILED "Volume label: $_" }
    }
    if ($v.ComputerName -and $v.ComputerName -ne $env:COMPUTERNAME) {
        Write-AmLog INFO "Computer name was '$($v.ComputerName)'. Rename manually if wanted: Rename-Computer -NewName '$($v.ComputerName)'"
    }
}

# ---- Optional capabilities removed by Features.ps1 (needs Windows Update access) -----------------
$capCsv = Join-Path $script:AmBackupRoot 'capabilities-original.csv'
if (Test-Path $capCsv) {
    foreach ($row in Import-Csv $capCsv) {
        if ($row.State -ne 'Installed') { continue }
        $c = Get-WindowsCapability -Online -Name $row.Name -ErrorAction SilentlyContinue
        if ($c -and $c.State -ne 'Installed') {
            try { Add-WindowsCapability -Online -Name $row.Name -ErrorAction Stop | Out-Null; Write-AmLog APPLIED "Capability re-added: $($row.Name)" }
            catch { Write-AmLog FAILED "Capability $($row.Name): $($_.Exception.Message) (needs Windows Update / internet)" }
        }
    }
}

# ---- Catalog tweaks (Tweaks.ps1): exact per-value originals --------------------------------------
# Runs for the user executing Restore.ps1 plus the Default profile. Other user accounts: sign in
# as that user and run  .\Tweaks.ps1 -Mode Undo -All  from an elevated PowerShell.
$tw = Join-Path $PSScriptRoot 'Tweaks.ps1'
if ((Test-Path $tw) -and ((Test-Path (Join-Path $script:AmBackupRoot 'Tweaks\registry-originals.json')) -or (Test-Path (Join-Path $script:AmBackupRoot 'Tweaks\settings-originals.json')))) {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $tw -Mode Undo -All -IncludeDefaultProfile
    if ($LASTEXITCODE -eq 0) { Write-AmLog APPLIED 'Catalog tweaks undone (details in Amethyst-Apply.log)' }
    else { Write-AmLog FAILED 'Some catalog tweaks could not be undone (details in Amethyst-Apply.log and Tweaks\history.csv)' }
}

$rc = Complete-AmRun
Write-Host ''
Write-Host 'Restart Windows to finish the rollback.'
exit $rc
