# Amethyst tweaks: system, privacy and Windows Update. Option 'control' = offered in
# Amethyst-Tweaks.cmd and Tweaks.ps1, not switched on by a checkbox of the playbook. Several of these are also set by the
# playbook itself; here each one can be checked, applied and undone on its own.

@{ Id = 'sys-widgets-off'; Name = 'Turn off Widgets'; Category = 'System'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'Policy "Allow widgets" (Dsh AllowNewsAndInterests) = 0.'
   Benefit = 'The Widgets board and its background web processes no longer start.'; Drawback = 'No weather or news board.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Dsh' 'AllowNewsAndInterests' 0) ) }

@{ Id = 'sys-recall-off'; Name = 'Turn off Recall snapshots'; Category = 'System'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'WindowsAI policies DisableAIDataAnalysis = 1 and AllowRecallEnablement = 0.'
   Benefit = 'Windows does not save pictures of your screen.'; Drawback = 'Recall cannot be used.'; Compat = 'Only has an effect on Copilot+ PCs.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 1)
            (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'AllowRecallEnablement' 0) ) }

@{ Id = 'sys-advertising-id'; Name = 'Turn off the advertising ID'; Category = 'System'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'The switch in Settings > Privacy > General (AdvertisingInfo Enabled = 0).'
   Benefit = 'Store apps cannot use a shared ID to follow you between apps.'; Drawback = 'Ads in apps are less personal, not fewer.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled' 0) ) }

@{ Id = 'sys-suggestions-off'; Name = 'No tips and suggested apps from Windows'; Category = 'System'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'The switches for tips, suggested content in Settings and silently installed apps (ContentDeliveryManager).'
   Benefit = 'No promotional notifications and no apps installed by Microsoft promotions.'; Drawback = 'None.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SilentInstalledAppsEnabled' 0)
            (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SoftLandingEnabled' 0)
            (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContent-338389Enabled' 0)
            (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContent-338393Enabled' 0)
            (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContent-353694Enabled' 0)
            (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContent-353696Enabled' 0) ) }

@{ Id = 'sys-tailored-off'; Name = 'No personalised offers from diagnostic data'; Category = 'System'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'User policy DisableTailoredExperiencesWithDiagnosticData = 1.'
   Benefit = 'Microsoft does not use diagnostic data to show you tips and ads.'; Drawback = 'None.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Software\Policies\Microsoft\Windows\CloudContent' 'DisableTailoredExperiencesWithDiagnosticData' 1) ) }

@{ Id = 'sys-activity-history'; Name = 'Turn off activity history'; Category = 'System'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'System policies EnableActivityFeed = 0 and PublishUserActivities = 0.'
   Benefit = 'Windows does not keep a list of the apps and files you opened for this purpose.'; Drawback = 'None on Windows 11, where Timeline is gone.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableActivityFeed' 0)
            (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'PublishUserActivities' 0) ) }

@{ Id = 'sys-background-apps'; Name = 'Do not let Store apps run in the background'; Category = 'System'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'App privacy policy LetAppsRunInBackground = 2 (force deny).'
   Benefit = 'Store apps stop working once they are closed. Desktop programs are not affected.'; Drawback = 'Mail, chat and alarm apps from the Store give no notifications while closed.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsRunInBackground' 2) ) }

@{ Id = 'sys-clipboard-history'; Name = 'Turn off clipboard history'; Category = 'System'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'System policy AllowClipboardHistory = 0.'
   Benefit = 'Copied text and pictures are not kept.'; Drawback = 'Win+V shows no history. Normal copy and paste keeps working.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'AllowClipboardHistory' 0) ) }

@{ Id = 'sys-error-reporting'; Name = 'Turn off Windows Error Reporting'; Category = 'System'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Policy "Disable Windows Error Reporting" (Disabled = 1).'
   Benefit = 'Crash reports are not sent to Microsoft.'; Drawback = 'Fewer details when you need to find out why a program crashes.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting' 'Disabled' 1) ) }

@{ Id = 'sys-search-web-off'; Name = 'No web results in Windows Search'; Category = 'System'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'User policy DisableSearchBoxSuggestions = 1.'
   Benefit = 'Start searches your PC only.'; Drawback = 'No web suggestions while typing.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 1) ) }

@{ Id = 'sys-reopen-apps-off'; Name = 'Do not reopen apps after a restart'; Category = 'System'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'The switch "Automatically save my restartable apps" in Settings > Accounts > Sign-in options (RestartApps = 0).'
   Benefit = 'A cleaner, shorter sign-in.'; Drawback = 'Apps you had open are not reopened.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\Windows NT\CurrentVersion\Winlogon' 'RestartApps' 0) ) }

@{ Id = 'sys-reserved-storage'; Name = 'Turn off Reserved Storage'; Category = 'System'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Set-WindowsReservedStorageState. Windows normally keeps several GB free for updates.'
   Benefit = 'Frees up to about 7 GB. Only useful on small drives.'; Drawback = 'A Windows update can fail when the drive is almost full.'; Compat = 'Windows refuses the change while an update is being installed.'
   Settings = @( (New-AmSet 'reservedstorage' 'state' 'disabled') ) }

@{ Id = 'upd-delivery-http'; Name = 'No update sharing with other PCs'; Category = 'Windows Update'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Delivery Optimization policy DODownloadMode = 0 (download from Microsoft only).'
   Benefit = 'Your PC does not upload updates to other PCs.'; Drawback = 'Homes with several PCs download each update once per PC.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DODownloadMode' 0) ) }

@{ Id = 'upd-active-hours'; Name = 'Active hours from 08:00 to 02:00'; Category = 'Windows Update'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Windows Update policies SetActiveHours = 1, ActiveHoursStart = 8, ActiveHoursEnd = 2 (18 hours is the longest range Windows allows).'
   Benefit = 'Windows does not restart for updates during these hours.'; Drawback = 'The hours can no longer be changed in Settings until you undo this.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'SetActiveHours' 1)
            (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'ActiveHoursStart' 8)
            (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'ActiveHoursEnd' 2) ) }

@{ Id = 'upd-restart-notice'; Name = 'Always tell me when a restart is needed'; Category = 'Windows Update'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'The switch "Notify me when a restart is required" in Windows Update > Advanced options.'
   Benefit = 'You can restart when it suits you.'; Drawback = 'One more notification.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings' 'RestartNotificationsAllowed2' 1) ) }

@{ Id = 'upd-no-drivers'; Name = 'No driver updates through Windows Update'; Category = 'Windows Update'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Policy "Do not include drivers with Windows Updates" (ExcludeWUDriversInQualityUpdate = 1). Security updates are not affected.'
   Benefit = 'Windows does not replace a graphics driver you installed yourself.'; Drawback = 'You must update all drivers yourself, also ones that fix security problems.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'ExcludeWUDriversInQualityUpdate' 1) ) }
