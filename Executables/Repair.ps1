# Undoes hardware-level changes of earlier Amethyst builds (v1.0.5 - v1.0.8) that v1.1.0 no longer makes.
# On a PC that never ran an earlier build every step reports SKIPPED / ALREADY and nothing changes.
#
#   1. Device power  - values of the removed option 'device-powersaving' are put back from
#                      powersaving-original.csv (written before each change).
#   2. NIC tuning    - the driver properties network.bat changed are put back from the snapshot made
#                      before Amethyst (Original\nic-class.reg), with their original type. Only those
#                      properties, only on the adapter key that network.bat changed.
#   3. NIC bindings  - protocols that network.bat unbound (file sharing, network discovery, LLDP) are
#                      bound again where Original\netbindings.csv shows them bound.
#   4. IPv6          - Tcpip6 DisabledComponents is deleted when it is exactly 0x20 (Amethyst's value).
#   5. TIFF          - the Windows Photo Viewer TIFF registration that earlier builds deleted.
#
# Steps 1-3 run once (marker files repaired-1.1.0-*.txt in AmethystBackup), so something you change
# yourself later is not overwritten when the playbook runs again.
# Runs as TrustedInstaller: the device Enum keys belong to SYSTEM. -DryRun only reports.
param([switch]$DryRun)
if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
    $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath); if ($DryRun) { $a += '-DryRun' }
    & "$env:windir\sysnative\WindowsPowerShell\v1.0\powershell.exe" @a
    exit $LASTEXITCODE
}
. "$PSScriptRoot\Common.ps1"
$script:AmComponent = 'Repair'
$ErrorActionPreference = 'Continue'

# ---- 1. Device power-saving values (removed option 'device-powersaving') ---------------------------
$psCsv    = Join-Path $script:AmBackupRoot 'powersaving-original.csv'
$psMarker = Join-Path $script:AmBackupRoot 'repaired-1.1.0-devicepower.txt'
if (-not (Test-Path $psCsv)) { Write-AmLog SKIPPED 'Device power saving: the removed option never ran on this PC' }
elseif (Test-Path $psMarker) { Write-AmLog ALREADY 'Device power saving: already restored by an earlier run' }
else {
    $bad = 0
    foreach ($row in Import-Csv $psCsv) {
        if ($DryRun) { Write-AmLog APPLIED "[dry run] would restore $($row.Key)\$($row.Value) = $($row.Data)"; continue }
        if (-not (Test-Path "Registry::$($row.Key)")) { Write-AmLog SKIPPED "$($row.Key) - device no longer present"; continue }
        try { Set-ItemProperty -Path "Registry::$($row.Key)" -Name $row.Value -Value ([int]$row.Data) -Type DWord -ErrorAction Stop; Write-AmLog APPLIED "Device value restored: $($row.Key)\$($row.Value) = $($row.Data)" }
        catch { $bad++; Write-AmLog FAILED "Device value $($row.Key)\$($row.Value): $($_.Exception.Message)" }
    }
    if (-not $DryRun -and $bad -eq 0) { "Restored $(Get-Date -Format s)" | Set-Content $psMarker }
}

# ---- 2. NIC advanced properties (removed option 'network-tweaks') ----------------------------------
# Exactly the property names network.bat could write.
$nicProps = @('*RSS','*NumRssQueues','*DeviceSleepOnDisconnect','*FlowControl','*InterruptModeration',
    '*IPChecksumOffloadIPv4','*TCPChecksumOffloadIPv4','*UDPChecksumOffloadIPv4','*TCPChecksumOffloadIPv6',
    '*UDPChecksumOffloadIPv6','*WakeOnMagicPacket','*WakeOnPattern','*EEE','*JumboPacket','SipsEnabled',
    'WakeOnFastStartup','SSIdleTimeoutMS','EEEPlus','EnableGreenEthernet','GigaLite','PowerSavingMode',
    '*SelectiveSuspend','S5WakeOnLan','S4WakeOnLan','WakeOnLinkChg','AdvancedEEE','ASPM','CLKREQ','EnableAspm',
    'DynamicLTR','PowerDownPll','*IdleRestriction','*VMQ')
# Source of the original values, best first:
#   Original\nic-class.reg  - whole NIC class key, exported ONCE by Backup.ps1 before Amethyst ran.
#   nic-adapter-before-amethyst.reg - network.bat's own export. It was re-written on every run, so
#                             after a second run it holds the tuned values; used only as a fallback.
function Read-AmRegSection([string]$file, [string]$section) {
    $vals = @{}; $in = $false
    foreach ($line in (Get-Content $file)) {
        if ($line -match '^\[(.+)\]$') { if ($in) { break }; $in = (($Matches[1] -replace '\\ControlSet\d{3}\\', '\CurrentControlSet\') -eq ($section -replace '\\ControlSet\d{3}\\', '\CurrentControlSet\')); continue }
        if (-not $in) { continue }
        if ($line -match '^"([^"]+)"="(.*)"$')          { $vals[$Matches[1]] = @{ Kind = 'String'; Data = $Matches[2] } }
        elseif ($line -match '^"([^"]+)"=dword:([0-9a-fA-F]{8})$') { $vals[$Matches[1]] = @{ Kind = 'DWord'; Data = [Convert]::ToInt32($Matches[2], 16) } }
    }
    return $vals
}
$nicReg    = Join-Path $script:AmBackupRoot 'nic-adapter-before-amethyst.reg'
$nicClass  = Join-Path $script:AmOriginalDir 'nic-class.reg'
$nicMarker = Join-Path $script:AmBackupRoot 'repaired-1.1.0-nic.txt'
if (-not (Test-Path $nicReg)) { Write-AmLog SKIPPED 'NIC tuning: network.bat never changed an adapter on this PC' }
elseif (Test-Path $nicMarker) { Write-AmLog ALREADY 'NIC tuning: already restored by an earlier run' }
else {
    $root = (Get-Content $nicReg | Where-Object { $_ -match '^\[(.+)\]$' } | Select-Object -First 1) -replace '^\[|\]$', ''
    $vals = @{}; $src = $null
    if ($root -and (Test-Path $nicClass)) { $vals = Read-AmRegSection $nicClass $root; if ($vals.Count) { $src = 'Original\nic-class.reg' } }
    if (-not $vals.Count -and $root) {
        $vals = Read-AmRegSection $nicReg $root; $src = 'nic-adapter-before-amethyst.reg'
        Write-AmLog WARN 'NIC tuning: no pre-Amethyst snapshot of the adapter; using network.bat''s own export, which may already hold the tuned values'
    }
    $live = if ($root) { 'Registry::' + ($root -replace '\\ControlSet\d{3}\\', '\CurrentControlSet\') } else { $null }
    $bad = 0
    if (-not $live -or -not (Test-Path $live)) { Write-AmLog SKIPPED "NIC tuning: adapter key from the export is gone ($root)" }
    else {
        Write-AmLog INFO "NIC tuning: original values from $src"
        foreach ($name in $nicProps) {
            if (-not $vals.ContainsKey($name)) { continue }            # the driver did not expose it before Amethyst
            $o = $vals[$name]
            $cur = (Get-ItemProperty -Path $live -Name $name -ErrorAction SilentlyContinue).$name
            $curKind = try { (Get-Item $live).GetValueKind($name).ToString() } catch { '' }
            if ([string]$cur -eq [string]$o.Data -and $curKind -eq $o.Kind) { Write-AmLog ALREADY "NIC $name = $cur"; continue }
            if ($DryRun) { Write-AmLog APPLIED "[dry run] NIC $name would be restored '$cur' -> '$($o.Data)' ($($o.Kind))"; continue }
            try { Set-ItemProperty -Path $live -Name $name -Value $o.Data -Type $o.Kind -ErrorAction Stop; Write-AmLog APPLIED "NIC $name restored '$cur' -> '$($o.Data)' (takes effect after restart)" }
            catch { $bad++; Write-AmLog FAILED "NIC $name : $($_.Exception.Message)" }
        }
    }
    if (-not $DryRun -and $bad -eq 0) { "Restored $(Get-Date -Format s) from $src" | Set-Content $nicMarker }
}

# ---- 3. NIC bindings unbound by network.bat ------------------------------------------------------
$bindCsv = Join-Path $script:AmOriginalDir 'netbindings.csv'
$bindMarker = Join-Path $script:AmBackupRoot 'repaired-1.1.0-bindings.txt'
$ids = 'ms_lldp','ms_rspndr','ms_lltdio','ms_server','ms_implat'
if (-not (Test-Path $bindCsv)) { Write-AmLog SKIPPED 'NIC bindings: no original snapshot to compare against' }
elseif (Test-Path $bindMarker) { Write-AmLog ALREADY 'NIC bindings: already checked by an earlier run' }
else {
    $bad = 0
    foreach ($row in (Import-Csv $bindCsv | Where-Object { $ids -contains $_.ComponentID -and $_.Enabled -eq 'True' })) {
        $b = Get-NetAdapterBinding -Name $row.Name -ComponentID $row.ComponentID -ErrorAction SilentlyContinue
        if (-not $b -or $b.Enabled) { continue }
        if ($DryRun) { Write-AmLog APPLIED "[dry run] would re-bind $($row.ComponentID) on $($row.Name)"; continue }
        try { Enable-NetAdapterBinding -Name $row.Name -ComponentID $row.ComponentID -ErrorAction Stop; Write-AmLog APPLIED "Re-bound $($row.ComponentID) on $($row.Name)" }
        catch { $bad++; Write-AmLog FAILED "Binding $($row.Name) / $($row.ComponentID): $($_.Exception.Message)" }
    }
    if (-not $DryRun -and $bad -eq 0) { "Checked $(Get-Date -Format s)" | Set-Content $bindMarker }
}

# ---- 4. "Prefer IPv4" value written by earlier builds ---------------------------------------------
$t6 = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters'
$dc = (Get-ItemProperty -Path $t6 -Name DisabledComponents -ErrorAction SilentlyContinue).DisabledComponents
if ($null -eq $dc) { Write-AmLog ALREADY 'Tcpip6 DisabledComponents not set (Windows default)' }
elseif ([int]$dc -ne 32) { Write-AmLog SKIPPED "Tcpip6 DisabledComponents = $dc was not written by Amethyst; left as is" }
elseif ($DryRun) { Write-AmLog APPLIED '[dry run] would delete Tcpip6 DisabledComponents = 0x20' }
else {
    try { Remove-ItemProperty -Path $t6 -Name DisabledComponents -ErrorAction Stop; Write-AmLog APPLIED 'Tcpip6 DisabledComponents = 0x20 deleted (Windows default address selection; after restart)' }
    catch { Write-AmLog FAILED "Tcpip6 DisabledComponents: $($_.Exception.Message)" }
}

# ---- 5. TIFF registration of Windows Photo Viewer ---------------------------------------------------
$pv  = "$env:ProgramFiles\Windows Photo Viewer\PhotoViewer.dll"
$tif = 'HKLM:\SOFTWARE\Classes\PhotoViewer.FileAssoc.Tiff'
if (Test-Path $tif) { Write-AmLog ALREADY 'Photo Viewer TIFF registration is present' }
elseif (-not (Test-Path $pv)) { Write-AmLog SKIPPED 'Photo Viewer TIFF registration: PhotoViewer.dll is not on this PC' }
elseif ($DryRun) { Write-AmLog APPLIED '[dry run] would recreate the Photo Viewer TIFF registration' }
else {
    try {
        foreach ($k in 'DefaultIcon', 'shell\open\command', 'shell\open\DropTarget') { New-Item -Path "$tif\$k" -Force -ErrorAction Stop | Out-Null }
        $rows = @(
            @($tif, 'EditFlags', 0x00200000, 'DWord'),
            @($tif, 'FriendlyTypeName', '@%ProgramFiles%\Windows Photo Viewer\PhotoViewer.dll,-3058', 'ExpandString'),
            @($tif, 'ImageOptionFlags', 1, 'DWord'),
            @("$tif\DefaultIcon", '(default)', '%SystemRoot%\System32\imageres.dll,-122', 'ExpandString'),
            @("$tif\shell\open", 'MuiVerb', '@%ProgramFiles%\Windows Photo Viewer\photoviewer.dll,-3043', 'ExpandString'),
            @("$tif\shell\open\command", '(default)', '%SystemRoot%\System32\rundll32.exe "%ProgramFiles%\Windows Photo Viewer\PhotoViewer.dll", ImageView_Fullscreen %1', 'ExpandString'),
            @("$tif\shell\open\DropTarget", 'Clsid', '{FFE2A43C-56B9-4bf5-9A79-CC6D4285608A}', 'String')
        )
        foreach ($r in $rows) { New-ItemProperty -Path $r[0] -Name $r[1] -Value $r[2] -PropertyType $r[3] -Force -ErrorAction Stop | Out-Null }
        Write-AmLog APPLIED 'Photo Viewer TIFF registration recreated'
    } catch { Write-AmLog FAILED "Photo Viewer TIFF registration: $($_.Exception.Message)" }
}

exit (Complete-AmRun)
