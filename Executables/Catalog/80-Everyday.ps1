# Amethyst tweaks: updates, privacy, troubleshooting and small comforts.

@{ Id = 'upd-feature-delay'; Name = 'Feature updates half a year later'; Category = 'Windows Update'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Windows Update policies DeferFeatureUpdates = 1 and DeferFeatureUpdatesPeriodInDays = 180.'
   Benefit = 'New Windows versions arrive after most early problems are fixed. Security updates still come at once.'; Drawback = 'New features arrive later.'; Compat = 'Pro, Enterprise and Education. Home ignores it.'
   Default = 'No delay.'; Source = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-update'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'DeferFeatureUpdates' 1)
            (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'DeferFeatureUpdatesPeriodInDays' 180) ) }

@{ Id = 'upd-quality-delay'; Name = 'Monthly updates four days later'; Category = 'Windows Update'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Windows Update policies DeferQualityUpdates = 1 and DeferQualityUpdatesPeriodInDays = 4.'
   Benefit = 'A faulty monthly update is usually noticed and pulled within days.'; Drawback = 'Security fixes arrive four days later.'; Compat = 'Pro, Enterprise and Education. Home ignores it.'
   Default = 'No delay.'; Source = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-update'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'DeferQualityUpdates' 1)
            (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'DeferQualityUpdatesPeriodInDays' 4) ) }

@{ Id = 'upd-no-previews'; Name = 'No optional preview updates'; Category = 'Windows Update'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Policy "Enable optional updates" = disabled (SetAllowOptionalContent = 0).'
   Benefit = 'Untested previews and features that are still rolling out are not installed early.'; Drawback = 'New features arrive with the normal updates.'; Compat = 'All supported builds.'
   Default = 'Not configured.'; Source = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-update'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'SetAllowOptionalContent' 0) ) }

@{ Id = 'upd-background-bandwidth'; Name = 'Updates use at most a quarter of the line'; Category = 'Windows Update'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Delivery Optimization policy DOPercentageMaxBackgroundBandwidth = 25.'
   Benefit = 'A download in the background disturbs games and calls less.'; Drawback = 'Updates take longer.'; Compat = 'All supported builds.'
   Default = 'Automatic.'; Source = 'https://learn.microsoft.com/en-us/windows/deployment/do/waas-delivery-optimization-reference'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DOPercentageMaxBackgroundBandwidth' 25) ) }

@{ Id = 'priv-language-list'; Name = 'Websites cannot read your language list'; Category = 'Privacy & AI'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'HttpAcceptLanguageOptOut = 1.'
   Benefit = 'One detail less to recognise you by.'; Drawback = 'Some websites open in English.'; Compat = 'All supported builds.'
   Default = 'Off.'; Source = 'https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services'
   Reg = @( (New-AmReg 'HKCU\Control Panel\International\User Profile' 'HttpAcceptLanguageOptOut' 1) ) }

@{ Id = 'priv-app-launch-tracking'; Name = 'Do not record which programs you start'; Category = 'Privacy & AI'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'Explorer option Start_TrackProgs = 0.'
   Benefit = 'No list of the programs you use most.'; Drawback = 'Start and search cannot put your most used programs first.'; Compat = 'All supported builds.'
   Default = 'On.'; Source = 'https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_TrackProgs' 0) ) }

@{ Id = 'priv-inking-typing'; Name = 'Do not learn from typing and handwriting'; Category = 'Privacy & AI'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'RestrictImplicitInkCollection = 1, RestrictImplicitTextCollection = 1, HarvestContacts = 0.'
   Benefit = 'Windows builds no personal dictionary from what you write.'; Drawback = 'Suggestions of the touch keyboard and handwriting get worse.'; Compat = 'All supported builds.'
   Default = 'On.'; Source = 'https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\InputPersonalization' 'RestrictImplicitInkCollection' 1)
            (New-AmReg 'HKCU\SOFTWARE\Microsoft\InputPersonalization' 'RestrictImplicitTextCollection' 1)
            (New-AmReg 'HKCU\SOFTWARE\Microsoft\InputPersonalization\TrainedDataStore' 'HarvestContacts' 0) ) }

@{ Id = 'priv-feedback'; Name = 'Windows does not ask for feedback'; Category = 'Privacy & AI'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Feedback frequency NumberOfSIUFInPeriod = 0.'
   Benefit = 'No survey notifications.'; Drawback = 'None.'; Compat = 'All supported builds.'
   Default = 'Automatic.'; Source = 'https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\Siuf\Rules' 'NumberOfSIUFInPeriod' 0) ) }

@{ Id = 'priv-lockscreen-ads'; Name = 'No tips and ads on the lock screen'; Category = 'Privacy & AI'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'RotatingLockScreenOverlayEnabled = 0 and SubscribedContent-338387Enabled = 0.'
   Benefit = 'Only your picture and the time.'; Drawback = 'None.'; Compat = 'All supported builds.'
   Default = 'On.'; Source = 'The switch in Settings; Microsoft does not document the registry value.'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'RotatingLockScreenOverlayEnabled' 0)
            (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContent-338387Enabled' 0) ) }

@{ Id = 'sys-long-paths'; Name = 'Paths longer than 260 characters'; Category = 'Developer'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'LongPathsEnabled = 1.'
   Benefit = 'Development tools and games with deep folders no longer fail with "path too long".'; Drawback = 'Only programs that support it benefit. File Explorer does not.'; Compat = 'All supported builds.'
   Default = 'Off.'; Source = 'https://learn.microsoft.com/en-us/windows/win32/fileio/maximum-file-path-limitation'
   Reg = @( (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\FileSystem' 'LongPathsEnabled' 1) ) }

@{ Id = 'sys-storage-sense'; Name = 'Turn on Storage Sense'; Category = 'Storage & Maintenance'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Policy "Allow Storage Sense" = enabled (AllowStorageSenseGlobal = 1).'
   Benefit = 'Windows removes old temporary files by itself when the drive gets full.'; Drawback = 'The main switch in Settings is locked until you undo this.'; Compat = 'All supported builds.'
   Default = 'Off until the drive is nearly full.'; Source = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-storage'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\StorageSense' 'AllowStorageSenseGlobal' 1) ) }

@{ Id = 'sys-stop-on-crash'; Name = 'Stay on the crash screen'; Category = 'System'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'CrashControl AutoReboot = 0.'
   Benefit = 'You can read the stop code instead of finding the PC restarted.'; Drawback = 'After a crash you have to restart the PC yourself.'; Compat = 'All supported builds.'
   Default = 'Restarts by itself.'; Source = 'https://learn.microsoft.com/en-us/troubleshoot/windows-client/performance/configure-system-failure-and-recovery-options'
   Reg = @( (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\CrashControl' 'AutoReboot' 0) ) }

@{ Id = 'sys-verbose-status'; Name = 'Show what Windows does at start and shutdown'; Category = 'System'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Policy "Display highly detailed status messages" (VerboseStatus = 1).'
   Benefit = 'Shows which step makes a sign-in or shutdown slow.'; Drawback = 'More text on the screen.'; Compat = 'All supported builds.'
   Default = 'Off.'; Source = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-logon'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'VerboseStatus' 1) ) }

@{ Id = 'ui-clock-seconds'; Name = 'Seconds in the taskbar clock'; Category = 'Customization'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Taskbar option ShowSecondsInSystemClock = 1.'
   Benefit = 'Exact time at a glance.'; Drawback = 'Slightly more power use on laptops, as Windows itself notes.'; Compat = 'All supported builds.'
   Default = 'Off.'; Source = 'The switch in Settings; Microsoft does not document the registry value.'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowSecondsInSystemClock' 1) ) }

@{ Id = 'ui-start-notices-off'; Name = 'No suggestions and account notices in Start'; Category = 'Customization'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'Start_IrisRecommendations = 0 and Start_AccountNotifications = 0.'
   Benefit = 'No adverts for Microsoft 365, backup or apps in Start.'; Drawback = 'None.'; Compat = 'All supported builds.'
   Default = 'On.'; Source = 'The switch in Settings; Microsoft does not document the registry value.'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_IrisRecommendations' 0)
            (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_AccountNotifications' 0) ) }

@{ Id = 'ui-explorer-notices-off'; Name = 'No notices in File Explorer'; Category = 'Customization'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'Explorer option ShowSyncProviderNotifications = 0.'
   Benefit = 'No adverts for OneDrive in File Explorer.'; Drawback = 'Other cloud programs cannot show notices there either.'; Compat = 'All supported builds.'
   Default = 'On.'; Source = 'The switch in Settings; Microsoft does not document the registry value.'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowSyncProviderNotifications' 0) ) }
