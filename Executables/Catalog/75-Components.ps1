# Amethyst tweaks: services, scheduled tasks and Windows features, each on its own and with its own undo.
# Services that only start on demand are not listed: they use nothing until something needs them.

@{ Id = 'svc-print-off'; Name = 'Printing off'; Category = 'Services'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Services Spooler and PrintNotify = disabled.'
   Benefit = 'One process less, and no print spooler that could be attacked.'; Drawback = 'No printing at all, also not to PDF.'; Compat = 'Only when you never print.'
   Default = 'Spooler automatic, PrintNotify manual.'; Source = 'https://learn.microsoft.com/en-us/windows/iot/iot-enterprise/optimize/services'
   SettingsFrom = { New-AmServiceSet @('Spooler', 'PrintNotify') 'disabled' } }

@{ Id = 'svc-search-index-off'; Name = 'Search indexing off'; Category = 'Services'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Service WSearch = disabled.'
   Benefit = 'No indexing in the background. Noticeable on slow drives and old processors.'; Drawback = 'Searching inside files and in Outlook gets slow or incomplete. Start still finds programs.'; Compat = 'All supported builds.'
   Default = 'Automatic (delayed).'; Source = 'https://learn.microsoft.com/en-us/windows/win32/search/-search-indexing-process-overview'
   SettingsFrom = { New-AmServiceSet @('WSearch') 'disabled' } }

@{ Id = 'svc-file-sharing-off'; Name = 'Sharing files from this PC off'; Category = 'Services'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Services LanmanServer, FDResPub and SSDPSRV = disabled.'
   Benefit = 'This PC offers nothing to other devices on the network.'; Drawback = 'Shared folders and printers of this PC and automatic discovery of TVs and media devices stop working. You can still open folders of other PCs.'; Compat = 'PCs that share nothing.'
   Default = 'LanmanServer automatic, the others manual.'; Source = 'https://learn.microsoft.com/en-us/windows/iot/iot-enterprise/optimize/services'
   SettingsFrom = { New-AmServiceSet @('LanmanServer', 'FDResPub', 'SSDPSRV') 'disabled' } }

@{ Id = 'svc-connected-devices-off'; Name = 'Connected Devices Platform off'; Category = 'Services'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Services CDPSvc and CDPUserSvc = disabled.'
   Benefit = 'Two processes less.'; Drawback = 'Nearby sharing, Phone Link, clipboard sync and some Bluetooth pairing screens stop working.'; Compat = 'All supported builds.'
   Default = 'Automatic.'; Source = 'https://learn.microsoft.com/en-us/windows/iot/iot-enterprise/optimize/services'
   SettingsFrom = { New-AmServiceSet @('CDPSvc', 'CDPUserSvc') 'disabled' } }

@{ Id = 'svc-xbox-off'; Name = 'Xbox Live services off'; Category = 'Services'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Services XblAuthManager, XblGameSave and XboxNetApiSvc = disabled.'
   Benefit = 'Nothing measurable on most PCs: they only start when needed.'; Drawback = 'Xbox app, Game Pass, Xbox sign-in in games, cloud saves and party chat stop working. Controllers keep working.'; Compat = 'Only when you play nothing from the Xbox app or the Store.'
   Default = 'Manual.'; Source = 'https://learn.microsoft.com/en-us/windows/iot/iot-enterprise/optimize/services'
   SettingsFrom = { New-AmServiceSet @('XblAuthManager', 'XblGameSave', 'XboxNetApiSvc') 'disabled' } }

@{ Id = 'task-compat-appraiser'; Name = 'Compatibility Appraiser off'; Category = 'Scheduled tasks'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Disables the tasks that collect data about installed programs for Windows upgrades.'
   Benefit = 'CompatTelRunner.exe no longer uses the processor and the drive in the background.'; Drawback = 'Windows cannot warn about incompatible programs before a feature update.'; Compat = 'All supported builds.'
   Default = 'Enabled.'; Source = 'https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/remote-desktop-services-vdi-optimize-configuration'
   SettingsFrom = { New-AmTaskSet @('\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser', '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser Exp', '\Microsoft\Windows\Application Experience\MareBackup') 'disabled' } }

@{ Id = 'task-customer-experience'; Name = 'Customer Experience tasks off'; Category = 'Scheduled tasks'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Disables Consolidator, UsbCeip and the disk check reporting task Autochk\Proxy.'
   Benefit = 'No usage reports are collected.'; Drawback = 'None.'; Compat = 'All supported builds.'
   Default = 'Enabled.'; Source = 'https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/remote-desktop-services-vdi-optimize-configuration'
   SettingsFrom = { New-AmTaskSet @('\Microsoft\Windows\Customer Experience Improvement Program\Consolidator', '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip', '\Microsoft\Windows\Autochk\Proxy') 'disabled' } }

@{ Id = 'task-disk-data'; Name = 'Disk diagnostics upload off'; Category = 'Scheduled tasks'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Disables the DiskDiagnosticDataCollector task.'
   Benefit = 'Drive data is not sent to Microsoft.'; Drawback = 'None. Windows still warns about failing drives.'; Compat = 'All supported builds.'
   Default = 'Enabled.'; Source = 'https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/remote-desktop-services-vdi-optimize-configuration'
   SettingsFrom = { New-AmTaskSet @('\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector') 'disabled' } }

@{ Id = 'task-office-telemetry'; Name = 'Office telemetry tasks off'; Category = 'Scheduled tasks'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Disables every task in \Microsoft\Office whose name contains Telemetry.'
   Benefit = 'Office does not collect usage data at sign-in.'; Drawback = 'None at home.'; Compat = 'PCs with an Office version that has these tasks.'
   Default = 'Enabled.'; Source = 'https://learn.microsoft.com/en-us/office/compatibility/deploy-telemetry-dashboard'
   SettingsFrom = { foreach ($x in Get-ScheduledTask -TaskPath '\Microsoft\Office\' -ErrorAction SilentlyContinue | Where-Object TaskName -match 'Telemetry') { New-AmSet 'task' "$($x.TaskPath)$($x.TaskName)" 'disabled' } } }

@{ Id = 'feat-directplay'; Name = 'DirectPlay for old games'; Category = 'Windows features'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Turns the Windows feature DirectPlay on.'
   Benefit = 'Games from about 1997 to 2007 that ask for DirectPlay start.'; Drawback = 'Old network code is installed. Only turn it on when a game needs it.'; Compat = 'All supported builds.'
   Default = 'Off.'; Source = 'https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/enable-or-disable-windows-features-using-dism'
   SettingsFrom = { New-AmFeatureSet 'DirectPlay' 'enabled' } }

@{ Id = 'feat-netfx35'; Name = '.NET Framework 3.5'; Category = 'Windows features'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Turns the Windows feature NetFx3 on. Windows downloads it from Windows Update.'
   Benefit = 'Older programs and mod tools that need .NET 2.0 to 3.5 start.'; Drawback = 'Only useful for such programs.'; Compat = 'Needs an Internet connection.'
   Default = 'Off.'; Source = 'https://learn.microsoft.com/en-us/dotnet/framework/install/dotnet-35-windows'
   SettingsFrom = { New-AmFeatureSet 'NetFx3' 'enabled' } }

@{ Id = 'feat-media-player-off'; Name = 'Windows Media Player Legacy off'; Category = 'Windows features'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Turns the Windows feature WindowsMediaPlayer off.'
   Benefit = 'One old component less.'; Drawback = 'Some old games and programs use it to play videos.'; Compat = 'The Media Player app is not affected.'
   Default = 'On.'; Source = 'https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/enable-or-disable-windows-features-using-dism'
   SettingsFrom = { New-AmFeatureSet 'WindowsMediaPlayer' 'disabled' } }

@{ Id = 'feat-smb1-off'; Name = 'SMB 1.0 off'; Category = 'Windows features'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Turns the Windows feature SMB1Protocol off.'
   Benefit = 'Closes an outdated file sharing protocol that worms such as WannaCry used.'; Drawback = 'Network drives from before about 2010 are no longer reachable.'; Compat = 'All supported builds.'
   Default = 'Off.'; Source = 'https://learn.microsoft.com/en-us/windows-server/storage/file-server/troubleshoot/detect-enable-and-disable-smbv1-v2-v3'
   SettingsFrom = { New-AmFeatureSet 'SMB1Protocol' 'disabled' } }

@{ Id = 'feat-virtual-machines-off'; Name = 'Virtual machine features off'; Category = 'Windows features'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Turns the Windows features VirtualMachinePlatform, HypervisorPlatform and Microsoft-Hyper-V-All off.'
   Benefit = 'Microsoft names Virtual Machine Platform as something that can lower game performance. The effect differs per PC; measure it.'; Drawback = 'WSL 2, Docker, Windows Sandbox, Hyper-V and some Android emulators stop working.'; Compat = 'Only when you use none of these. Memory integrity stays as it is.'
   Default = 'Off, unless a program turned them on.'; Source = 'https://support.microsoft.com/en-us/topic/a255f612-2949-4373-a566-ff6f3f474613'
   Conflicts = @('dev-wsl2', 'dev-sandbox')
   SettingsFrom = { New-AmFeatureSet @('Microsoft-Hyper-V-All', 'HypervisorPlatform', 'VirtualMachinePlatform') 'disabled' } }

@{ Id = 'dev-wsl2'; Name = 'Ready for WSL 2 and Docker'; Category = 'Developer'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Turns the Windows feature VirtualMachinePlatform on. Afterwards install a distribution with: wsl --install'
   Benefit = 'Linux and containers run at nearly full speed.'; Drawback = 'The hypervisor runs all the time.'; Compat = 'Virtualization has to be on in the BIOS.'
   Default = 'Off.'; Source = 'https://learn.microsoft.com/en-us/windows/wsl/install-manual'
   Conflicts = @('feat-virtual-machines-off'); SettingsFrom = { New-AmFeatureSet 'VirtualMachinePlatform' 'enabled' } }

@{ Id = 'dev-sandbox'; Name = 'Windows Sandbox'; Category = 'Developer'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Turns the Windows feature Containers-DisposableClientVM on.'
   Benefit = 'A clean, throw-away Windows for trying unknown programs, or this tool.'; Drawback = 'The hypervisor runs all the time.'; Compat = 'Pro, Enterprise and Education. Virtualization has to be on in the BIOS.'
   Default = 'Off.'; Source = 'https://learn.microsoft.com/en-us/windows/security/application-security/application-isolation/windows-sandbox/'
   Conflicts = @('feat-virtual-machines-off'); SettingsFrom = { New-AmFeatureSet 'Containers-DisposableClientVM' 'enabled' } }

@{ Id = 'svc-app-helpers-manual'; Name = 'Helper services of other programs only on demand'; Category = 'Services'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Start type manual instead of automatic for the crash reporter of Autodesk, and for the SQL Server VSS writer when no SQL Server is installed. Only services that exist on this PC.'
   Benefit = 'One or two processes less. Autodesk CER used 27 MB and SQLWriter 2 MB on the PC they were measured on.'; Drawback = 'Autodesk may not send crash reports.'; Compat = 'Does nothing on a PC without these services. The programs themselves are not affected.'
   Default = 'Automatic, set by the installers.'; Source = 'https://learn.microsoft.com/en-us/sql/database-engine/configure-windows/sql-writer-service'
   SettingsFrom = { New-AmServiceSet @('Autodesk CER Service'; if (-not (Get-Service -Name 'MSSQL*' -ErrorAction SilentlyContinue)) { 'SQLWriter' }) 'manual' } }

@{ Id = 'svc-wired-pc'; Name = 'Data usage and airplane mode services off'; Category = 'Services'; Tier = 'Advanced'; Option = 'wired-pc'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Service DusmSvc (Data Usage) = disabled. RmSvc (Radio Management) = disabled as well, but only on a PC without any Wi-Fi or Bluetooth adapter.'
   Benefit = 'Up to two processes less. They used 1.9 and 2.4 MB on the PC they were measured on, so do not expect a noticeable difference.'
   Drawback = 'The Data usage page stays empty and data limits do not work. If you add Wi-Fi or Bluetooth later, undo this tweak, or the switches in Settings do not work.'
   Compat = 'PCs with a network cable and no data limit.'
   Default = 'DusmSvc automatic, RmSvc manual.'; Source = 'https://learn.microsoft.com/en-us/windows/iot/iot-enterprise/optimize/services'
   SettingsFrom = { New-AmServiceSet @('DusmSvc'; if (-not (@(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.NdisPhysicalMedium -in 1, 8, 9, 10 }).Count + @(Get-PnpDevice -Class Bluetooth -PresentOnly -ErrorAction SilentlyContinue).Count)) { 'RmSvc' }) 'disabled' } }
