# Tweaks we left out, and why

Popular advice that Amethyst OS does not follow. The same list is in the menu of `Amethyst-Tweaks.cmd`.

### Timer resolution tools (0.5 ms)
**No effect.** Since Windows 10 2004 a timer request only affects the program that makes it. A separate tool cannot improve the timers of a game.

Instead: Nothing. Games ask for the timer they need. Put it back with `fix-timer-requests`. [Source](https://learn.microsoft.com/en-us/windows/win32/api/timeapi/nf-timeapi-timebeginperiod)

### useplatformclock, disabledynamictick, tscsyncpolicy
**Harmful.** Microsoft documents these boot switches for debugging only. A forced platform clock makes every time query slower.

Instead: Leave them out of the boot entry. Put it back with `fix-boot-timers`. [Source](https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/bcdedit--set)

### Win32PrioritySeparation 26, 2A, 38...
**No proven benefit.** Windows already gives the program in front longer time slices. No reproducible gain in games is known for other values.

Instead: Keep 2, the default. Put it back with `fix-scheduler`. Source: No public documentation of the bit values.

### SystemResponsiveness 0 and MMCSS "Games" priority
**No proven benefit.** They only affect threads that register with the multimedia scheduler. That is mainly audio; hardly any game does.

Instead: Keep the defaults. Put it back with `fix-multimedia-scheduler`. [Source](https://learn.microsoft.com/en-us/windows/win32/procthread/multimedia-class-scheduler-service)

### NetworkThrottlingIndex ffffffff
**No proven benefit.** The limit only works while multimedia plays, and is far above what a game sends.

Instead: Keep 10, the default. Put it back with `fix-multimedia-scheduler`. [Source](https://learn.microsoft.com/en-us/windows/win32/procthread/multimedia-class-scheduler-service)

### High or realtime priority for games
**Harmful.** It can starve audio, input and the game's own helpers.

Instead: Close heavy background programs instead. Put it back with `fix-process-priorities`. [Source](https://learn.microsoft.com/en-us/windows/win32/procthread/scheduling-priorities)

### Core parking off
**No effect.** The Balanced plan already keeps every core available on mains power (100% in the default plan of build 26300). Ryzen X3D CPUs with two chiplets need parking to pick the right cores.

Instead: Keep the Balanced plan. [Source](https://learn.microsoft.com/en-us/windows-hardware/customize/power-settings/options-for-core-parking-cpmincores)

### C-states or processor idle off
**Harmful.** Constant heat and power use, and less room for boost on the busy cores.

Instead: Leave idle states on. [Source](https://learn.microsoft.com/en-us/windows-hardware/customize/power-settings/configure-processor-power-management-options)

### Fixed processor affinity, interrupt affinity and MSI mode for all devices
**Harmful.** Takes choices away from the scheduler and the driver, which know the cache and core layout. A wrong value can stop a device or Windows from starting.

Instead: Leave it to Windows, Thread Director and the drivers. [Source](https://learn.microsoft.com/en-us/windows-hardware/drivers/kernel/enabling-message-signaled-interrupts-in-the-registry)

### TCPNoDelay, TcpWindowSize, DefaultTTL and similar
**No effect.** The TCP driver does not contain these names any more, so nothing reads them (checked in the system files of build 26300: tcpip.sys). TcpAckFrequency still exists, but games use UDP or set this themselves.

Instead: Nothing. Put it back with `fix-tcp-registry`. [Source](https://learn.microsoft.com/en-us/windows-server/networking/technologies/network-subsystem/net-sub-performance-tuning-nics)

### "Windows reserves 20% of your bandwidth"
**No effect.** The QoS limit only applies while a program reserves bandwidth. Nothing is held back otherwise.

Instead: Nothing. [Source](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-qos)

### Turning off checksum offload, LSO, RSS or RSC
**Harmful.** Moves work from the network adapter to the processor. Microsoft recommends leaving checksum offloads on, and receive scaling depends on them.

Instead: Keep the driver defaults. Put it back with `fix-adapter-defaults`. [Source](https://learn.microsoft.com/en-us/windows-server/networking/technologies/network-subsystem/net-sub-performance-tuning-nics)

### Turning IPv6 off
**Harmful.** Microsoft: parts of Windows may stop working. It does not lower delay.

Instead: If a network has broken IPv6, prefer IPv4 instead. Put it back with `fix-ipv6`. [Source](https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/configure-ipv6-in-windows)

### A fixed MTU for everyone
**Situational.** Windows finds the right size for each connection by itself. A fixed value only helps on a line that blocks the messages for it.

Instead: Change it only when some websites hang while others work, and only to a value you tested. [Source](https://learn.microsoft.com/en-us/windows-server/networking/technologies/network-subsystem/net-sub-performance-tuning-nics)

### Page file off
**Harmful.** Programs reserve more memory than they use. Without a page file they fail or crash when the limit is reached, even with free RAM.

Instead: Let Windows manage it. Put it back with `fix-page-file`. [Source](https://learn.microsoft.com/en-us/troubleshoot/windows-client/performance/introduction-to-the-page-file)

### RAM cleaners and emptying the standby list
**Harmful.** Standby memory is a cache that Windows gives away at once. Emptying it only causes new reads from the drive.

Instead: Close programs you do not need. [Source](https://learn.microsoft.com/en-us/sysinternals/downloads/rammap)

### LargeSystemCache, SecondLevelDataCache, IoPageLockLimit
**No effect.** The kernel does not contain these names any more (checked in the system files of build 26300: ntoskrnl.exe).

Instead: Nothing. Put it back with `fix-memory-manager`. [Source](https://learn.microsoft.com/en-us/troubleshoot/windows-client/performance/introduction-to-the-page-file)

### SysMain (Superfetch) off
**Harmful.** Its cache is standby memory, so nothing is gained, and memory compression depends on the service.

Instead: Leave it on. Put it back with `fix-sysmain`. [Source](https://learn.microsoft.com/en-us/windows/iot/iot-enterprise/optimize/services)

### TdrDelay and TdrLevel
**Harmful.** They hide a hanging graphics driver instead of fixing it.

Instead: Lower an unstable overclock, or install another driver. Put it back with `fix-gpu-timeouts`. [Source](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/tdr-registry-keys)

### Fullscreen optimizations off for everything
**Harmful.** Current games then lose quick Alt+Tab, overlays and variable refresh rate without getting less delay.

Instead: Turn it off for one old game in its Properties. Put it back with `fix-fullscreen`. [Source](https://devblogs.microsoft.com/directx/demystifying-full-screen-optimizations/)

### TRIM or write-cache flushing off
**Harmful.** Without TRIM an SSD gets slower. Without flushing, a power cut can destroy the file system.

Instead: Leave both on. Put it back with `storage-trim`. [Source](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/fsutil-behavior)

### MouseDataQueueSize and KeyboardDataQueueSize
**No effect.** They set how many events are kept when Windows is too busy to read them. A smaller value can lose input and never makes it faster.

Instead: Nothing. [Source](https://learn.microsoft.com/en-us/previous-versions/ms834212(v=msdn.10))

### NVMe idle timeout 0
**Unclear.** Microsoft documents the range, but not what 0 does.

Instead: Use "NVMe drives rest later" when a drive really causes hitches. [Source](https://learn.microsoft.com/en-us/windows-hardware/design/component-guidelines/power-management-for-storage-hardware-devices-nvme)

### Network off during Modern Standby
**Obsolete.** Microsoft marks this power setting as deprecated since Windows 10 2004.

Instead: Use hibernation for long breaks. [Source](https://learn.microsoft.com/en-us/windows-hardware/customize/power-settings/no-subgroup-settings-allow-networking-during-standby)

### Defender, firewall, SmartScreen, memory integrity or processor mitigations off
**Harmful.** Amethyst never trades security for speed. The engine refuses to change them.

Instead: If you accept the risk, memory integrity has its own switch in Windows Security. [Source](https://support.microsoft.com/en-us/topic/a255f612-2949-4373-a566-ff6f3f474613)

### Windows Update off
**Harmful.** Leaves known holes open and breaks the Store and drivers.

Instead: Choose when updates come: profile "updates". [Source](https://learn.microsoft.com/en-us/windows/deployment/update/waas-restart)

## Things no tweak can do for you

### Memory below its rated speed
New memory runs at a slow standard speed until its profile (XMP, EXPO or DOCP) is switched on in the BIOS. Often the largest free gain on a gaming PC.

What to do: Switch the profile on in the BIOS. If the PC becomes unstable, switch it off again. Source: Manual of the mainboard.

### Screen below its highest refresh rate
Windows often starts a new screen at 60 Hz.

What to do: Settings > System > Display > Advanced display. [Source](https://support.microsoft.com/en-us/windows/change-the-refresh-rate-on-your-monitor-in-windows-c8ea729e-0678-015c-c415-f806f04aae5a)

### Resizable BAR / Smart Access Memory
Lets the processor reach all graphics memory at once. Helps in many newer games.

What to do: Switch it on in the BIOS (Above 4G decoding, Resizable BAR). [Source](https://www.nvidia.com/en-us/geforce/news/geforce-rtx-30-series-resizable-bar-support/)

### Driver settings (Reflex, Anti-Lag, low latency, V-Sync)
They are stored per game inside the driver and change with every version. Reflex or Anti-Lag in the game itself is the better switch.

What to do: Use the settings of the game first, then the NVIDIA app, AMD Software or Intel Graphics Software. [Source](https://www.nvidia.com/en-us/geforce/news/reflex-low-latency-platform/)

### Delay while someone downloads
The queue is in the router. No Windows setting can shorten it.

What to do: Switch on SQM or smart queue management in the router and test with a bufferbloat test. [Source](https://www.bufferbloat.net/projects/bloat/wiki/What_can_I_do_about_Bufferbloat/)

### Crackling or delayed sound
Enhancements belong to each device and driver.

What to do: Settings > System > Sound > your device > Audio enhancements: off. For music production use the ASIO driver of the interface. [Source](https://learn.microsoft.com/en-us/windows-hardware/drivers/audio/low-latency-audio)

### Bluetooth headset sounds poor in calls
Classic Bluetooth switches to a low quality mode while the microphone is used.

What to do: Use another microphone, or a headset and adapter with LE Audio. [Source](https://learn.microsoft.com/en-us/windows-hardware/drivers/bluetooth/bluetooth-low-energy-audio)

### Slow builds and package installs
A Dev Drive uses ReFS and a faster antivirus mode for source code.

What to do: Settings > System > Storage > Disks & volumes > Create Dev Drive. [Source](https://learn.microsoft.com/en-us/windows/dev-drive/)

### NUMA and memory interleaving
Desktop processors have one memory node. On workstations with several, programs have to support it themselves.

What to do: Leave it to the BIOS default. [Source](https://learn.microsoft.com/en-us/windows/win32/procthread/numa-support)
