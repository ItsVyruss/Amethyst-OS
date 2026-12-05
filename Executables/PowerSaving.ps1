# OPT-IN (option "device-powersaving"): disables device-level power saving.
# Replaces powersaving.bat, which:
#   - used "reg query /s /f" (matches key names AND data), so it CREATED new values in
#     unrelated device keys, including storage controller keys;
#   - set DmaRemappingCompatible=0 (affects Kernel DMA Protection / IOMMU driver compatibility),
#     EnumerationRetryCount=0 (USB enumeration retries) and IdleTimeoutInMS=0 (storage idle timer);
#   - kept no record of the original values.
# This version only changes values that ALREADY EXIST on a device, never touches the
# three values above, and records every original value in powersaving-original.csv
# (used by Restore.ps1). Runs as TrustedInstaller (Enum keys are SYSTEM-owned).

. "$PSScriptRoot\Common.ps1"
$script:AmComponent = 'DevicePowerSaving'
$ErrorActionPreference = 'Continue'

$setZero = @('EnhancedPowerManagementEnabled','AllowIdleIrpInD3','DeviceSelectiveSuspended','SelectiveSuspendEnabled',
             'EnableSelectiveSuspend','SelectiveSuspendOn','WaitWakeEnabled','D3ColdSupported',
             'WdfDirectedPowerTransitionEnable','EnableIdlePowerManagement','IdleInWorkingState',
             'EnableHIPM','EnableHDDParking','EnableDIPM')
$setOne  = @('DisableIdlePowerManagement','DisableRuntimePowerManagement')

# Desktops only (as the option text says). On laptops/tablets, turning off device idle states can
# stop Modern Standby from reaching low-power sleep (battery drain, heat in a closed bag).
if (@(Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue).Count -gt 0) {
    Write-AmLog SKIPPED 'Device power saving left unchanged: a battery was detected (laptop/tablet). This option is for desktops only.'
    exit (Complete-AmRun)
}

$csv = Join-Path $script:AmBackupRoot 'powersaving-original.csv'
$recorded = @{}
if (Test-Path $csv) { Import-Csv $csv | ForEach-Object { $recorded["$($_.Key)|$($_.Value)"] = $true } }

$keys = Get-ChildItem -Path 'HKLM:\SYSTEM\CurrentControlSet\Enum' -Recurse -ErrorAction SilentlyContinue
foreach ($k in $keys) {
    $props = $k.Property
    if (-not $props) { continue }
    foreach ($name in $props) {
        $target = if ($setZero -contains $name) { 0 } elseif ($setOne -contains $name) { 1 } else { $null }
        if ($null -eq $target) { continue }
        if ($k.GetValueKind($name) -ne [Microsoft.Win32.RegistryValueKind]::DWord) { Write-AmLog SKIPPED "$($k.Name)\$name - not a DWORD"; continue }
        $old = [int]$k.GetValue($name)
        if ($old -eq $target) { Write-AmLog ALREADY "$($k.Name)\$name = $target"; continue }
        $id = "$($k.Name)|$name"
        if (-not $recorded.ContainsKey($id)) {
            [pscustomobject]@{ Key = $k.Name; Value = $name; Data = $old } | Export-Csv -Path $csv -Append -NoTypeInformation -Encoding UTF8
            $recorded[$id] = $true
        }
        try {
            Set-ItemProperty -Path $k.PSPath -Name $name -Value $target -Type DWord -ErrorAction Stop
            Write-AmLog APPLIED "$($k.Name)\$name $old -> $target"
        } catch { Write-AmLog FAILED "$($k.Name)\$name - $($_.Exception.Message)" }
    }
}

exit (Complete-AmRun)
