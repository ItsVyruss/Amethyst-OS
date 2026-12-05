# Amethyst shared helpers. Dot-source this file: . "$PSScriptRoot\Common.ps1"
# Every helper script reports per item as APPLIED / ALREADY / SKIPPED / FAILED, both to
# the console (captured by AME Wizard) and to %SystemDrive%\AmethystBackup\Amethyst-Apply.log.

$ErrorActionPreference = 'Stop'
# AMETHYST_BACKUP_ROOT is only for testing the scripts outside a real playbook run.
$script:AmBackupRoot  = if ($env:AMETHYST_BACKUP_ROOT) { $env:AMETHYST_BACKUP_ROOT } else { Join-Path $env:SystemDrive 'AmethystBackup' }
$script:AmOriginalDir = Join-Path $script:AmBackupRoot 'Original'
$script:AmLogFile     = Join-Path $script:AmBackupRoot 'Amethyst-Apply.log'
$script:AmCounts      = @{ APPLIED = 0; ALREADY = 0; SKIPPED = 0; FAILED = 0 }

if (-not (Test-Path $script:AmBackupRoot)) { New-Item -ItemType Directory -Path $script:AmBackupRoot -Force | Out-Null }

function Write-AmLog {
    param([Parameter(Mandatory)][ValidateSet('APPLIED','ALREADY','SKIPPED','FAILED','INFO','WARN')][string]$Result,
          [Parameter(Mandatory)][string]$Message)
    if ($script:AmCounts.ContainsKey($Result)) { $script:AmCounts[$Result]++ }
    $line = '{0} [{1,-7}] [{2}] {3}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Result, $script:AmComponent, $Message
    Write-Host $line   # Write-Host (not Write-Output) so log lines never leak into function return values
    try { Add-Content -Path $script:AmLogFile -Value $line -Encoding UTF8 } catch { Write-Host "WARN: could not write log file: $_" }
}

# Prints a summary line and returns the process exit code:
#   0 = everything applied, already set, or skipped (not present on this build/hardware)
#   1 = at least one item FAILED (partial application) - AME is told to show an error
function Complete-AmRun {
    $c = $script:AmCounts
    $state = if ($c.FAILED -gt 0) { if ($c.APPLIED + $c.ALREADY -gt 0) { 'PARTIALLY APPLIED' } else { 'FAILED' } } else { 'OK' }
    Write-AmLog -Result INFO -Message ("Summary: {0} - applied={1} already={2} skipped={3} failed={4}" -f $state, $c.APPLIED, $c.ALREADY, $c.SKIPPED, $c.FAILED)
    if ($c.FAILED -gt 0) { return 1 } else { return 0 }
}

function Test-AmBackupPresent {
    return (Test-Path (Join-Path $script:AmOriginalDir 'services.csv'))
}

# Windows build helpers
function Get-AmBuild { [int](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').CurrentBuildNumber }
