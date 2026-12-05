@echo off
setlocal EnableExtensions
rem ===========================================================================================
rem  Amethyst network tuning for the active physical Intel / Realtek NIC.
rem  Changes vs. the original script:
rem   - *SpeedDuplex is NO LONGER forced to 1 Gbps full duplex. Forcing a fixed speed while the
rem     switch/router auto-negotiates drops the link or caps 2.5/5/10 GbE adapters.
rem   - Receive/transmit buffers are NO LONGER lowered to 256 (below the default of most modern
rem     Intel/Realtek drivers -> packet drops under load).
rem   - IPv6 (ms_tcpip6) is no longer unbound (Microsoft does not support that; registry.yml now
rem     sets "prefer IPv4 over IPv6" instead), so IPv6 checksum offload is enabled like IPv4.
rem   - Hyper-V / VMware bridge protocols stay bound (unbinding breaks bridged VMs on the host).
rem   - "Client for Microsoft Networks" (ms_msclient) stays bound: unbinding it breaks access to
rem     every SMB share / NAS / mapped drive. File and printer *sharing* (ms_server) is still unbound.
rem   - The adapter key is exported to %SystemDrive%\AmethystBackup before it is changed.
rem   - Exit code 0 = applied or skipped (unsupported NIC), 1 = failure.
rem  New advanced properties take effect after the reboot at the end of the playbook.
rem ===========================================================================================

set "BK=%SystemDrive%\AmethystBackup"
if not exist "%BK%" mkdir "%BK%"

powershell -NoProfile -ExecutionPolicy Bypass -Command "$nic = Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object Status -eq 'Up' | Select-Object -First 1; if ($null -eq $nic) { Write-Host '[SKIPPED] No active physical NIC found.'; exit 0 }; Write-Host ('Using NIC: ' + $nic.Name); foreach ($id in 'ms_lldp','ms_rspndr','ms_lltdio','ms_server','ms_implat') { $b = Get-NetAdapterBinding -Name $nic.Name -ComponentID $id -ErrorAction SilentlyContinue; if ($null -eq $b) { Write-Host ('[SKIPPED] ' + $id + ' not present') } elseif (-not $b.Enabled) { Write-Host ('[ALREADY] ' + $id) } else { try { Disable-NetAdapterBinding -Name $nic.Name -ComponentID $id -ErrorAction Stop; Write-Host ('[APPLIED] unbound ' + $id) } catch { Write-Host ('[FAILED] ' + $id + ': ' + $_.Exception.Message) } } }"

powershell -NoProfile -ExecutionPolicy Bypass -Command "try { Set-NetOffloadGlobalSetting -ReceiveSegmentCoalescing Enabled -PacketCoalescingFilter Disabled -ErrorAction Stop; Write-Host '[APPLIED] RSC enabled, packet coalescing filter disabled' } catch { Write-Host ('[SKIPPED] Global offload settings: ' + $_.Exception.Message) }"

rem Advanced properties: active WIRED adapter only (NdisPhysicalMedium 14 = 802.3). Wake-on-LAN, EEE,
rem interrupt moderation etc. are Ethernet properties; Wi-Fi adapters are left alone.
rem The driver key is found by NetCfgInstanceId = the adapter's InterfaceGuid (2026-12-05 audit).
rem Matching DriverDesc against InterfaceDescription failed with two identical NICs (Windows
rem appends " #2" to the description only) or picked the other NIC's key.
set "nicDesc="
set "adapterKey="
for /f "tokens=1* delims=|" %%A in ('powershell -NoProfile -Command "$n = Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.NdisPhysicalMedium -eq 14 } | Select-Object -First 1; if ($n) { $k = Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}' -ErrorAction SilentlyContinue | Where-Object { $_.GetValue('NetCfgInstanceId') -eq $n.InterfaceGuid } | Select-Object -First 1; $kn = if ($k) { $k.Name } else { 'NOTFOUND' }; $kn + '|' + $n.InterfaceDescription }"') do (
    set "adapterKey=%%A"
    set "nicDesc=%%B"
)
if not defined nicDesc (
    echo [SKIPPED] No active wired NIC - advanced properties not changed.
    exit /b 0
)
echo NIC: %nicDesc%
if "%adapterKey%"=="NOTFOUND" (
    echo [FAILED] Could not find the driver registry key for the active wired NIC.
    exit /b 1
)
echo Adapter key: %adapterKey%
reg export "%adapterKey%" "%BK%\nic-adapter-before-amethyst.reg" /y >nul 2>&1
if errorlevel 1 (
    echo [FAILED] Could not back up the adapter key - not changing it.
    exit /b 1
)

echo %nicDesc% | findstr /i "Realtek" >nul && goto :realtek
echo %nicDesc% | findstr /i "Intel" >nul && goto :intel
echo [SKIPPED] Unsupported NIC vendor for advanced tuning: %nicDesc%
exit /b 0

:common
call :set "*RSS" 1
call :set "*NumRssQueues" 2
call :set "*DeviceSleepOnDisconnect" 0
call :set "*FlowControl" 0
call :set "*InterruptModeration" 0
call :set "*IPChecksumOffloadIPv4" 3
call :set "*TCPChecksumOffloadIPv4" 3
call :set "*UDPChecksumOffloadIPv4" 3
call :set "*TCPChecksumOffloadIPv6" 3
call :set "*UDPChecksumOffloadIPv6" 3
call :set "*WakeOnMagicPacket" 0
call :set "*WakeOnPattern" 0
call :set "*EEE" 0
call :set "*JumboPacket" 1514
exit /b 0

:intel
call :common
call :set "SipsEnabled" 0
call :set "WakeOnFastStartup" 0
call :set "SSIdleTimeoutMS" 0
goto :done

:realtek
call :common
call :set "EEEPlus" 0
call :set "EnableGreenEthernet" 0
call :set "GigaLite" 0
call :set "PowerSavingMode" 0
call :set "*SelectiveSuspend" 0
call :set "S5WakeOnLan" 0
call :set "S4WakeOnLan" 0
call :set "WakeOnLinkChg" 0
call :set "AdvancedEEE" 0
call :set "ASPM" 0
call :set "CLKREQ" 0
call :set "EnableAspm" 0
call :set "DynamicLTR" 0
call :set "PowerDownPll" 0
call :set "*IdleRestriction" 0
call :set "*VMQ" 0
goto :done

rem Only writes properties the driver actually exposes (present in the adapter key),
rem so no meaningless values are created.
:set
reg query "%adapterKey%" /v "%~1" >nul 2>&1
if errorlevel 1 (
    echo [SKIPPED] %~1 not supported by this driver
    exit /b 0
)
reg add "%adapterKey%" /v "%~1" /t REG_SZ /d "%~2" /f >nul 2>&1
if errorlevel 1 (echo [FAILED] %~1 = %~2) else (echo [APPLIED] %~1 = %~2)
exit /b 0

:done
echo Network tuning finished (takes effect after restart).
exit /b 0
