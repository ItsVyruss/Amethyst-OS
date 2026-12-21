# Disables legacy optional features with existence/build checks.
# DISM returns 3010 ("restart required") on success, and an "unknown feature" error on builds
# where a feature was removed (PowerShell 2.0 is gone from recent 24H2+ builds) - both
# previously surfaced as "feature can't be applied". This script handles both cases.

# If launched as a 32-bit PowerShell on 64-bit Windows, System Restore (WMI) and DISM calls fail
# with misleading errors such as 'invalid parameter'. Re-launch in the 64-bit PowerShell.
if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
    & "$env:windir\sysnative\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath
    exit $LASTEXITCODE
}

. "$PSScriptRoot\Common.ps1"
$script:AmComponent = 'OptionalFeatures'
$ErrorActionPreference = 'Continue'

$features = [ordered]@{
    'SMB1Protocol'                      = 'SMB 1.0 (legacy, insecure)'
    'TelnetClient'                      = 'Telnet client'
    'TFTP'                              = 'TFTP client'
    'MicrosoftWindowsPowerShellV2Root'  = 'PowerShell 2.0 (removed from newer builds)'
    'Recall'                            = 'Recall snapshots (Copilot+ PCs; already blocked by policy)'
}

foreach ($f in $features.GetEnumerator()) {
    $info = $null
    try { $info = Get-WindowsOptionalFeature -Online -FeatureName $f.Key -ErrorAction Stop } catch { $info = $null }
    if (-not $info) { Write-AmLog SKIPPED "$($f.Key) ($($f.Value)) - not present on this build"; continue }

    if ($info.State -in @('Disabled','DisabledWithPayloadRemoved','DisablePending')) {
        Write-AmLog ALREADY "$($f.Key) - state is $($info.State)"; continue
    }
    try {
        $r = Disable-WindowsOptionalFeature -Online -FeatureName $f.Key -NoRestart -ErrorAction Stop
        $after = (Get-WindowsOptionalFeature -Online -FeatureName $f.Key).State
        $note = if ($r.RestartNeeded) { ' (restart required)' } else { '' }
        if ($after -in @('Disabled','DisabledWithPayloadRemoved','DisablePending')) { Write-AmLog APPLIED "$($f.Key) - $($info.State) -> $after$note" }
        else { Write-AmLog FAILED "$($f.Key) - state is still $after" }
    } catch {
        Write-AmLog FAILED "$($f.Key) - $($_.Exception.Message)"
    }
}

# Turned off by earlier builds without a benefit (nothing runs in the background): back on where they were
# on before Amethyst.
$featCsv = Join-Path $script:AmOriginalDir 'features.csv'
if (Test-Path $featCsv) {
    foreach ($row in Import-Csv $featCsv | Where-Object { $_.State -eq 'Enabled' -and $_.FeatureName -in 'WorkFolders-Client', 'Printing-XPSServices-Features' }) {
        $f = Get-WindowsOptionalFeature -Online -FeatureName $row.FeatureName -ErrorAction SilentlyContinue
        if (-not $f -or $f.State -in 'Enabled', 'EnablePending') { continue }
        try { Enable-WindowsOptionalFeature -Online -FeatureName $row.FeatureName -All -NoRestart -ErrorAction Stop | Out-Null; Write-AmLog APPLIED "$($row.FeatureName) - on again (Windows default)" }
        catch { Write-AmLog WARN "$($row.FeatureName) - could not be turned on again: $($_.Exception.Message)" }
    }
}

# ---- Optional capabilities (Features on Demand) ------------------------------------------------
# Removed with Remove-WindowsCapability (supported servicing operation; can be added back with
# Add-WindowsCapability or Settings > System > Optional features - needs Windows Update access).
# The original state is recorded once in capabilities-original.csv and used by Restore.ps1.
$capabilities = [ordered]@{
    'Browser.InternetExplorer~' = 'Internet Explorer mode files (Edge is removed)'
}
$capCsv = Join-Path $script:AmBackupRoot 'capabilities-original.csv'
$allCaps = @()
try { $allCaps = @(Get-WindowsCapability -Online -ErrorAction Stop) } catch { Write-AmLog FAILED "Get-WindowsCapability: $($_.Exception.Message)" }
if ($allCaps.Count -and -not (Test-Path $capCsv)) {
    $allCaps | Where-Object { $n = $_.Name; @($capabilities.Keys | Where-Object { $n.StartsWith($_) }).Count } |
        Select-Object Name, State | Export-Csv -Path $capCsv -NoTypeInformation -Encoding UTF8
}
foreach ($c in $capabilities.GetEnumerator()) {
    if (-not $allCaps.Count) { break }
    $found = @($allCaps | Where-Object { $_.Name.StartsWith($c.Key) })
    if (-not $found.Count) { Write-AmLog SKIPPED "$($c.Key)* ($($c.Value)) - capability not present on this build"; continue }
    foreach ($cap in $found) {
        if ($cap.State -ne 'Installed') { Write-AmLog ALREADY "$($cap.Name) - state is $($cap.State)"; continue }
        try {
            Remove-WindowsCapability -Online -Name $cap.Name -ErrorAction Stop | Out-Null
            Write-AmLog APPLIED "$($cap.Name) - removed ($($c.Value))"
        } catch { Write-AmLog FAILED "$($cap.Name) - $($_.Exception.Message)" }
    }
}

exit (Complete-AmRun)
