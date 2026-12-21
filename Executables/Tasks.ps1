# Disables Windows scheduled tasks with per-task reporting.
# Tasks are DISABLED, never deleted, so Restore.ps1 can re-enable them.
# Tasks missing on the current build are reported as SKIPPED.
#
# Deliberately NOT disabled (removed from the original list):
#   \Microsoft\Windows\RecoveryEnvironment\VerifyWinRE  - keeps WinRE health-checked (boot recovery)
#   \Microsoft\Windows\Registry\RegIdleBackup           - registry backup used for recovery
#   \Microsoft\Windows\Defrag\ScheduledDefrag           - performs SSD re-TRIM / HDD optimisation
#   \Microsoft\Windows\Chkdsk\ProactiveScan             - online NTFS corruption detection
#   \Microsoft\Windows\Clip\License Validation          - Store app licensing (was deleted -> Store apps break)
#   \MicrosoftEdgeUpdateTaskMachine*                    - kept: they keep the WebView2 runtime updated
#   \Microsoft\Windows\Shell\sSyncedImageDownload       - typo, task does not exist
#
# Removed in the 2026-12-05 audit and RE-ENABLED if an earlier Amethyst build disabled them
# (list $reEnable below). Disabling them saved nothing measurable and broke servicing:
#   InstallService\ScanForUpdates, ScanForUpdatesAsUser, SmartRetry - Microsoft Store app updates
#                                    (inbox apps stopped receiving security fixes)
#   WindowsUpdate\Scheduled Start, Refresh Group Policy Cache   - Windows Update scheduled scans
#   StateRepository\MaintenanceTasks, BrokerInfrastructure\BgTaskRegistrationMaintenanceTask,
#   ApplicationData\CleanupTemporaryState, Setup\SetupCleanupTask - housekeeping (state grows)
#   Printing\PrintJobCleanupTask, PrinterCleanupTask          - conflicted with keeping printing on

param([switch]$DryRun)  # -DryRun: report what would change, write nothing
. "$PSScriptRoot\Common.ps1"
$script:AmComponent = 'ScheduledTasks'
$ErrorActionPreference = 'Continue'

$tasks = @(
    '\Microsoft\Windows\Application Experience\MareBackup'
    '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser'
    '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser Exp'
    '\Microsoft\Windows\Application Experience\ProgramDataUpdater'
    '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator'
    '\Microsoft\Windows\Customer Experience Improvement Program\KernelCeipTask'
    '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip'
    '\Microsoft\Windows\Autochk\Proxy'
    '\Microsoft\Windows\Flighting\FeatureConfig\UsageDataReceiver'
    '\Microsoft\Windows\Flighting\FeatureConfig\UsageDataReporting'
    '\Microsoft\Windows\Flighting\FeatureConfig\UsageDataFlushing'
    '\Microsoft\Windows\Flighting\FeatureConfig\BootstrapUsageDataReporting'
    '\Microsoft\Windows\Feedback\Siuf\DmClient'
    '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload'
    '\Microsoft\Windows\Sustainability\SustainabilityTelemetry'
    '\Microsoft\Windows\Sustainability\PowerGridForecastTask'
    '\Microsoft\Windows\Speech\SpeechModelDownloadTask'
    '\Microsoft\Windows\Maps\MapsToastTask'
    '\Microsoft\Windows\Maps\MapsUpdateTask'
    '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector'
    '\Microsoft\Windows\Maintenance\WinSAT'
    '\Microsoft\Windows\PI\Sqm-Tasks'
    '\Microsoft\Windows\Windows Error Reporting\QueueReporting'
    '\Microsoft\Windows\Application Experience\PcaWallpaperAppDetect'
    '\Microsoft\Windows\Device Information\Device'
    '\Microsoft\Windows\Device Information\Device User'
    '\Microsoft\Windows\Power Efficiency Diagnostics\AnalyzeSystem'
)
# Also kept enabled on purpose: \Microsoft\XblGameSave\XblGameSaveTask (Xbox cloud saves),
# Windows Defender tasks, UpdateOrchestrator / WaaSMedic tasks (Windows Update servicing).

$reEnable = @(
    '\Microsoft\Windows\InstallService\ScanForUpdates'
    '\Microsoft\Windows\InstallService\ScanForUpdatesAsUser'
    '\Microsoft\Windows\InstallService\SmartRetry'
    '\Microsoft\Windows\WindowsUpdate\Scheduled Start'
    '\Microsoft\Windows\WindowsUpdate\Refresh Group Policy Cache'
    '\Microsoft\Windows\StateRepository\MaintenanceTasks'
    '\Microsoft\Windows\BrokerInfrastructure\BgTaskRegistrationMaintenanceTask'
    '\Microsoft\Windows\ApplicationData\CleanupTemporaryState'
    '\Microsoft\Windows\Setup\SetupCleanupTask'
    '\Microsoft\Windows\Printing\PrintJobCleanupTask'
    '\Microsoft\Windows\Printing\PrinterCleanupTask'
    # v1.1.0: disk and memory health checks, storage pools, backup, cache clean-up, app-compatibility
    # fixes and device setup. They run rarely or only on an event, so disabling them saved nothing.
    '\Microsoft\Windows\Sysmain\ResPriStaticDbSync'
    '\Microsoft\Windows\Sysmain\WsSwapAssessmentTask'
    '\Microsoft\Windows\Application Experience\SdbinstMergeDbTask'
    '\Microsoft\Windows\Application Experience\PcaPatchDbTask'
    '\Microsoft\Windows\Application Experience\StartupAppTask'
    '\Microsoft\Windows\NetTrace\GatherNetworkInfo'
    '\Microsoft\Windows\Storage Tiers Management\Storage Tiers Management Initialization'
    '\Microsoft\Windows\SpacePort\SpaceAgentTask'
    '\Microsoft\Windows\SpacePort\SpaceManagerTask'
    '\Microsoft\Windows\Kernel\La57Cleanup'
    '\Microsoft\Windows\Task Manager\Interactive'
    '\Microsoft\Windows\ReFsDedupSvc\Initialization'
    '\Microsoft\Windows\DUSM\dusmtask'
    '\Microsoft\Windows\Printing\EduPrintProv'
    '\Microsoft\Windows\USB\Usb-Notifications'
    '\Microsoft\Windows\Flighting\FeatureConfig\ReconcileFeatures'
    '\Microsoft\Windows\Flighting\OneSettings\RefreshCache'
    '\Microsoft\Windows\Containers\CmCleanup'
    '\Microsoft\Windows\ApplicationData\appuriverifierdaily'
    '\Microsoft\Windows\ApplicationData\appuriverifierinstall'
    '\Microsoft\Windows\ApplicationData\DsSvcCleanup'
    '\Microsoft\Windows\Security\Pwdless\IntelligentPwdlessTask'
    '\Microsoft\Windows\PerformanceTrace\RequestTrace'
    '\Microsoft\Windows\UPnP\UPnPHostConfig'
    '\Microsoft\Windows\Active Directory Rights Management Services Client\AD RMS Rights Policy Template Management (Manual)'
    '\Microsoft\Windows\ExploitGuard\ExploitGuard MDM policy Refresh'
    '\Microsoft\Windows\BitLocker\BitLocker MDM policy Refresh'
    '\Microsoft\Windows\BitLocker\BitLocker Encrypt All Drives'
    '\Microsoft\Windows\CloudRestore\Restore'
    '\Microsoft\Windows\CloudRestore\Backup'
    '\Microsoft\Windows\Input\TouchPadSyncDataAvailable'
    '\Microsoft\Windows\Input\InputSettingsRestoreDataAvailable'
    '\Microsoft\Windows\Input\LocalUserSyncDataAvailable'
    '\Microsoft\Windows\Input\MouseSyncDataAvailable'
    '\Microsoft\Windows\Input\PenSyncDataAvailable'
    '\Microsoft\Windows\EDP\StorageCardEncryption Task'
    '\Microsoft\Windows\DiskFootprint\StorageSense'
    '\Microsoft\Windows\DiskFootprint\Diagnostics'
    '\Microsoft\Windows\Shell\ThemesSyncedImageDownload'
    '\Microsoft\Windows\Shell\FamilySafetyMonitor'
    '\Microsoft\Windows\Shell\FamilySafetyRefreshTask'
    '\Microsoft\Windows\Location\Notifications'
    '\Microsoft\Windows\Location\WindowsActionDialog'
    '\Microsoft\Windows\FileHistory\File History (maintenance mode)'
    '\Microsoft\Windows\Data Integrity Scan\Data Integrity Scan for Crash Recovery'
    '\Microsoft\Windows\Data Integrity Scan\Data Integrity Scan'
    '\Microsoft\Windows\Data Integrity Scan\Data Integrity Check And Scan'
    '\Microsoft\Windows\AppListBackup\Backup'
    '\Microsoft\Windows\AppListBackup\BackupNonMaintenance'
    '\Microsoft\Windows\Diagnosis\Scheduled'
    '\Microsoft\Windows\Diagnosis\RecommendedTroubleshootingScanner'
    '\Microsoft\Windows\AppxDeploymentClient\UCPD velocity'
    '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticResolver'
    '\Microsoft\Windows\MemoryDiagnostic\RunFullMemoryDiagnostic'
    '\Microsoft\Windows\MemoryDiagnostic\ProcessMemoryDiagnosticEvents'
    '\Microsoft\Windows\Device Setup\Metadata Refresh'
    '\Microsoft\Windows\Management\Provisioning\Cellular'
    '\Microsoft\Windows\Ras\MobilityManager'
    '\Microsoft\Windows\WDI\ResolutionHost'
    '\Microsoft\Windows\SettingSync\BackgroundUploadTask'
    '\Microsoft\Windows\SettingSync\NetworkStateChangeTask'
    '\Microsoft\Windows\RemoteAssistance\RemoteAssistanceTask'
    '\Microsoft\Windows\Wininet\CacheTask'
    '\Microsoft\Windows\WlanSvc\CDSSync'
    '\Microsoft\Windows\HelloFace\FODCleanupTask'
    '\Microsoft\Windows\RetailDemo\CleanupOfflineContent'
    '\Microsoft\Windows\Work Folders\Work Folders Logon Synchronization'
    '\Microsoft\Windows\Work Folders\Work Folders Maintenance Work'
    '\Microsoft\Windows\Windows Media Sharing\UpdateLibrary'
)

# Tasks that were already disabled before Amethyst (Windows ships some that way) stay disabled.
$origDisabled = @{}
$taskCsv = Join-Path $script:AmOriginalDir 'tasks.csv'
if (Test-Path $taskCsv) { Import-Csv $taskCsv | Where-Object State -eq 'Disabled' | ForEach-Object { $origDisabled["$($_.TaskPath)$($_.TaskName)"] = $true } }

foreach ($full in $reEnable) {
    if ($origDisabled.ContainsKey($full)) { continue }
    $idx = $full.LastIndexOf('\'); $path = $full.Substring(0, $idx + 1); $name = $full.Substring($idx + 1)
    $task = Get-ScheduledTask -TaskPath $path -TaskName $name -ErrorAction SilentlyContinue
    if (-not $task -or $task.State -ne 'Disabled') { continue }
    if ($DryRun) { Write-AmLog APPLIED "$full - [dry run] would re-enable (disabled by an earlier build)"; continue }
    try { Enable-ScheduledTask -TaskPath $path -TaskName $name -ErrorAction Stop | Out-Null; Write-AmLog APPLIED "$full - re-enabled (disabled by an earlier Amethyst build)" }
    catch { Write-AmLog WARN "$full - could not re-enable: $($_.Exception.Message)" }
}

foreach ($full in $tasks) {
    $idx  = $full.LastIndexOf('\')
    $path = $full.Substring(0, $idx + 1)
    $name = $full.Substring($idx + 1)

    $task = Get-ScheduledTask -TaskPath $path -TaskName $name -ErrorAction SilentlyContinue
    if (-not $task) { Write-AmLog SKIPPED "$full - not present on this build"; continue }
    if ($task.State -eq 'Disabled') { Write-AmLog ALREADY "$full - already disabled"; continue }

    if ($DryRun) { Write-AmLog APPLIED "$full - [dry run] would disable (state $($task.State))"; continue }
    try {
        Disable-ScheduledTask -TaskPath $path -TaskName $name -ErrorAction Stop | Out-Null
    } catch {
        $out = & schtasks.exe /Change /TN "$full" /Disable 2>&1
        if ($LASTEXITCODE -ne 0) { Write-AmLog FAILED "$full - $($_.Exception.Message) / schtasks: $out"; continue }
    }
    $state = (Get-ScheduledTask -TaskPath $path -TaskName $name -ErrorAction SilentlyContinue).State
    if ($state -eq 'Disabled') { Write-AmLog APPLIED "$full - disabled" }
    else { Write-AmLog FAILED "$full - still in state '$state' after disable" }
}

exit (Complete-AmRun)
