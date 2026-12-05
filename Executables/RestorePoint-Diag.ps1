# Amethyst System Restore diagnostic. Run from an elevated Windows PowerShell (64-bit):
#   powershell -ExecutionPolicy Bypass -File C:\AmethystBackup\RestorePoint-Diag.ps1
#   powershell -ExecutionPolicy Bypass -File C:\AmethystBackup\RestorePoint-Diag.ps1 -TryCreate
#
# Default: READ-ONLY. Reports why a restore point can / cannot be created ("The parameter is
# incorrect" / 0x80070057 and similar) into C:\AmethystBackup\RestorePoint-Diag-<time>.txt.
# -TryCreate: also runs each creation step separately (enable protection, Checkpoint-Computer,
# WMI CreateRestorePoint) and records the exact error of each one. This creates a restore point
# and may turn System Protection on for the system drive (the Windows default on most PCs).
param([switch]$TryCreate)

if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
    & "$env:windir\sysnative\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath @PSBoundParameters
    exit $LASTEXITCODE
}
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'Run this from an elevated (Administrator) PowerShell.'; exit 1
}
$ErrorActionPreference = 'Continue'
$root = Join-Path $env:SystemDrive 'AmethystBackup'
New-Item -ItemType Directory -Path $root -Force | Out-Null
$report = Join-Path $root ('RestorePoint-Diag-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.txt')
$lines = New-Object System.Collections.Generic.List[string]
function Add-Line([string]$t) { $lines.Add($t); Write-Host $t }
function Format-Err($e) {
    $parts = @(); $ex = $e.Exception; $d = 0
    while ($ex -and $d -lt 5) { $parts += ('{0}: {1} HRESULT 0x{2:X8}' -f $ex.GetType().Name, ([string]$ex.Message).Trim(), $ex.HResult); $ex = $ex.InnerException; $d++ }
    if ($e.FullyQualifiedErrorId) { $parts += "ErrorId=$($e.FullyQualifiedErrorId)" }
    $parts -join ' | '
}
$srKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'

Add-Line "Amethyst restore point diagnostic - $(Get-Date -Format s)"
$cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$os = Get-CimInstance Win32_OperatingSystem
$cs = Get-CimInstance Win32_ComputerSystem
Add-Line "OS: $($os.Caption) $($cv.DisplayVersion) build $($cv.CurrentBuildNumber).$($cv.UBR) ProductType=$($os.ProductType)"
Add-Line "Machine: $($cs.Manufacturer) $($cs.Model) HypervisorPresent=$($cs.HypervisorPresent) 64-bit process=$([Environment]::Is64BitProcess)"
$vol = Get-Volume -DriveLetter $env:SystemDrive.TrimEnd(':') -ErrorAction SilentlyContinue
if ($vol) { Add-Line ('System volume {0}: {1}, {2:N1} GB free of {3:N1} GB' -f $env:SystemDrive, $vol.FileSystem, ($vol.SizeRemaining/1GB), ($vol.Size/1GB)) }

Add-Line ''; Add-Line '=== Checks'
$problems = 0
function Test-Check([bool]$ok, [string]$what, [string]$fix) {
    if ($ok) { Add-Line "[OK]      $what" } else { Add-Line "[PROBLEM] $what -> $fix"; $script:problems++ }
}
Test-Check ($os.ProductType -eq 1) 'Client edition of Windows' 'System Restore does not exist on Server editions'
$pol = Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore' -ErrorAction SilentlyContinue
Test-Check (-not ($pol.DisableSR -eq 1)) 'Policy DisableSR not set' 'delete DisableSR under HKLM\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore'
Test-Check (-not ($pol.DisableConfig -eq 1)) 'Policy DisableConfig not set' 'delete DisableConfig under HKLM\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore'
$sr = Get-ItemProperty $srKey -ErrorAction SilentlyContinue
Test-Check ($sr.RPSessionInterval -ne 0) "System Protection on (RPSessionInterval=$($sr.RPSessionInterval))" 'turn it on: sysdm.cpl > System Protection > Configure > Turn on, or run with -TryCreate'
Test-Check (-not ($sr.DisableSR -eq 1)) "SystemRestore\DisableSR not set ($($sr.DisableSR))" 'System Restore was disabled; Enable-ComputerRestore resets it'
foreach ($s in 'VSS','swprv') {
    $st = (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\$s" -ErrorAction SilentlyContinue).Start
    Test-Check ($null -ne $st -and $st -ne 4) "Service $s present and not disabled (Start=$st)" "Set-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Services\$s Start 3"
}
$ss = (& vssadmin.exe list shadowstorage /for=$env:SystemDrive 2>&1) -join ' '
Test-Check ($ss -match 'Maximum Shadow Copy Storage space') "Shadow storage configured for $env:SystemDrive" "vssadmin resize shadowstorage /for=$env:SystemDrive /on=$env:SystemDrive /maxsize=5% (after turning protection on)"
if ($vol) { Test-Check ($vol.SizeRemaining -ge 1GB) 'At least 1 GB free on the system drive' 'free disk space (VSS needs room for the snapshot)' }
Test-Check ($vol -and $vol.FileSystem -eq 'NTFS') "System volume is NTFS ($($vol.FileSystem))" 'System Restore needs NTFS'
$freq = $sr.SystemRestorePointCreationFrequency
Add-Line "[INFO]    SystemRestorePointCreationFrequency=$freq (unset = 1440 min: a 2nd point within 24 h is silently skipped)"

Add-Line ''; Add-Line '=== VSS writers with errors'
$w = & vssadmin.exe list writers 2>&1
$cur = ''; $bad = 0
foreach ($l in $w) {
    if ($l -match "Writer name:\s*'(.+)'") { $cur = $Matches[1] }
    elseif ($l -match 'Last error:\s*(.+)$' -and $Matches[1].Trim() -ne 'No error') { Add-Line "  $cur : $($Matches[1].Trim())"; $bad++ }
}
if ($bad -eq 0) { Add-Line '  none' }

Add-Line ''; Add-Line '=== Existing restore points'
$rps = Get-ComputerRestorePoint -ErrorAction SilentlyContinue
if ($rps) { foreach ($r in $rps) { Add-Line ("  #{0} {1} {2}" -f $r.SequenceNumber, $r.ConvertToDateTime($r.CreationTime), $r.Description) } } else { Add-Line '  none' }

if ($TryCreate) {
    Add-Line ''; Add-Line '=== Step-by-step creation attempt'
    $label = 'Amethyst diagnostic ' + (Get-Date -Format 'yyyy-MM-dd HHmm')
    try { Start-Service VSS -ErrorAction Stop; Add-Line '[OK]      Start-Service VSS' } catch { Add-Line "[FAILED]  Start-Service VSS: $(Format-Err $_)" }
    try { Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop; Add-Line '[OK]      Enable-ComputerRestore' } catch { Add-Line "[FAILED]  Enable-ComputerRestore: $(Format-Err $_)" }
    try {
        $r = Invoke-CimMethod -Namespace root/default -ClassName SystemRestore -MethodName Enable -Arguments @{ Drive = "$env:SystemDrive\" } -ErrorAction Stop
        Add-Line ("[INFO]    WMI SystemRestore.Enable returned {0} (0x{0:X8})" -f [uint32]$r.ReturnValue)
    } catch { Add-Line "[FAILED]  WMI SystemRestore.Enable: $(Format-Err $_)" }
    $oldFreq = $freq
    Set-ItemProperty $srKey -Name SystemRestorePointCreationFrequency -Value 0 -Type DWord
    try {
        Checkpoint-Computer -Description $label -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
        Add-Line '[OK]      Checkpoint-Computer'
    } catch {
        Add-Line "[FAILED]  Checkpoint-Computer: $(Format-Err $_)"
        try {
            $r = Invoke-CimMethod -Namespace root/default -ClassName SystemRestore -MethodName CreateRestorePoint -Arguments @{ Description = $label; RestorePointType = [uint32]12; EventType = [uint32]100 } -ErrorAction Stop
            Add-Line ("[INFO]    WMI CreateRestorePoint returned {0} (0x{0:X8})" -f [uint32]$r.ReturnValue)
        } catch { Add-Line "[FAILED]  WMI CreateRestorePoint: $(Format-Err $_)" }
    } finally {
        if ($null -eq $oldFreq) { Remove-ItemProperty $srKey -Name SystemRestorePointCreationFrequency -ErrorAction SilentlyContinue }
        else { Set-ItemProperty $srKey -Name SystemRestorePointCreationFrequency -Value $oldFreq -Type DWord }
    }
    $ok = Get-ComputerRestorePoint -ErrorAction SilentlyContinue | Where-Object { $_.Description -eq $label }
    Add-Line $(if ($ok) { "[OK]      Restore point '$label' exists" } else { '[FAILED]  No restore point was created' })
}

Add-Line ''; Add-Line '=== System Restore / VSS events, last 24 h'
try {
    $ev = Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'SRService','VSS','Microsoft-Windows-SystemRestore'; StartTime = (Get-Date).AddDays(-1) } -MaxEvents 30 -ErrorAction Stop
    foreach ($e in $ev) { Add-Line ('  {0} {1} {2} id={3}: {4}' -f $e.TimeCreated, $e.LevelDisplayName, $e.ProviderName, $e.Id, (($e.Message -replace '\s+', ' ').Trim())) }
} catch { Add-Line '  none' }

Add-Line ''; Add-Line "Problems found: $problems"
$lines | Set-Content -Path $report -Encoding UTF8
Write-Host ''; Write-Host "Report saved to $report"
