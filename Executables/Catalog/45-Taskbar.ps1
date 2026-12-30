# Amethyst tweaks: taskbar buttons and pins. The playbook always applies both.

@{ Id = 'taskbar-combine-always'; Name = 'Taskbar buttons: always combined, no labels'; Category = 'Customization'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'Settings > Personalization > Taskbar > Taskbar behaviors > "Combine taskbar buttons and hide labels" = Always, on the main screen (TaskbarGlomLevel = 0) and on other screens (MMTaskbarGlomLevel = 0). Removes the policy "Prevent grouping of taskbar items" (NoTaskGrouping), which would override it.'
   Benefit = 'One icon per program and never a text label, on every screen.'; Drawback = 'With several windows of one program you choose the window from the preview.'
   Compat = 'All supported builds (Windows 11 24H2 and later). Shows after File Explorer restarts or you sign in again.'
   Default = 'Always.'; Source = 'The names are the ones the taskbar and the Settings app of Windows 11 themselves contain (Taskbar.dll, SettingsHandlers_nt.dll, checked on build 26300). NoTaskGrouping is documented in StartMenu.admx.'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarGlomLevel' 0)
            (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'MMTaskbarGlomLevel' 0)
            (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer' 'NoTaskGrouping' -Delete)
            (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer' 'NoTaskGrouping' -Delete) ) }

@{ Id = 'fix-taskbar-pins'; Name = 'Remove blank icons from the taskbar'; Category = 'Repair'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Removes taskbar pins whose shortcut, program or Store app no longer exists, for example Microsoft Edge after Amethyst removed it. Working pins keep their place. If the pin list has an unknown format, nothing is changed.'
   Benefit = 'No blank icon where a removed program was pinned.'; Drawback = 'File Explorer restarts once when a pin is removed; open folder windows close.'
   Compat = 'All supported builds. Pins of programs on other drives are left alone.'
   Default = 'Windows unpins a program only when its own uninstaller asks for it.'; Source = 'The pin list (Taskband) is not documented by Microsoft. Its layout was checked on build 26300, and is checked again before every change.'
   Test = { @(Get-AmDeadPins).Count -eq 0 }
   Apply = { Repair-AmTaskbarPins }
   Undo = { Undo-AmTaskbarPins } }
