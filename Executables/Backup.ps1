# Amethyst pre-change backup. Runs FIRST (PIS.yml), as the signed-in user elevated.
#
# Creates %SystemDrive%\AmethystBackup\Original (only on the first run, so re-running the
# playbook never overwrites the true original state; later runs go to Run-<timestamp>):
#   services.csv / tasks.csv / features.csv / netbindings.csv   - original states
#   *.reg                                                        - exports of keys the playbook edits
#   power-active.txt + power-active.pow                          - original power plan
#   bcd-backup.bcd + boot-description.txt                        - BCD store backup
#   values.json                                                  - branding / fsutil / misc values
#   services-offline.reg + ..\Restore-Offline.cmd                - WinRE (no PowerShell) service rollback
# and a System Restore point.
#
# Exit codes: 0 = backup OK (restore point created, or not created and the user chose to continue)
#             1 = backup failed, or no restore point and the user chose to stop
#                 -> the playbook is halted before any change is made

# If launched as a 32-bit PowerShell on 64-bit Windows, System Restore (WMI) and DISM calls fail
# with misleading errors such as 'invalid parameter'. Re-launch in the 64-bit PowerShell.
if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
    & "$env:windir\sysnative\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath
    exit $LASTEXITCODE
}

. "$PSScriptRoot\Common.ps1"
. "$PSScriptRoot\ServiceList.ps1"
$script:AmComponent = 'Backup'
$ErrorActionPreference = 'Continue'
$critical = $false

$dir = if (Test-Path (Join-Path $script:AmOriginalDir 'services.csv')) {
    Join-Path $script:AmBackupRoot ('Run-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
} else { $script:AmOriginalDir }
New-Item -ItemType Directory -Path $dir -Force | Out-Null
Write-AmLog INFO "Backup directory: $dir (build $(Get-AmBuild))"

# ---- Services (all of them: cheap and makes Restore.ps1 complete) ----------------------------
try {
    Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Services' | ForEach-Object {
        $p = Get-ItemProperty -Path $_.PSPath -ErrorAction SilentlyContinue
        if ($null -ne $p.Start) { [pscustomobject]@{ Name = $_.PSChildName; Start = [int]$p.Start } }
    } | Export-Csv -Path (Join-Path $dir 'services.csv') -NoTypeInformation -Encoding UTF8
    Write-AmLog APPLIED 'Service start types saved (services.csv)'
} catch { Write-AmLog FAILED "Service snapshot failed: $_"; $critical = $true }

# ---- Scheduled tasks -------------------------------------------------------------------------
try {
    Get-ScheduledTask | Select-Object TaskPath, TaskName, @{n='State';e={[string]$_.State}} |
        Export-Csv -Path (Join-Path $dir 'tasks.csv') -NoTypeInformation -Encoding UTF8
    Write-AmLog APPLIED 'Scheduled task states saved (tasks.csv)'
} catch { Write-AmLog FAILED "Scheduled task snapshot failed: $_"; $critical = $true }

# ---- Optional features touched by Features.ps1 ------------------------------------------------
try {
    # Must list every feature Features.ps1 can disable, or Restore.ps1 cannot re-enable it.
    'SMB1Protocol','TelnetClient','TFTP','MicrosoftWindowsPowerShellV2Root','WorkFolders-Client','Printing-XPSServices-Features','Recall' | ForEach-Object {
        $f = Get-WindowsOptionalFeature -Online -FeatureName $_ -ErrorAction SilentlyContinue
        if ($f) { [pscustomobject]@{ FeatureName = $_; State = [string]$f.State } }
    } | Export-Csv -Path (Join-Path $dir 'features.csv') -NoTypeInformation -Encoding UTF8
    Write-AmLog APPLIED 'Optional feature states saved (features.csv)'
} catch { Write-AmLog WARN "Optional feature snapshot failed: $_" }

# ---- Network adapter bindings (changed by builds before v1.1.0) ---------------------------------
try {
    Get-NetAdapterBinding -ErrorAction Stop | Select-Object Name, ComponentID, Enabled |
        Export-Csv -Path (Join-Path $dir 'netbindings.csv') -NoTypeInformation -Encoding UTF8
    Write-AmLog APPLIED 'Network bindings saved (netbindings.csv)'
} catch { Write-AmLog WARN "Network binding snapshot failed: $_" }

# ---- Registry exports -------------------------------------------------------------------------
$regExports = [ordered]@{
    'policies-hklm'      = 'HKLM\SOFTWARE\Policies'
    'policies-hkcu'      = 'HKCU\Software\Policies'
    'explorer-advanced'  = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
    'user-shell-folders' = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
    'content-delivery'   = 'HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
    'search-hkcu'        = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Search'
    'personalize'        = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
    'desktop'            = 'HKCU\Control Panel\Desktop'
    'oeminformation'     = 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\OEMInformation'
    'maintenance'        = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\Maintenance'
    'afd-parameters'     = 'HKLM\SYSTEM\CurrentControlSet\Services\AFD\Parameters'
    'nic-class'          = 'HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}'
    # File Explorer "Gallery" (deleted by registry.yml); absent before 23H2 -> WARN only.
    'gallery'            = 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Desktop\NameSpace_41040327\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}'
}
foreach ($e in $regExports.GetEnumerator()) {
    $file = Join-Path $dir ($e.Key + '.reg')
    $out = & reg.exe export $e.Value $file /y 2>&1
    if ($LASTEXITCODE -eq 0) { Write-AmLog APPLIED "Exported $($e.Value)" }
    else { Write-AmLog WARN "Could not export $($e.Value) (may not exist yet): $out" }
}

# ---- Single values ------------------------------------------------------------------------------
try {
    $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $fs = @{}
    foreach ($b in 'disablecompression','encryptpagingfile','disableencryption') {
        $fs[$b] = ((& fsutil.exe behavior query $b) -join ' ')
    }
    $sysVol = Get-Volume -DriveLetter $env:SystemDrive.TrimEnd(':') -ErrorAction SilentlyContinue
    [ordered]@{
        Build                  = Get-AmBuild
        ComputerName           = $env:COMPUTERNAME
        RegisteredOwner        = $cv.RegisteredOwner
        RegisteredOrganization = $cv.RegisteredOrganization
        EditionSubVersion      = $cv.EditionSubVersion
        DisplayVersion         = $cv.DisplayVersion
        SvcHostSplitThresholdInKB = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control' -ErrorAction SilentlyContinue).SvcHostSplitThresholdInKB
        SystemVolumeLabel      = if ($sysVol) { $sysVol.FileSystemLabel } else { $null }
        Fsutil                 = $fs
    } | ConvertTo-Json -Depth 4 | Set-Content -Path (Join-Path $dir 'values.json') -Encoding UTF8
    Write-AmLog APPLIED 'Branding / fsutil values saved (values.json)'
} catch { Write-AmLog WARN "Value snapshot failed: $_" }

# ---- Power plan --------------------------------------------------------------------------------
$active = (& powercfg.exe /getactivescheme) -join ' '
if ($active -match '([0-9a-fA-F-]{36})') {
    $Matches[1] | Set-Content (Join-Path $dir 'power-active.txt')
    & powercfg.exe /export (Join-Path $dir 'power-active.pow') $Matches[1] | Out-Null
    Write-AmLog APPLIED "Active power plan saved ($($Matches[1]))"
} else { Write-AmLog WARN "Could not read active power plan: $active" }

# ---- BCD / WinRE --------------------------------------------------------------------------------
$bcdOut = & bcdedit.exe /export (Join-Path $dir 'bcd-backup.bcd') 2>&1
if ($LASTEXITCODE -eq 0) { Write-AmLog APPLIED 'BCD store exported (bcd-backup.bcd)' } else { Write-AmLog WARN "BCD export failed: $bcdOut" }
$desc = (& bcdedit.exe /enum '{current}' 2>&1) | Where-Object { $_ -match '^description\s+(.+)$' } | ForEach-Object { $Matches[1].Trim() } | Select-Object -First 1
if ($desc) { $desc | Set-Content (Join-Path $dir 'boot-description.txt') -Encoding UTF8 }
& reagentc.exe /info 2>&1 | Set-Content (Join-Path $dir 'winre-info.txt') -Encoding UTF8
if ((Get-Content (Join-Path $dir 'winre-info.txt') -Raw) -match 'Disabled') {
    Write-AmLog WARN 'WinRE is DISABLED on this system (reagentc /info). Offline recovery options will be limited; consider "reagentc /enable".'
}

# ---- Offline (WinRE) service rollback -----------------------------------------------------------
if ($dir -eq $script:AmOriginalDir) {
    try {
        $cs = '{0:D3}' -f [int](Get-ItemProperty 'HKLM:\SYSTEM\Select').Current
        $lines = @('Windows Registry Editor Version 5.00', '')
        $names = @(foreach ($g in $AmServiceGroups.Values) { $g.Keys }) | Select-Object -Unique
        # Per-user instances of template services (e.g. OneSyncSvc_1a2b3) are changed by Services.ps1 too.
        $allSvc = @(Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Services' -ErrorAction SilentlyContinue | ForEach-Object { $_.PSChildName })
        $names = @($names) + @(foreach ($n in @($names)) { $allSvc | Where-Object { $_ -like "${n}_*" } })
        foreach ($n in $names) {
            $p = Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\$n" -Name Start -ErrorAction SilentlyContinue
            if ($null -ne $p) {
                $lines += "[HKEY_LOCAL_MACHINE\AME_OFFLINE_SYSTEM\ControlSet$cs\Services\$n]"
                $lines += ('"Start"=dword:{0:x8}' -f [int]$p.Start)
                $lines += ''
            }
        }
        $lines | Out-File -FilePath (Join-Path $dir 'services-offline.reg') -Encoding Unicode
        Copy-Item -Path "$PSScriptRoot\Restore-Offline.cmd" -Destination $script:AmBackupRoot -Force
        Write-AmLog APPLIED "Offline service rollback prepared (ControlSet$cs, $(($lines | Where-Object { $_ -like '"Start"*' }).Count) services)"
    } catch { Write-AmLog FAILED "Offline rollback preparation failed: $_"; $critical = $true }
}

# Removed Store apps cannot be put back by a script. The list says which ones there were, to get them from the Store again.
try {
    Get-AppxPackage -AllUsers -ErrorAction Stop | Where-Object { -not $_.IsFramework } | Sort-Object Name | Select-Object Name, Version, PackageFamilyName, NonRemovable | Export-Csv -Path (Join-Path $dir 'apps.csv') -NoTypeInformation -Encoding UTF8
    Write-AmLog APPLIED 'List of the installed Store apps saved'
} catch { Write-AmLog WARN "List of Store apps failed: $_" }

# Ship the restore tooling next to the backup so it works without the playbook files
foreach ($f in 'Restore.ps1','Common.ps1','ServiceList.ps1','Measure.ps1','Tweaks.ps1','TweakCatalog.ps1','Amethyst-Tweaks.cmd','RestorePoint-Diag.ps1','SelfTest.ps1','Install.ps1') {
    Copy-Item -Path (Join-Path $PSScriptRoot $f) -Destination $script:AmBackupRoot -Force -ErrorAction SilentlyContinue
}
foreach ($d in 'Modules','Catalog','Config') {
    $to = Join-Path $script:AmBackupRoot $d; New-Item -ItemType Directory -Path $to -Force | Out-Null
    Get-ChildItem -LiteralPath $to -File | Remove-Item -Force -ErrorAction SilentlyContinue
    Copy-Item -Path (Join-Path $PSScriptRoot "$d\*") -Destination $to -Force -ErrorAction SilentlyContinue
}
# Without these files nothing could be undone later: compare every copy with its source.
$lost = @(foreach ($s in @('Restore.ps1','Common.ps1','ServiceList.ps1','Tweaks.ps1','TweakCatalog.ps1','Amethyst-Tweaks.cmd','Install.ps1') + @(foreach ($d in 'Modules','Catalog','Config') { Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot $d) -File | ForEach-Object { "$d\$($_.Name)" } })) {
    $to = Join-Path $script:AmBackupRoot $s
    if (-not (Test-Path -LiteralPath $to) -or (Get-FileHash -LiteralPath $to).Hash -ne (Get-FileHash -LiteralPath (Join-Path $PSScriptRoot $s)).Hash) { $s }
})
if ($lost.Count) { Write-AmLog FAILED "The undo tools could not be copied: $($lost -join ', ')"; $critical = $true } else { Write-AmLog APPLIED 'Undo tools copied and compared' }
# Scripts in this folder are started as administrator, but folders in C:\ can be changed by every user of the
# PC by default. Only administrators may change it from now on; everyone can still read it. (Well-known SIDs:
# S-1-5-32-544 Administrators, S-1-5-18 SYSTEM, S-1-5-32-545 Users.)
try {
    & icacls.exe $script:AmBackupRoot /setowner '*S-1-5-32-544' /T /C /Q 2>&1 | Out-Null
    $o = & icacls.exe $script:AmBackupRoot /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' /Q 2>&1
    if ($LASTEXITCODE -ne 0) { throw "$o" }
    & icacls.exe "$script:AmBackupRoot\*" /reset /T /C /Q 2>&1 | Out-Null
    $eb = Join-Path $script:AmBackupRoot 'EdgeBookmarks'   # personal: not readable for other accounts
    if (Test-Path -LiteralPath $eb) { & icacls.exe $eb /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' /Q 2>&1 | Out-Null }
    Write-AmLog APPLIED "Only administrators can change $script:AmBackupRoot"
} catch { Write-AmLog WARN "Could not protect $script:AmBackupRoot from changes by other users: $($_.Exception.Message)" }

if ($critical) {
    Write-AmLog FAILED 'Critical backup step failed - halting before any system change.'
    exit 1
}

# ---- System Restore point -------------------------------------------------------------------------
# Staged so the log shows exactly which step fails ("invalid parameter" / 0x80070057 alone is
# ambiguous: it can come from Enable-ComputerRestore, from Checkpoint-Computer, from the WMI
# provider or from VSS). On failure a full diagnostic is written to RestorePoint-Diag.txt.
# Stand-alone check (read-only unless -TryCreate): C:\AmethystBackup\RestorePoint-Diag.ps1
$script:AmComponent = 'RestorePoint'
$rpOk = $false
$rpReason = $null
$drive = "$env:SystemDrive\"
$srKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
$oldFreq = (Get-ItemProperty -Path $srKey -Name SystemRestorePointCreationFrequency -ErrorAction SilentlyContinue).SystemRestorePointCreationFrequency
# Plain ASCII, no ':' or other punctuation: keeps the description valid for every SR/VSS code path.
$label = 'Amethyst before playbook ' + (Get-Date -Format 'yyyy-MM-dd HHmm')

# Full error detail: exception type, HRESULT, error id and every inner exception.
function Format-AmError($e) {
    $parts = @()
    $ex = if ($e -is [System.Management.Automation.ErrorRecord]) { $e.Exception } elseif ($e -is [Exception]) { $e } else { $null }
    if (-not $ex) { return [string]$e }
    $depth = 0
    while ($ex -and $depth -lt 5) {
        $hr = if ($ex.HResult) { ' HRESULT 0x{0:X8}' -f $ex.HResult } else { '' }
        $parts += ('{0}: {1}{2}' -f $ex.GetType().Name, ([string]$ex.Message).Trim(), $hr)
        $ex = $ex.InnerException; $depth++
    }
    if ($e -is [System.Management.Automation.ErrorRecord] -and $e.FullyQualifiedErrorId) { $parts += "ErrorId=$($e.FullyQualifiedErrorId)" }
    $parts -join ' | '
}

function Write-AmRestoreDiag {
    $f = Join-Path $script:AmBackupRoot 'RestorePoint-Diag.txt'
    $out = @("Amethyst restore point diagnostic $(Get-Date -Format s)")
    try { $os = Get-CimInstance Win32_OperatingSystem; $out += "OS: $($os.Caption) $($os.Version) UBR $((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').UBR)" } catch {}
    try { $cs = Get-CimInstance Win32_ComputerSystem; $out += "Model: $($cs.Manufacturer) $($cs.Model) HypervisorPresent=$($cs.HypervisorPresent)" } catch {}
    try { $v = Get-Volume -DriveLetter $env:SystemDrive.TrimEnd(':'); $out += ('System volume: {0} free {1:N1} GB of {2:N1} GB, FS {3}' -f $env:SystemDrive, ($v.SizeRemaining/1GB), ($v.Size/1GB), $v.FileSystem) } catch {}
    $out += '--- SystemRestore registry'; $out += (Get-ItemProperty $srKey -ErrorAction SilentlyContinue | Out-String).Trim()
    $out += '--- SystemRestore policy';   $out += (Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore' -ErrorAction SilentlyContinue | Out-String).Trim()
    foreach ($s in 'VSS','swprv') { $out += "Service $s : $((Get-Service $s -ErrorAction SilentlyContinue).Status) Start=$((Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\$s" -ErrorAction SilentlyContinue).Start)" }
    $out += '--- vssadmin list shadowstorage'; $out += (& vssadmin.exe list shadowstorage 2>&1) -join "`r`n"
    $out += '--- vssadmin list writers (state/error only)'
    $out += ((& vssadmin.exe list writers 2>&1) | Where-Object { $_ -match "Writer name|State|Last error" }) -join "`r`n"
    $out += '--- Existing restore points'
    $out += (Get-ComputerRestorePoint -ErrorAction SilentlyContinue | Select-Object SequenceNumber, CreationTime, Description | Out-String).Trim()
    $out += '--- Recent SR / VSS events (last 2 hours)'
    try {
        $ev = Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'SRService','VSS','Microsoft-Windows-SystemRestore'; StartTime = (Get-Date).AddHours(-2) } -MaxEvents 20 -ErrorAction Stop
        $out += ($ev | ForEach-Object { '{0} {1} id={2}: {3}' -f $_.TimeCreated, $_.ProviderName, $_.Id, (($_.Message -replace '\s+', ' ').Trim()) }) -join "`r`n"
    } catch { $out += "(none or not readable: $($_.Exception.Message))" }
    $out | Set-Content -Path $f -Encoding UTF8
    Write-AmLog INFO "Restore point diagnostic written to $f"
}

function Test-AmShadowStorage { ((& vssadmin.exe list shadowstorage /for=$env:SystemDrive 2>&1) -join ' ') -match 'Maximum Shadow Copy Storage space' }

try {
    # -- 1. Pre-checks ---------------------------------------------------------------------------
    $os = Get-CimInstance Win32_OperatingSystem
    Write-AmLog INFO ("OS: {0} build {1}, ProductType={2}, 64-bit process={3}" -f $os.Caption, $os.BuildNumber, $os.ProductType, [Environment]::Is64BitProcess)
    if ($os.ProductType -ne 1) { throw 'System Restore only exists on client editions of Windows (this is a Server edition).' }

    $pol = Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore' -ErrorAction SilentlyContinue
    if ($pol.DisableSR -eq 1 -or $pol.DisableConfig -eq 1) {
        throw ("System Restore is turned off by policy (HKLM\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore: DisableSR={0}, DisableConfig={1}). " +
               "Common in pre-debloated ISOs / VM images. Delete those values (or gpedit: Computer Configuration > Administrative Templates > System > System Restore) and re-run.") -f $pol.DisableSR, $pol.DisableConfig
    }

    $free = (Get-Volume -DriveLetter $env:SystemDrive.TrimEnd(':') -ErrorAction SilentlyContinue).SizeRemaining
    if ($free -and $free -lt 1GB) { Write-AmLog WARN ('Only {0:N2} GB free on {1}: VSS needs free space for the restore point; it may fail.' -f ($free/1GB), $env:SystemDrive) }

    # Volume Shadow Copy + Microsoft Software Shadow Copy Provider are required. Their default
    # start type is Manual (3); some tweakers disable them, which breaks restore points.
    foreach ($svc in 'VSS','swprv') {
        $k = "HKLM:\SYSTEM\CurrentControlSet\Services\$svc"
        $st = (Get-ItemProperty $k -Name Start -ErrorAction SilentlyContinue).Start
        if ($st -eq 4) {
            Set-ItemProperty $k -Name Start -Value 3 -Type DWord
            Write-AmLog APPLIED "$svc was DISABLED - set back to Manual (Windows default), needed for restore points"
        }
    }
    try { Start-Service VSS -ErrorAction Stop } catch { throw "Volume Shadow Copy (VSS) service cannot start: $(Format-AmError $_)" }

    # Windows silently skips a restore point if one was made in the last 24h; lift that for this run
    Set-ItemProperty -Path $srKey -Name SystemRestorePointCreationFrequency -Value 0 -Type DWord -ErrorAction Stop

    # -- 2. Turn on System Protection for the system drive --------------------------------------
    # A volume with no shadow storage association makes Enable-ComputerRestore / SR fail with
    # "The parameter is incorrect" on some VM disks: make sure one exists first (5% of the disk).
    if (-not (Test-AmShadowStorage)) {
        $out = & vssadmin.exe resize shadowstorage /for=$env:SystemDrive /on=$env:SystemDrive /maxsize=5% 2>&1
        if ($LASTEXITCODE -eq 0) { Write-AmLog INFO "Shadow storage for $env:SystemDrive set to 5%" }
        else { Write-AmLog INFO "No shadow storage yet for $env:SystemDrive (vssadmin: $(($out -join ' ').Trim())). Enabling System Protection creates it." }
    }
    $rpi = (Get-ItemProperty -Path $srKey -Name RPSessionInterval -ErrorAction SilentlyContinue).RPSessionInterval
    Write-AmLog INFO "System Protection state before: RPSessionInterval=$rpi (0 = off)"
    try {
        Enable-ComputerRestore -Drive $drive -ErrorAction Stop
        Write-AmLog INFO "System Protection enabled on $drive (Enable-ComputerRestore)"
    } catch {
        Write-AmLog WARN "Enable-ComputerRestore failed: $(Format-AmError $_). Trying WMI SystemRestore.Enable."
        try {
            $r = Invoke-CimMethod -Namespace root/default -ClassName SystemRestore -MethodName Enable -Arguments @{ Drive = $drive } -ErrorAction Stop
            if ($r.ReturnValue -ne 0) { throw ("WMI Enable returned {0} (0x{0:X8})" -f [uint32]$r.ReturnValue) }
            Write-AmLog INFO "System Protection enabled on $drive (WMI)"
        } catch {
            # Not fatal yet: protection may already be on (Enable fails on some builds when it is).
            Write-AmLog WARN "WMI SystemRestore.Enable failed: $(Format-AmError $_). Trying to create the restore point anyway."
        }
    }
    if (-not (Test-AmShadowStorage)) {
        $out = & vssadmin.exe resize shadowstorage /for=$env:SystemDrive /on=$env:SystemDrive /maxsize=5% 2>&1
        if ($LASTEXITCODE -ne 0) { Write-AmLog WARN "Still no shadow storage for ${env:SystemDrive}: $(($out -join ' ').Trim())" }
    }

    # -- 3. Create the restore point ------------------------------------------------------------
    try {
        Checkpoint-Computer -Description $label -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
    } catch {
        Write-AmLog WARN "Checkpoint-Computer failed: $(Format-AmError $_). Trying WMI SystemRestore.CreateRestorePoint."
        # EventType 100 = BEGIN_SYSTEM_CHANGE, RestorePointType 12 = MODIFY_SETTINGS
        $r = Invoke-CimMethod -Namespace root/default -ClassName SystemRestore -MethodName CreateRestorePoint `
                -Arguments @{ Description = $label; RestorePointType = [uint32]12; EventType = [uint32]100 } -ErrorAction Stop
        if ($r.ReturnValue -ne 0) {
            throw ("WMI CreateRestorePoint returned {0} (0x{0:X8})." -f [uint32]$r.ReturnValue)
        }
    }

    # -- 4. Verify ------------------------------------------------------------------------------------
    if (Get-ComputerRestorePoint -ErrorAction SilentlyContinue | Where-Object { $_.Description -eq $label }) {
        Write-AmLog APPLIED "System Restore point created: '$label'"; $rpOk = $true
    } else {
        $rpReason = 'Windows reported success, but the restore point is not listed by Get-ComputerRestorePoint.'
        Write-AmLog WARN $rpReason
    }
} catch {
    $rpReason = Format-AmError $_
    Write-AmLog WARN "System Restore point could not be created: $rpReason"
    Write-AmLog INFO 'The file backup and the WinRE offline rollback (Restore-Offline.cmd) were still created.'
} finally {
    if ($null -eq $oldFreq) { Remove-ItemProperty -Path $srKey -Name SystemRestorePointCreationFrequency -ErrorAction SilentlyContinue }
    else { Set-ItemProperty -Path $srKey -Name SystemRestorePointCreationFrequency -Value $oldFreq -Type DWord -ErrorAction SilentlyContinue }
}
if (-not $rpOk) { try { Write-AmRestoreDiag } catch { Write-AmLog WARN "Diagnostic failed: $($_.Exception.Message)" } }

[void](Complete-AmRun)

# No restore point: ASK the user (owner's decision 2026-12-05). AME has no prompt action and runs
# this with -NonInteractive (no console prompts), so a Windows message box is used.
#   Yes      -> continue without a restore point (exit 0; WARN lines in the log)
#   No       -> exit 1 -> PIS.yml halts the playbook. Nothing has been changed yet at this point.
#   No reply -> after 10 minutes, or when no desktop is available, the playbook continues
#               (it must never hang invisibly).
if (-not $rpOk) {
    $script:AmComponent = 'RestorePoint'
    $answer = -1
    if ([Environment]::UserInteractive) {
        $why = if ($rpReason) { $rpReason } else { 'unknown (see the log)' }
        if ($why.Length -gt 400) { $why = $why.Substring(0, 400) + '...' }
        $msg = "Windows could not create a System Restore point.`n`nReason: $why`n`n" +
               "A file backup of the original settings and the offline rollback (Restore-Offline.cmd) WERE created in $script:AmBackupRoot. " +
               "Details: Amethyst-Apply.log and RestorePoint-Diag.txt in that folder.`n`n" +
               "Continue applying Amethyst WITHOUT a restore point?`n`n" +
               "Yes = continue.   No = stop now (nothing has been changed yet).`n" +
               "(No answer within 10 minutes = continue.)"
        try {
            # 4 = Yes/No, 48 = warning icon, 0x40000 = topmost (stays above the AME Wizard window)
            $answer = (New-Object -ComObject WScript.Shell).Popup($msg, 600, 'Amethyst - no restore point', 4 + 48 + 0x40000)
        } catch { Write-AmLog WARN "Could not show the restore point question: $($_.Exception.Message)" }
    }
    if ($answer -eq 7) {
        Write-AmLog FAILED 'No System Restore point, and the user chose to STOP. The playbook is halted; nothing was changed.'
        exit 1
    }
    $how = switch ($answer) { 6 { 'the user chose to continue' } -1 { 'no answer / no desktop - continuing' } default { "dialog result $answer - continuing" } }
    Write-AmLog WARN "No System Restore point was created; $how. The file backup and the offline rollback exist."
}
exit 0
