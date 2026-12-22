# Amethyst tweaks: taskbar, Explorer and devices. All are switches that Windows itself has in Settings
# or in a properties window.

@{ Id = 'ui-file-extensions'; Name = 'Show file extensions'; Category = 'Customization'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'Explorer option HideFileExt = 0.'; Benefit = 'You can see that "photo.jpg.exe" is a program.'; Drawback = 'Names are longer.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'HideFileExt' 0) ) }

@{ Id = 'ui-hidden-files'; Name = 'Show hidden files'; Category = 'Customization'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'Explorer option Hidden = 1. Protected system files stay hidden.'; Benefit = 'Folders like AppData are visible.'; Drawback = 'More items in each folder.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Hidden' 1) ) }

@{ Id = 'ui-explorer-this-pc'; Name = 'Open File Explorer to This PC'; Category = 'Customization'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'Explorer option LaunchTo = 1.'; Benefit = 'Your drives are shown first.'; Drawback = 'Quick access is one click away.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'LaunchTo' 1) ) }

@{ Id = 'ui-nav-expand'; Name = 'Navigation pane follows the open folder'; Category = 'Customization'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'Explorer option NavPaneExpandToCurrentFolder = 1.'; Benefit = 'The folder tree always shows where you are.'; Drawback = 'The tree scrolls while you browse.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'NavPaneExpandToCurrentFolder' 1) ) }

@{ Id = 'ui-taskbar-left'; Name = 'Taskbar icons on the left'; Category = 'Customization'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Taskbar alignment TaskbarAl = 0.'; Benefit = 'Start is always in the same corner.'; Drawback = 'Preference only.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarAl' 0) ) }

@{ Id = 'ui-taskbar-search-icon'; Name = 'Show search as an icon only'; Category = 'Customization'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Taskbar search SearchboxTaskbarMode = 1.'; Benefit = 'More room on the taskbar.'; Drawback = 'Preference only.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Search' 'SearchboxTaskbarMode' 1) ) }

@{ Id = 'ui-taskview-off'; Name = 'Hide the Task view button'; Category = 'Customization'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Taskbar option ShowTaskViewButton = 0.'; Benefit = 'More room on the taskbar.'; Drawback = 'Use Win+Tab instead.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowTaskViewButton' 0) ) }

@{ Id = 'ui-alttab-windows'; Name = 'Alt+Tab shows windows only, no browser tabs'; Category = 'Customization'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Multitasking option MultiTaskingAltTabFilter = 3.'; Benefit = 'Faster to find the right window.'; Drawback = 'Edge tabs are not listed.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'MultiTaskingAltTabFilter' 3) ) }

@{ Id = 'ui-desktop-this-pc'; Name = 'Show This PC on the desktop'; Category = 'Customization'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'The box in Desktop icon settings.'; Benefit = 'Quick way to your drives.'; Drawback = 'One more icon.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel' '{20D04FE0-3AEA-1069-A2D8-08002B30309D}' 0) ) }

@{ Id = 'ui-dark'; Name = 'Dark mode'; Category = 'Customization'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'AppsUseLightTheme = 0 and SystemUsesLightTheme = 0.'; Benefit = 'Easier on the eyes in a dark room.'; Drawback = 'Preference only.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'AppsUseLightTheme' 0)
            (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'SystemUsesLightTheme' 0) ) }

@{ Id = 'dev-autoplay-off'; Name = 'Turn off AutoPlay'; Category = 'Devices'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'The switch in Settings > Bluetooth & devices > AutoPlay (DisableAutoplay = 1).'; Benefit = 'Nothing opens by itself when you connect a drive.'; Drawback = 'Open drives yourself in Explorer.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers' 'DisableAutoplay' 1) ) }

@{ Id = 'dev-default-printer'; Name = 'Windows does not change the default printer'; Category = 'Devices'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'The switch "Let Windows manage my default printer" (LegacyDefaultPrinterMode = 1).'; Benefit = 'The printer you chose stays the default.'; Drawback = 'None.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\Windows NT\CurrentVersion\Windows' 'LegacyDefaultPrinterMode' 1) ) }

@{ Id = 'dev-usb-awake'; Name = 'USB devices are not put to sleep'; Category = 'Devices'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Power plan > USB selective suspend = off (plugged in only).'; Benefit = 'Fixes headsets, microphones and controllers that drop out or wake up slowly.'; Drawback = 'Slightly more power use.'; Compat = 'All supported builds.'
   SettingsFrom = { New-AmPowerSet 'UsbSleep' 0 } }
