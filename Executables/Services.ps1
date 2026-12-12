# Applies one service group from ServiceList.ps1.
# Usage: Services.ps1 -Group <group name from ServiceList.ps1>
# Runs as TrustedInstaller (AME default) so protected service keys can be written.
# -DryRun: report what would change, write nothing.
param([Parameter(Mandatory)][ValidateSet('Default','NoPrinting','NoSearchIndex','AdvancedSysMain','AdvancedCDP','AdvancedDrivers','AdvancedServices','NoLanSharing','NoSensors','LeanContacts','LeanDiagnostics','LeanGameDVR','LeanClipboard','LeanWhesvc','LeanXbox')][string]$Group, [switch]$DryRun)

. "$PSScriptRoot\Common.ps1"
. "$PSScriptRoot\ServiceList.ps1"
$script:AmComponent = "Services:$Group"
$ErrorActionPreference = 'Continue'

if (-not $DryRun -and -not (Test-AmBackupPresent)) {
    Write-AmLog FAILED "No backup found in $script:AmOriginalDir. Refusing to change services without a restorable snapshot (run Backup.ps1 first)."
    exit 1
}

$svcRoot = 'HKLM:\SYSTEM\CurrentControlSet\Services'
$script:AmHasBattery = @(Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue).Count -gt 0

function Set-AmServiceStart([string]$Name, [int]$Start) {
    $key = Join-Path $svcRoot $Name
    if (-not (Test-Path $key)) { Write-AmLog SKIPPED "$Name - not present on this build/hardware"; return }
    if ($AmProtectedServices -contains $Name) { Write-AmLog SKIPPED "$Name - on the protected list, refusing to modify"; return }

    $current = (Get-ItemProperty -Path $key -Name Start -ErrorAction SilentlyContinue).Start
    if ($null -eq $current) { Write-AmLog SKIPPED "$Name - has no Start value (not a real service entry)"; return }
    if ([int]$current -eq 0) { Write-AmLog SKIPPED "$Name - boot-start driver (Start=0), refusing to disable"; return }
    if ([int]$current -eq $Start) { Write-AmLog ALREADY "$Name - Start already $Start"; return }

    # ACPI helper drivers (AdvancedDrivers): on laptops/tablets they carry brightness and OEM
    # hotkeys (WmiAcpi), platform thermal/idle control (acpipagr), power metering (AcpiPmi) and
    # wake timers (acpitime). Never disabled when a battery is present.
    if ($Start -eq 4 -and $Name -in 'WmiAcpi','acpipagr','AcpiPmi','acpitime' -and $script:AmHasBattery) {
        Write-AmLog SKIPPED "$Name - a battery was detected (laptop/tablet); ACPI helper drivers stay enabled"; return
    }
    # Sensor services (NoSensors, option advanced-system = "Desktop system tweaks"): on laptops and
    # tablets they drive auto-rotate, adaptive brightness and lid/hinge posture. The option's other
    # tweaks are DesktopOnly in TweakCatalog.ps1; the services follow the same rule.
    if ($Start -eq 4 -and $Group -eq 'NoSensors' -and $script:AmHasBattery) {
        Write-AmLog SKIPPED "$Name - a battery was detected (laptop/tablet); sensor services stay enabled"; return
    }

    # BitLocker service: never disable it while any volume is encrypted or being encrypted
    # (BitLocker / Device Encryption). It manages auto-unlock, protector changes and suspension
    # for firmware updates. Unknown state (WMI unavailable) is treated as "encrypted".
    if ($Name -eq 'BDESVC' -and $Start -eq 4) {
        try {
            $enc = @(Get-CimInstance -Namespace 'root/cimv2/Security/MicrosoftVolumeEncryption' -ClassName Win32_EncryptableVolume -ErrorAction Stop |
                     Where-Object { $_.ProtectionStatus -ne 0 -or $_.ConversionStatus -ne 0 })
        } catch { $enc = @('unknown') }
        if ($enc.Count) { Write-AmLog SKIPPED "$Name - BitLocker / Device Encryption is in use (or its state could not be read); not disabled"; return }
    }

    # Dependency check: never disable a service that an AUTOMATIC service still depends on, unless
    # that dependent is disabled by the same group.
    if ($Start -eq 4) {
        $groupList = $AmServiceGroups[$Group]
        $blockers = @()
        foreach ($d in @((Get-Service -Name $Name -ErrorAction SilentlyContinue).DependentServices)) {
            if (-not $d) { continue }
            $ds = (Get-ItemProperty -Path (Join-Path $svcRoot $d.Name) -Name Start -ErrorAction SilentlyContinue).Start
            $alsoDisabled = $groupList.Contains($d.Name) -or $groupList.Contains(($d.Name -split '_')[0])
            if ([int]$ds -eq 2 -and -not $alsoDisabled) { $blockers += $d.Name }
        }
        if ($blockers.Count) { Write-AmLog SKIPPED "$Name - required by automatic service(s): $($blockers -join ', ')"; return }
    }

    if ($DryRun) { Write-AmLog APPLIED "$Name - [dry run] would set Start $current -> $Start"; return }
    try {
        Set-ItemProperty -Path $key -Name Start -Value $Start -Type DWord -ErrorAction Stop
        $verify = (Get-ItemProperty -Path $key -Name Start).Start
        if ([int]$verify -eq $Start) { Write-AmLog APPLIED "$Name - Start $current -> $Start" }
        else { Write-AmLog FAILED "$Name - write succeeded but value reads back as $verify" }
    } catch {
        # Fall back to the Service Control Manager (handles some ACL-protected services)
        $mode = @{2='auto';3='demand';4='disabled'}[$Start]
        $out = & sc.exe config "$Name" start= $mode 2>&1
        if ($LASTEXITCODE -eq 0) { Write-AmLog APPLIED "$Name - Start $current -> $Start (via sc.exe)" }
        else { Write-AmLog FAILED "$Name - $($_.Exception.Message) / sc.exe: $out" }
    }
}

foreach ($entry in $AmServiceGroups[$Group].GetEnumerator()) {
    Set-AmServiceStart -Name $entry.Key -Start $entry.Value

    # Per-user service templates (e.g. OneSyncSvc) also have live per-user instances (OneSyncSvc_1a2b3)
    $tmplType = (Get-ItemProperty -Path (Join-Path $svcRoot $entry.Key) -Name Type -ErrorAction SilentlyContinue).Type
    if ($tmplType -and (([int]$tmplType -band 0x40) -ne 0)) {
        Get-ChildItem $svcRoot -ErrorAction SilentlyContinue |
            Where-Object { $_.PSChildName -like "$($entry.Key)_*" } |
            ForEach-Object { Set-AmServiceStart -Name $_.PSChildName -Start $entry.Value }
    }
}

exit (Complete-AmRun)
