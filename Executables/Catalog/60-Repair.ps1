# Amethyst repairs: undo what other "optimizer" tools leave behind. Every entry puts a switch back to the value
# Windows ships with. The value found on the PC is recorded first, so each repair can be undone as well.
# On a PC without such leftovers these report "already applied" and change nothing.

@{ Id = 'fix-boot-timers'; Name = 'Remove timer switches from the boot entry'; Category = 'Repair'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Deletes useplatformclock, useplatformtick, disabledynamictick and tscsyncpolicy from the boot entry (bcdedit).'
   Benefit = 'Windows chooses its fastest clock source again. A forced platform clock makes every time query slower.'; Drawback = 'None.'; Compat = 'All supported builds. BitLocker ignores these switches by default.'
   Default = 'Not present.'; Source = 'https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/bcdedit--set'
   Settings = @( (New-AmSet 'boot' 'useplatformclock' 'absent'), (New-AmSet 'boot' 'useplatformtick' 'absent'), (New-AmSet 'boot' 'disabledynamictick' 'absent'), (New-AmSet 'boot' 'tscsyncpolicy' 'absent') ) }

@{ Id = 'fix-boot-limits'; Name = 'Let Windows use all processors and all memory'; Category = 'Repair'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Deletes numproc, truncatememory and removememory from the boot entry. The "Number of processors" and "Maximum memory" boxes of msconfig write them.'
   Benefit = 'A limit set there takes cores or memory away from Windows. Without the boxes ticked Windows always uses everything.'; Drawback = 'None, unless you limit them on purpose for testing.'; Compat = 'All supported builds.'
   Default = 'Not present.'; Source = 'https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/bcdedit--set'
   Settings = @( (New-AmSet 'boot' 'numproc' 'absent'), (New-AmSet 'boot' 'truncatememory' 'absent'), (New-AmSet 'boot' 'removememory' 'absent') ) }

@{ Id = 'fix-timer-requests'; Name = 'Remove the global timer resolution switch'; Category = 'Repair'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Deletes GlobalTimerResolutionRequests.'
   Benefit = 'Programs that ask for a fast timer no longer speed it up for the whole PC, which costs power. A game that needs it still gets it for itself.'; Drawback = 'None.'; Compat = 'All supported builds.'
   Default = 'Not present.'; Source = 'https://learn.microsoft.com/en-us/windows/win32/api/timeapi/nf-timeapi-timebeginperiod'
   Reg = @( (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel' 'GlobalTimerResolutionRequests' -Delete -Same 0) ) }

@{ Id = 'fix-scheduler'; Name = 'Normal processor scheduling'; Category = 'Repair'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Win32PrioritySeparation = 2.'
   Benefit = 'Windows already gives the program in front longer time slices. Other values only shift time between programs.'; Drawback = 'None.'; Compat = 'All supported builds (desktop editions).'
   Default = '2.'; Source = 'No public documentation of the bit values; the default is what a clean installation contains.'
   Reg = @( (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl' 'Win32PrioritySeparation' 2 -Same 38 -SameMissing) ) }

@{ Id = 'fix-multimedia-scheduler'; Name = 'Normal multimedia scheduler'; Category = 'Repair'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'SystemResponsiveness = 20, NetworkThrottlingIndex = 10, the "Games" task back to its defaults, NoLazyMode and AlwaysOn deleted.'
   Benefit = 'Background work and network drivers get the share of processor time Windows plans for while audio or video plays.'; Drawback = 'None.'; Compat = 'All supported builds.'
   Default = '20 and 10; Games: priority 2, scheduling category Medium.'; Source = 'https://learn.microsoft.com/en-us/windows/win32/procthread/multimedia-class-scheduler-service'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'SystemResponsiveness' 20 -SameMissing)
            (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'NetworkThrottlingIndex' 10 -SameMissing)
            (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'NoLazyMode' -Delete -Same 0)
            (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'AlwaysOn' -Delete -Same 1)
            (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'Priority' 2 -SameMissing)
            (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'GPU Priority' 8 -SameMissing)
            (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'Scheduling Category' 'Medium' 'String' -SameMissing)
            (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'SFIO Priority' 'Normal' 'String' -SameMissing) ) }

@{ Id = 'fix-process-priorities'; Name = 'Remove forced process priorities'; Category = 'Repair'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Deletes CpuPriorityClass and IoPriority below Image File Execution Options where they are raised above normal.'
   Benefit = 'A game forced to high priority can starve audio, input and its own launcher.'; Drawback = 'A priority you set there on purpose is gone until you undo this.'; Compat = 'PCs where a tool added such entries.'
   Default = 'Not present.'; Source = 'https://learn.microsoft.com/en-us/windows/win32/procthread/scheduling-priorities'
   RegFrom = { $b = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
       foreach ($n in Get-AmSubKeyNames $b) { if (@(Get-AmSubKeyNames "$b\$n") -contains 'PerfOptions') { New-AmReg "$b\$n\PerfOptions" 'CpuPriorityClass' -Delete -Same @(1, 2, 5); New-AmReg "$b\$n\PerfOptions" 'IoPriority' -Delete -Same @(0, 1, 2) } } } }

@{ Id = 'fix-tcp-registry'; Name = 'Remove TCP registry "boosters"'; Category = 'Repair'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Deletes values that TCP optimizer packs add to the Tcpip parameters and to every network interface.'
   Benefit = 'Most of these names are not read by Windows 11 at all. The few that are (acknowledgement frequency, window scaling, path MTU) replace automatic behaviour with a fixed guess.'; Drawback = 'None.'; Compat = 'All supported builds.'
   Default = 'Not present.'; Source = 'https://learn.microsoft.com/en-us/windows-server/networking/technologies/network-subsystem/net-sub-performance-tuning-nics'
   Reg = @( (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'DefaultTTL' -Delete)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'Tcp1323Opts' -Delete)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'TcpTimedWaitDelay' -Delete)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'MaxUserPort' -Delete)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'TcpWindowSize' -Delete)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'GlobalMaxTcpWindowSize' -Delete)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'SackOpts' -Delete)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'TcpMaxDupAcks' -Delete)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'EnablePMTUDiscovery' -Delete -Same 1)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'EnablePMTUBHDetect' -Delete -Same 0)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'TcpMaxConnectRetransmissions' -Delete)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'TcpMaxDataRetransmissions' -Delete)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'MaxFreeTcbs' -Delete)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'MaxHashTableSize' -Delete)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'EnableTCPA' -Delete)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'EnableDCA' -Delete)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'DisableTaskOffload' -Delete -Same 0)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'CongestionAlgorithm' -Delete) )
   RegFrom = { $b = 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces'; foreach ($n in Get-AmSubKeyNames $b) { foreach ($v in 'TcpAckFrequency', 'TCPNoDelay', 'TcpDelAckTicks', 'TcpWindowSize') { New-AmReg "$b\$n" $v -Delete } } } }

@{ Id = 'fix-tcp-congestion'; Name = 'Standard TCP congestion control'; Category = 'Repair'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Congestion provider of the Internet template = CUBIC.'
   Benefit = 'BBR2, which some guides switch on, breaks connections inside the PC on 24H2 (reported for Steam and developer tools).'; Drawback = 'None.'; Compat = 'All supported builds.'
   Default = 'cubic.'; Source = 'https://learn.microsoft.com/en-us/answers/questions/3879946/fix-bbr2-bugs-on-windows-11 (user reports, not a Microsoft statement)'
   Settings = @( (New-AmSet 'tcp' 'congestion' 'cubic') ) }

@{ Id = 'fix-ipv6'; Name = 'Turn IPv6 back on'; Category = 'Repair'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'DisabledComponents = 0.'
   Benefit = 'Microsoft advises against disabling IPv6: parts of Windows may stop working. Connections that work better over IPv6 can use it again.'; Drawback = 'On a network with broken IPv6, set "prefer IPv4" (0x20) instead of turning it off.'; Compat = 'All supported builds.'
   Default = '0 or not present.'; Source = 'https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/configure-ipv6-in-windows'
   Reg = @( (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters' 'DisabledComponents' 0 -SameMissing) ) }

@{ Id = 'fix-adapter-defaults'; Name = 'Wired network adapter: driver defaults'; Category = 'Repair'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Interrupt moderation, checksum and segmentation offloads, receive scaling, flow control and buffers back to the default that the driver itself names.'
   Benefit = 'Adapter "gaming" packs turn these off. That costs processor time and can lose packets under load.'; Drawback = 'Values you tuned on purpose are reset. The connection drops for a moment after the restart.'; Compat = 'Connected wired adapters; only settings the driver offers.'
   Default = 'The default of the driver.'; Source = 'https://learn.microsoft.com/en-us/windows-server/networking/technologies/network-subsystem/net-sub-performance-tuning-nics'
   When = @('ethernet'); Conflicts = @('net-interrupt-moderation-off')
   SettingsFrom = { New-AmNicSet @('*InterruptModeration', '*IPChecksumOffloadIPv4', '*TCPChecksumOffloadIPv4', '*TCPChecksumOffloadIPv6', '*UDPChecksumOffloadIPv4', '*UDPChecksumOffloadIPv6', '*LsoV2IPv4', '*LsoV2IPv6', '*RSS', '*RscIPv4', '*RscIPv6', '*FlowControl', '*ReceiveBuffers', '*TransmitBuffers') $null } }

@{ Id = 'fix-gpu-timeouts'; Name = 'Normal graphics driver recovery'; Category = 'Repair'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Deletes TdrDelay, TdrDdiDelay, TdrLevel, TdrLimitCount, TdrLimitTime and the EnablePreemption switch.'
   Benefit = 'Windows restarts a hanging graphics driver after 2 seconds again. A longer delay only makes the freeze longer.'; Drawback = 'Programs that compute for a long time on the graphics card, such as some renderers, may ask you to raise TdrDelay.'; Compat = 'All supported builds.'
   Default = 'Not present.'; Source = 'https://learn.microsoft.com/en-us/windows-hardware/drivers/display/tdr-registry-keys'
   Reg = @( (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'TdrDelay' -Delete -Same 2)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'TdrDdiDelay' -Delete -Same 5)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'TdrLevel' -Delete -Same 3)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'TdrLimitCount' -Delete -Same 5)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'TdrLimitTime' -Delete -Same 60)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers\Scheduler' 'EnablePreemption' -Delete -Same 1) ) }

@{ Id = 'fix-fullscreen'; Name = 'Normal full screen behaviour'; Category = 'Repair'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'The GameDVR_FSEBehavior group of values = 0.'
   Benefit = 'Full screen games use the modern presentation path again, with quick Alt+Tab, overlays and variable refresh rate.'; Drawback = 'For one old game that needs it, use its Properties > Compatibility > Disable fullscreen optimizations.'; Compat = 'All supported builds.'
   Default = '0 or not present.'; Source = 'https://devblogs.microsoft.com/directx/demystifying-full-screen-optimizations/'
   Reg = @( (New-AmReg 'HKCU\System\GameConfigStore' 'GameDVR_FSEBehaviorMode' 0 -SameMissing)
            (New-AmReg 'HKCU\System\GameConfigStore' 'GameDVR_HonorUserFSEBehaviorMode' 0 -SameMissing)
            (New-AmReg 'HKCU\System\GameConfigStore' 'GameDVR_DXGIHonorFSEWindowsCompatible' 0 -SameMissing)
            (New-AmReg 'HKCU\System\GameConfigStore' 'GameDVR_EFSEFeatureFlags' 0 -SameMissing)
            (New-AmReg 'HKCU\System\GameConfigStore' 'GameDVR_FSEBehavior' -Delete) ) }

@{ Id = 'fix-memory-manager'; Name = 'Normal memory manager'; Category = 'Repair'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'DisablePagingExecutive = 0, LargeSystemCache = 0, SecondLevelDataCache = 0, IoPageLockLimit deleted.'
   Benefit = 'Windows may page out unused kernel code when memory is short. The other names are not read by Windows 11.'; Drawback = 'None.'; Compat = 'All supported builds.'
   Default = '0; IoPageLockLimit not present.'; Source = 'https://learn.microsoft.com/en-us/troubleshoot/windows-client/performance/introduction-to-the-page-file'
   Reg = @( (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' 'DisablePagingExecutive' 0 -SameMissing)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' 'LargeSystemCache' 0 -SameMissing)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' 'SecondLevelDataCache' 0 -SameMissing)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' 'IoPageLockLimit' -Delete -Same 0) ) }

@{ Id = 'fix-page-file'; Name = 'Let Windows manage the page file'; Category = 'Repair'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'PagingFiles = automatic, the same as the box "Automatically manage paging file size for all drives".'
   Benefit = 'Without a page file, programs fail to start or crash when the reserved memory runs out, even with free RAM left.'; Drawback = 'A size or drive you chose yourself is replaced.'; Compat = 'All supported builds.'
   Default = 'Automatic.'; Source = 'https://learn.microsoft.com/en-us/troubleshoot/windows-client/performance/introduction-to-the-page-file'
   Reg = @( (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' 'PagingFiles' ([string[]]@('?:\pagefile.sys')) 'MultiString') ) }

@{ Id = 'fix-sysmain'; Name = 'SysMain and prefetching on'; Category = 'Repair'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Service SysMain = automatic, EnablePrefetcher = 3.'
   Benefit = 'Programs you use often start from memory. Memory compression also needs this service.'; Drawback = 'None. Its cache is given back to programs at once when they need memory.'; Compat = 'All supported builds.'
   Default = 'Automatic; 3.'; Source = 'https://learn.microsoft.com/en-us/windows/iot/iot-enterprise/optimize/services'
   Settings = @( (New-AmSet 'service' 'SysMain' 'auto') )
   Reg = @( (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters' 'EnablePrefetcher' 3 -SameMissing) ) }

@{ Id = 'fix-memory-compression'; Name = 'Memory compression on'; Category = 'Repair'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Enable-MMAgent -MemoryCompression.'
   Benefit = 'Unpacking a page from memory is far quicker than reading it from any drive.'; Drawback = 'None measurable. The "Memory Compression" process shows memory that would otherwise be on the drive.'; Compat = 'All supported builds. Needs the service SysMain; after switching that one on, restart and apply this again if it fails.'
   Default = 'Enabled.'; Source = 'https://learn.microsoft.com/en-us/powershell/module/mmagent/enable-mmagent'
   Needs = @('fix-sysmain')
   Settings = @( (New-AmSet 'memory' 'MemoryCompression' 'enabled') ) }

@{ Id = 'fix-cpu-limit'; Name = 'Let the processor reach its highest clock'; Category = 'Repair'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Maximum processor state = 100% in the active plan, plugged in.'
   Benefit = 'A limit of 99%, a common "temperature fix", switches turbo boost off.'; Drawback = 'More heat than with the limit.'; Compat = 'All supported builds.'
   Default = '100%.'; Source = 'https://learn.microsoft.com/en-us/windows-hardware/customize/power-settings/configure-processor-power-management-options'
   SettingsFrom = { New-AmPowerSet 'CpuMax' 100 } }

@{ Id = 'fix-maintenance'; Name = 'Windows maintenance on'; Category = 'Repair'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Switches the tasks for drive optimization (TRIM), disk checks, component cleanup and recovery checks on, and deletes MaintenanceDisabled.'
   Benefit = 'SSDs get their regular TRIM and errors on the drive are found early.'; Drawback = 'None. Windows runs these while the PC is idle.'; Compat = 'All supported builds.'
   Default = 'Enabled.'; Source = 'https://learn.microsoft.com/en-us/windows/win32/taskschd/task-maintenence'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\Maintenance' 'MaintenanceDisabled' -Delete -Same 0) )
   SettingsFrom = { New-AmTaskSet @('\Microsoft\Windows\Defrag\ScheduledDefrag', '\Microsoft\Windows\Chkdsk\ProactiveScan', '\Microsoft\Windows\Servicing\StartComponentCleanup', '\Microsoft\Windows\RecoveryEnvironment\VerifyWinRE') 'enabled' } }
