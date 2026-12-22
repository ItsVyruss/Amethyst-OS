# Amethyst tweaks: processor, drives, USB, network adapter and graphics. All depend on the PC, so every entry
# names the hardware it needs. Experimental ones are never part of a profile and ask for a confirmation.

@{ Id = 'power-no-boost-battery'; Name = 'No turbo boost on battery'; Category = 'Power'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Processor boost mode = off in the active plan, on battery only.'
   Benefit = 'Less heat and noise, and usually more running time on battery.'; Drawback = 'Heavy work takes longer while on battery.'; Compat = 'PCs with a battery.'
   Default = 'On (2, aggressive).'; Source = 'https://learn.microsoft.com/en-us/windows-hardware/customize/power-settings/options-for-perf-state-engine-perfboostmode'
   When = @('battery'); SettingsFrom = { New-AmPowerSet 'Boost' 0 'dc' } }

@{ Id = 'power-saver-50'; Name = 'Energy Saver from 50% battery'; Category = 'Power'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Energy Saver threshold = 50% in the active plan, on battery.'
   Benefit = 'Background activity and screen brightness go down earlier.'; Drawback = 'The screen is darker below 50%.'; Compat = 'PCs with a battery.'
   Default = '30%.'; Source = 'https://learn.microsoft.com/en-us/windows-hardware/customize/power-settings/battery-threshold'
   When = @('battery'); SettingsFrom = { New-AmPowerSet 'SaverAt' 50 'dc' } }

@{ Id = 'power-wifi-battery'; Name = 'Wi-Fi: no power saving on battery'; Category = 'Power'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Wireless adapter power saving = maximum performance, on battery.'
   Benefit = 'Steadier Wi-Fi delay with some adapters.'; Drawback = 'Shorter running time on battery.'; Compat = 'PCs with a battery and Wi-Fi.'
   Default = 'Medium power saving.'; Source = 'https://learn.microsoft.com/en-us/windows-hardware/customize/power-settings/configure-processor-power-management-options'
   When = @('battery', 'wifi'); SettingsFrom = { New-AmPowerSet 'WifiPower' 0 'dc' } }

@{ Id = 'power-no-wake-timers'; Name = 'Programs cannot wake the PC'; Category = 'Power'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Allow wake timers = off in the active plan, plugged in.'
   Benefit = 'The PC stays asleep until you wake it.'; Drawback = 'Planned recordings, backups and update installs wait until you use the PC.'; Compat = 'All supported builds.'
   Default = 'On.'; Source = 'https://learn.microsoft.com/en-us/windows-hardware/customize/power-settings/sleep-settings-automatically-wake-for-tasks'
   SettingsFrom = { New-AmPowerSet 'WakeTimer' 0 } }

@{ Id = 'storage-hdd-awake'; Name = 'Hard disks keep spinning'; Category = 'Storage & Maintenance'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Turn off hard disk after = never in the active plan, plugged in.'
   Benefit = 'No pause of several seconds when a sleeping disk is needed.'; Drawback = 'More noise, power use and running hours.'; Compat = 'PCs with a hard disk. SSDs are not affected.'
   Default = '20 minutes.'; Source = 'https://learn.microsoft.com/en-us/windows-hardware/customize/power-settings/disk-settings-disk-idle-timeout'
   When = @('hdd'); SettingsFrom = { New-AmPowerSet 'HddIdle' 0 } }

@{ Id = 'storage-nvme-awake'; Name = 'NVMe drives rest later'; Category = 'Storage & Maintenance'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Primary and secondary NVMe idle timeout = 60 seconds (the longest Windows allows) in the active plan, plugged in.'
   Benefit = 'Can help when an NVMe drive causes short hitches after being idle.'; Drawback = 'The drive runs warmer and uses more power at idle. No gain on a drive without that problem.'; Compat = 'Desktop PCs with an NVMe drive that uses the driver of Windows.'
   Default = '0.2 and 2 seconds.'; Source = 'https://learn.microsoft.com/en-us/windows-hardware/design/component-guidelines/power-management-for-storage-hardware-devices-nvme'
   When = @('desktop', 'nvme', 'physical'); SettingsFrom = { New-AmPowerSet 'NvmeIdle1' 60000; New-AmPowerSet 'NvmeIdle2' 60000 } }

@{ Id = 'dev-usb3-link'; Name = 'USB 3 link power saving off'; Category = 'Devices'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'USB 3 Link Power Management = off in the active plan, plugged in.'
   Benefit = 'Can fix capture cards, audio interfaces and headsets on USB 3 that crackle or drop out.'; Drawback = 'Slightly more power use. No gain without such a problem.'; Compat = 'All supported builds.'
   Default = 'Moderate power savings.'; Source = 'https://learn.microsoft.com/en-us/windows-hardware/drivers/usbcon/usb-3-0-lpm-mechanism-'
   SettingsFrom = { New-AmPowerSet 'Usb3Link' 0 } }

@{ Id = 'dev-usb-hubs-awake'; Name = 'Windows may not switch off USB hubs'; Category = 'Devices'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'The box "Allow the computer to turn off this device to save power" of every USB root hub.'
   Benefit = 'Fixes controllers, mice and headsets that disconnect after idle time.'; Drawback = 'Slightly more power use.'; Compat = 'Desktop PCs. After moving devices to another USB controller, apply it again.'
   Default = 'On.'; Source = 'https://learn.microsoft.com/en-us/windows-hardware/drivers/kernel/wmi-and-the-power-management-tab'
   When = @('desktop'); SettingsFrom = { foreach ($d in Get-AmDevPower | Where-Object InstanceName -like 'USB\ROOT_HUB*') { New-AmSet 'devpower' $d.InstanceName 'disabled' } } }

@{ Id = 'net-llmnr-off'; Name = 'Turn off LLMNR'; Category = 'Network'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'DNS client policy EnableMulticast = 0.'
   Benefit = 'Other devices on the network cannot answer for a mistyped server name and catch your password.'; Drawback = 'Very old devices without DNS or mDNS are not found by name.'; Compat = 'All supported builds.'
   Default = 'On.'; Source = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-dnsclient'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' 'EnableMulticast' 0) ) }

@{ Id = 'net-interrupt-moderation-off'; Name = 'Wired adapter: no interrupt moderation'; Category = 'Network'; Tier = 'Experimental'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'The *InterruptModeration property of the connected wired adapter = 0.'
   Benefit = 'Each packet is reported at once instead of in small groups, which can save a fraction of a millisecond.'; Drawback = 'Costs processor time on every packet, and downloads can lower the frame rate. Measure before you keep it.'; Compat = 'Desktop PCs with a wired adapter whose driver has this setting.'
   Default = 'On.'; Source = 'https://learn.microsoft.com/en-us/windows-server/networking/technologies/network-subsystem/net-sub-performance-tuning-nics'
   When = @('desktop', 'ethernet'); Conflicts = @('fix-adapter-defaults'); SettingsFrom = { New-AmNicSet '*InterruptModeration' 0 } }

@{ Id = 'game-mpo-off'; Name = 'Turn off multiplane overlay (MPO)'; Category = 'Gaming'; Tier = 'Experimental'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Desktop Window Manager value OverlayTestMode = 5.'
   Benefit = 'A workaround for flicker, black screens or stutter with some drivers and several monitors.'; Drawback = 'Unsupported switch. Windowed games can get more delay, and variable refresh rate in windows may stop working.'; Compat = 'Only for PCs with that problem. Reports disagree on whether it works on every build.'
   Default = 'Not present (MPO on).'; Source = 'https://nvidia.custhelp.com/app/answers/detail/a_id/5157'
   When = @('gpu')
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows\Dwm' 'OverlayTestMode' 5) ) }

@{ Id = 'power-prefer-pcores'; Name = 'Prefer performance cores'; Category = 'Power'; Tier = 'Experimental'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Thread scheduling policy (also for short threads) = prefer performant processors, plugged in.'
   Benefit = 'For a program that Windows wrongly keeps on efficiency cores.'; Drawback = 'Works against Thread Director. Can lower performance in most programs, and uses more power.'; Compat = 'CPUs with performance and efficiency cores.'
   Default = 'Automatic (5).'; Source = 'https://learn.microsoft.com/en-us/windows-hardware/customize/power-settings/configuration-for-hetero-power-scheduling-schedulingpolicy'
   When = @('hybrid'); SettingsFrom = { New-AmPowerSet 'Hetero' 2; New-AmPowerSet 'HeteroShort' 2 } }

@{ Id = 'game-keyboard-delay'; Name = 'Shortest key repeat delay'; Category = 'Gaming'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'Keyboard property "Repeat delay" = short (KeyboardDelay = 0).'
   Benefit = 'A held key starts repeating sooner when typing or moving a cursor.'; Drawback = 'Does not change how fast a single key press reaches a game.'; Compat = 'All supported builds.'
   Default = '1.'; Source = 'https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-systemparametersinfow'
   Reg = @( (New-AmReg 'HKCU\Control Panel\Keyboard' 'KeyboardDelay' '0' 'String') ) }
