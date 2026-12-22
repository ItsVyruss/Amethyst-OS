# Amethyst tweaks: network. Offloads, receive scaling and window scaling make a connection faster, so
# these tweaks make sure they are ON. Nothing here turns hardware acceleration off.

@{ Id = 'net-tcp-window'; Name = 'Make sure TCP window scaling is normal'; Category = 'Network'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Receive window auto-tuning level = normal, the Windows default. Old "network boosters" often turn it off.'
   Benefit = 'Without it, fast connections cannot reach their full download speed.'; Drawback = 'None.'; Compat = 'All supported builds.'
   Settings = @( (New-AmSet 'tcp' 'autotuning' 'normal') ) }

@{ Id = 'net-rss'; Name = 'Make sure receive side scaling is on'; Category = 'Network'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Global RSS = enabled, the Windows default.'
   Benefit = 'Network work is spread over several CPU cores instead of one.'; Drawback = 'None.'; Compat = 'Used only by adapters that support it.'
   Settings = @( (New-AmSet 'tcp' 'rss' 'enabled') ) }

@{ Id = 'net-rsc'; Name = 'Make sure receive segment coalescing is on'; Category = 'Network'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Global RSC = enabled, the Windows default.'
   Benefit = 'Less CPU time per downloaded megabyte.'; Drawback = 'Can slow down some virtual switches; undo it if a virtual machine has slow downloads.'; Compat = 'Used only by adapters that support it.'
   Settings = @( (New-AmSet 'tcp' 'rsc' 'enabled') ) }

@{ Id = 'net-ecn'; Name = 'Turn on ECN'; Category = 'Network'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'TCP Explicit Congestion Notification = enabled.'
   Benefit = 'A router that supports it can signal a full line without dropping packets.'; Drawback = 'A few old routers and servers handle it badly.'; Compat = 'Only TCP; most games use UDP and are not affected.'
   Settings = @( (New-AmSet 'tcp' 'ecn' 'enabled') ) }

@{ Id = 'net-adapter-awake'; Name = 'Windows may not switch off the network adapter'; Category = 'Network'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'The box "Allow the computer to turn off this device to save power" of each connected physical adapter.'
   Benefit = 'Fixes adapters that lose the connection after idle time or sleep.'; Drawback = 'Slightly more power use. Wake-on-LAN may stop working. Does not lower ping on a connection that already works.'; Compat = 'Desktop PCs; adapters whose driver has this setting.'
   When = @('desktop')
   SettingsFrom = { foreach ($n in (Get-AmHardware).Nics | Where-Object Status -eq 'Up') { if ($null -ne (Get-AmProviderValue 'nicpower' $n.InterfaceGuid)) { New-AmSet 'nicpower' $n.InterfaceGuid 'disabled' } } } }

@{ Id = 'net-eee-off'; Name = 'Turn off Energy-Efficient Ethernet'; Category = 'Network'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'The *EEE property of the wired adapter = 0, only when the driver offers it.'
   Benefit = 'Fixes wired connections that drop out with some switches.'; Drawback = 'Slightly more power use. Does not make a stable connection faster.'; Compat = 'Wired adapters whose driver has this setting.'
   When = @('ethernet')
   SettingsFrom = { foreach ($n in (Get-AmHardware).Nics | Where-Object NdisPhysicalMedium -eq 14) { if ($null -ne (Get-AmProviderValue 'nicprop' "$($n.InterfaceGuid)|*EEE")) { New-AmSet 'nicprop' "$($n.InterfaceGuid)|*EEE" '0' } } } }

@{ Id = 'net-wifi-performance'; Name = 'Wi-Fi: no power saving while plugged in'; Category = 'Network'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Power plan > Wireless adapter settings > Power saving mode = Maximum performance (plugged in only).'
   Benefit = 'Steadier Wi-Fi delay with some adapters.'; Drawback = 'Slightly more power use.'; Compat = 'PCs with Wi-Fi.'
   When = @('wifi'); SettingsFrom = { New-AmPowerSet 'WifiPower' 0 } }
