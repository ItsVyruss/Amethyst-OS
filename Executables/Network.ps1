# OPT-IN (option 'nic-eee-off'): turns off Energy-Efficient Ethernet / Green Ethernet on wired adapters.
# A known fix for wired connections that drop out or renegotiate with some switches and routers. It does
# not make a stable connection faster.
#
# Replaces network.bat, which also disabled interrupt moderation, flow control, Wake-on-LAN and file
# sharing, and forced RSS queues and offloads. Those changes are undone by Repair.ps1.
#
# Only properties that the driver itself offers are changed, through the documented NetAdapter cmdlets.
# Wi-Fi and virtual adapters are not touched. Originals: Original\nic-class.reg (imported by Restore.ps1).
# The adapter is not restarted (the connection stays up); the change takes effect after the restart.
param([switch]$DryRun)

. "$PSScriptRoot\Common.ps1"
$script:AmComponent = 'Network'
$ErrorActionPreference = 'Continue'

$keywords = '*EEE', 'EEELinkAdvertisement', 'AdvancedEEE', 'EnableGreenEthernet'
# NdisPhysicalMedium 14 = 802.3 (wired Ethernet)
$nics = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.NdisPhysicalMedium -eq 14 })
if (-not $nics.Count) { Write-AmLog SKIPPED 'No wired network adapter found' }
foreach ($nic in $nics) {
    $found = $false
    foreach ($k in $keywords) {
        # Get-NetAdapterAdvancedProperty treats * as a wildcard, so compare the exact keyword afterwards.
        $prop = Get-NetAdapterAdvancedProperty -Name $nic.Name -ErrorAction SilentlyContinue | Where-Object { $_.RegistryKeyword -eq $k } | Select-Object -First 1
        if (-not $prop) { continue }
        $found = $true
        $old = [string](@($prop.RegistryValue)[0])
        if ($old -eq '0') { Write-AmLog ALREADY "$($nic.Name): $($prop.DisplayName) is off"; continue }
        if (@($prop.ValidRegistryValues).Count -and @($prop.ValidRegistryValues) -notcontains '0') { Write-AmLog SKIPPED "$($nic.Name): $($prop.DisplayName) has no 'off' value"; continue }
        if ($DryRun) { Write-AmLog APPLIED "[dry run] $($nic.Name): $($prop.DisplayName) $old -> 0"; continue }
        try {
            $prop | Set-NetAdapterAdvancedProperty -RegistryValue '0' -NoRestart -ErrorAction Stop
            Write-AmLog APPLIED "$($nic.Name): $($prop.DisplayName) $old -> 0 (after restart)"
        } catch { Write-AmLog FAILED "$($nic.Name): $($prop.DisplayName): $($_.Exception.Message)" }
    }
    if (-not $found) { Write-AmLog SKIPPED "$($nic.Name): the driver has no Energy-Efficient Ethernet setting" }
}
exit (Complete-AmRun)
