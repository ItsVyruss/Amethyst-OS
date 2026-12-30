# Amethyst: switches the Windows search window (SearchHost) and a few unneeded services off, and on again.
#
#   Background.cmd                          menu (double-click)
#   .\Background.ps1 -Do SearchOff          Windows policy "Fully disable Search UI"
#   .\Background.ps1 -Do SearchOn           back to how it was
#   .\Background.ps1 -Do ServicesOff        unneeded services off or only on demand
#   .\Background.ps1 -Do ServicesOn         back to how they were
#   .\Background.ps1 -Do Status             changes nothing
#
# No file of Windows is changed or deleted. The values from before are kept in HKLM\SOFTWARE\Amethyst\Background.
param([ValidateSet('Menu', 'SearchOff', 'SearchOn', 'ServicesOff', 'ServicesOn', 'Status')][string]$Do = 'Menu')
$store = 'SOFTWARE\Amethyst\Background'; $policy = 'SOFTWARE\Policies\Microsoft\Windows\Windows Search'
# Services that nothing on this PC waits for, and their new start type: 3 = only on demand, 4 = disabled.
$helpers = [ordered]@{ 'Autodesk CER Service' = 'sends crash reports to Autodesk'; 'SQLWriter' = 'backups of a full SQL Server'; 'DusmSvc' = 'counts data for the Data usage page and data limits'; 'RmSvc' = 'airplane mode' }
$target = @{ 'Autodesk CER Service' = 3; 'SQLWriter' = 3; 'DusmSvc' = 4; 'RmSvc' = 4 }
# Any Wi-Fi or Bluetooth adapter counts, also one that is switched off or has a problem right now.
function Test-Radio { [bool](@(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.NdisPhysicalMedium -in 1, 8, 9, 10 }).Count + @(Get-PnpDevice -Class Bluetooth -PresentOnly -ErrorAction SilentlyContinue).Count) }

function Get-Root { [Microsoft.Win32.Registry]::LocalMachine }
function Read-Value([string]$Key, [string]$Name) { $k = (Get-Root).OpenSubKey($Key, $false); if ($k) { try { $k.GetValue($Name, $null, 'DoNotExpandEnvironmentNames') } finally { $k.Close() } } }
function Write-Value([string]$Key, [string]$Name, $Value) { $k = (Get-Root).CreateSubKey($Key); try { $k.SetValue($Name, $Value, 'DWord') } finally { $k.Close() } }
function Remove-Value([string]$Key, [string]$Name) { $k = (Get-Root).OpenSubKey($Key, $true); if ($k) { try { $k.DeleteValue($Name, $false) } finally { $k.Close() } } }
function Set-StartType([string]$Name, [int]$Start) { $o = & sc.exe config $Name start= $(switch ($Start) { 2 { 'auto' } 3 { 'demand' } 4 { 'disabled' } default { throw "$Name has an unknown start type" } }); if ($LASTEXITCODE -ne 0) { throw "$Name could not be changed: $o" } }

# 99 = the value did not exist before.
function Set-SearchOff {
    if ($null -eq (Read-Value $store 'DisableSearch')) { $v = Read-Value $policy 'DisableSearch'; Write-Value $store 'DisableSearch' $(if ($null -eq $v) { 99 } else { $v }) }
    Write-Value $policy 'DisableSearch' 1
    if ((Read-Value $policy 'DisableSearch') -ne 1) { throw 'Windows did not keep the setting' }
    Get-Process -Name SearchHost -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    'The Windows search window is off. Sign out and in again to finish, then look at the status.'
}
function Set-SearchOn {
    $old = Read-Value $store 'DisableSearch'
    if ($null -ne $old -and $old -ne 99) { Write-Value $policy 'DisableSearch' $old } else { Remove-Value $policy 'DisableSearch' }
    Remove-Value $store 'DisableSearch'
    'The Windows search window is as before. Sign out and in again to finish.'
}
function Set-ServicesOff {
    foreach ($n in $helpers.Keys) {
        $s = Read-Value "SYSTEM\CurrentControlSet\Services\$n" 'Start'
        if ($null -eq $s) { "$n - not on this PC"; continue }
        if ($n -eq 'SQLWriter' -and (Get-Service -Name 'MSSQL*' -ErrorAction SilentlyContinue)) { "$n - kept, a SQL Server is installed"; continue }
        if ($n -eq 'RmSvc' -and (Test-Radio)) { "$n - kept, this PC has Wi-Fi or Bluetooth"; continue }
        if ($s -ge $target[$n]) { "$n - already off or on demand, nothing to do"; continue }
        Write-Value $store "Service $n" $s; Set-StartType $n $target[$n]; $w = if ($target[$n] -eq 4) { 'disabled' } else { 'only on demand' }
        try { Stop-Service -Name $n -ErrorAction Stop; "$n - stopped, now $w" } catch { "$n - $w after the next restart" }
    }
}
function Set-ServicesOn {
    foreach ($n in $helpers.Keys) {
        $old = Read-Value $store "Service $n"; if ($null -eq $old) { "$n - was not changed"; continue }
        if ($null -ne (Read-Value "SYSTEM\CurrentControlSet\Services\$n" 'Start')) { Set-StartType $n $old; if ($old -eq 2) { try { Start-Service -Name $n -ErrorAction Stop } catch { } } }
        Remove-Value $store "Service $n"; "$n - as before"
    }
}
function Get-Status {
    $p = @(Get-Process -Name SearchHost -ErrorAction SilentlyContinue)
    "Search window: $(if ((Read-Value $policy 'DisableSearch') -eq 1) { 'switched off' } else { 'on' }); SearchHost.exe is $(if ($p.Count) { "running ($([math]::Round(($p | Measure-Object PrivateMemorySize64 -Sum).Sum / 1MB)) MB)" } else { 'not running' })"
    foreach ($n in $helpers.Keys) { $s = Read-Value "SYSTEM\CurrentControlSet\Services\$n" 'Start'; "$n ($($helpers[$n])): $(switch ($s) { 2 { 'starts with Windows' } 3 { 'only on demand' } 4 { 'disabled' } default { 'not on this PC' } })" }
}
if ($MyInvocation.InvocationName -eq '.') { return }

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin -and $Do -ne 'Status') { Write-Host 'Start Background.cmd, or run this as administrator.'; exit 1 }
$run = { param($What) try { switch ($What) { 'SearchOff' { Set-SearchOff } 'SearchOn' { Set-SearchOn } 'ServicesOff' { Set-ServicesOff } 'ServicesOn' { Set-ServicesOn } 'Status' { Get-Status } } } catch { "FAILED: $($_.Exception.Message)"; $script:Bad = 1 } }
$script:Bad = 0
if ($Do -ne 'Menu') { & $run $Do; exit $script:Bad }
while ($true) {
    Write-Host "`n  Amethyst background switch`n"; & $run 'Status' | ForEach-Object { Write-Host "  $_" }
    Write-Host "`n  1  Search window OFF   (no search in Start or with Win+S)`n  2  Search window ON`n  3  Unneeded services OFF`n  4  Unneeded services ON`n"
    $a = Read-Host '  Number, or Enter to close'
    $w = @{ '1' = 'SearchOff'; '2' = 'SearchOn'; '3' = 'ServicesOff'; '4' = 'ServicesOn' }[$a]; if (-not $w) { exit 0 }
    Write-Host ''; & $run $w | ForEach-Object { Write-Host "  $_" }
}
