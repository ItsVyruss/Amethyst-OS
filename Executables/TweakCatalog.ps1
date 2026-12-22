# =================================================================================================
#  Amethyst tweak catalog (data only). Loaded by Tweaks.ps1.
#
#  Every tweak is one hashtable:
#    Id, Name, Category, Tier (Safe | Recommended | Advanced | Retired), Option (the
#    playbook.conf option that applies it; 'core' = always applied), Description, Benefit,
#    Drawback, Compat, Reversible (Yes | Partial | No), Restart (None | Explorer | SignOut | Reboot)
#    Optional: MinBuild, MaxBuild, DesktopOnly, Requires {scriptblock returning a skip reason or $null}
#    Retired = never applied any more, only undone where an earlier build applied it (RetiredReason).
#    Reg   = registry values (New-AmReg). Original values are recorded before the first change and
#            restored exactly by Undo (a value that did not exist is deleted again).
#    Apply / Undo / Test = scriptblocks for tweaks that are not plain registry values.
#
#  Registry paths: HKLM\... or HKCU\... (HKCU = the signed-in user; during the playbook also the
#  Default profile, so new user accounts get the same settings).
#
#  Target: Windows 11 24H2 (26100), 25H2 (26200), 26H2 (26300), 26H1 (28000). Values were checked
#  against Microsoft's Policy CSP / ADMX documentation where a policy exists. Policies that a build
#  or edition does not implement are ignored by Windows (no error, no effect).
# =================================================================================================

function New-AmReg {
    param([Parameter(Mandatory)][string]$Key, [Parameter(Mandatory)][AllowEmptyString()][string]$Name,
          $Value, [string]$Type = 'DWord', [switch]$Delete, [switch]$RequireKey, [string]$UndoDeleteKey, $Same, [switch]$SameMissing)
    # Same / SameMissing (repairs): other values, or no value at all, that mean the same to Windows. They are left alone.
    @{ Key = $Key; Name = $Name; Value = $Value; Type = $Type; Delete = [bool]$Delete
       RequireKey = [bool]$RequireKey; UndoDeleteKey = $UndoDeleteKey; Same = @($Same | Where-Object { $null -ne $_ }); SameMissing = [bool]$SameMissing }
}

$AmTweaks = @(

# ================================ SAFE (always applied: option 'core') ===========================

@{ Id = 'priv-ai-clicktodo'; Name = 'Disable Click to Do and the Settings AI agent'; Category = 'Privacy & AI'
   Tier = 'Safe'; Option = 'core'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'Sets the WindowsAI policies DisableClickToDo (device + user) and DisableSettingsAgent.'
   Benefit = 'Stops the Click to Do screen-analysis overlay and the agentic Settings search (background model hosts).'
   Drawback = 'Those AI features are unavailable. Recall is already blocked by the base playbook.'
   Compat = 'Policies exist on 24H2+ builds that ship the features (Copilot+ PCs); ignored elsewhere.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableClickToDo' 1)
            (New-AmReg 'HKCU\Software\Policies\Microsoft\Windows\WindowsAI' 'DisableClickToDo' 1)
            (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableSettingsAgent' 1) ) }

@{ Id = 'priv-notepad-ai'; Name = 'Disable AI features in Notepad'; Category = 'Privacy & AI'
   Tier = 'Safe'; Option = 'core'; Reversible = 'Yes'; Restart = 'None'
   Description = 'WindowsNotepad policy DisableAIFeatures = 1 (Rewrite / Summarize / Write).'
   Benefit = 'No cloud AI calls or Copilot sign-in prompts from Notepad.'
   Drawback = 'Notepad AI actions are hidden.'
   Compat = 'Notepad 11.2501+ (Store app). Ignored by older Notepad versions.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\WindowsNotepad' 'DisableAIFeatures' 1) ) }

@{ Id = 'priv-activity-upload'; Name = 'Do not upload activity history'; Category = 'Privacy & AI'
   Tier = 'Safe'; Option = 'core'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Policy UploadUserActivities = 0 (the base playbook already stops publishing activities).'
   Benefit = 'Completes the Timeline/activity-history opt-out.'
   Drawback = 'None on Windows 11 (Timeline UI no longer exists).'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'UploadUserActivities' 0) ) }

@{ Id = 'priv-advertising-id-policy'; Name = 'Turn off the advertising ID (policy)'; Category = 'Privacy & AI'
   Tier = 'Safe'; Option = 'core'; Reversible = 'Yes'; Restart = 'None'
   Description = 'AdvertisingInfo policy DisabledByGroupPolicy = 1, for every user (the base playbook only sets the per-user switch).'
   Benefit = 'Apps cannot read an advertising identifier; users cannot re-enable it by accident.'
   Drawback = 'None.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo' 'DisabledByGroupPolicy' 1) ) }

@{ Id = 'priv-online-speech'; Name = 'Turn off online speech recognition'; Category = 'Privacy & AI'
   Tier = 'Safe'; Option = 'core'; Reversible = 'Yes'; Restart = 'None'
   Description = 'OnlineSpeechPrivacy HasAccepted = 0 (Settings > Privacy > Speech).'
   Benefit = 'Voice input is not sent to Microsoft cloud speech services.'
   Drawback = 'Voice typing (Win+H) and online dictation stop working until re-enabled in Settings.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy' 'HasAccepted' 0) ) }

@{ Id = 'priv-cross-device'; Name = 'Disable cloud clipboard sync and phone-PC linking'; Category = 'Privacy & AI'
   Tier = 'Safe'; Option = 'core'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'Policies AllowCrossDeviceClipboard = 0 and EnableMmx = 0.'
   Benefit = 'Clipboard contents are not uploaded; no "link your phone" prompts. Local clipboard history (Win+V) still works.'
   Drawback = 'No clipboard sync across devices; Phone Link cannot be paired (its app is removed by default anyway).'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'AllowCrossDeviceClipboard' 0)
            (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableMmx' 0) ) }

@{ Id = 'priv-appcompat-tracing'; Name = 'Turn off application compatibility tracing'; Category = 'Privacy & AI'
   Tier = 'Safe'; Option = 'core'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'AppCompat policies: API sampling, application footprint, install tracing, Win32 app backup scan (DisableAPISamping is the real, misspelled, value name).'
   Benefit = 'Less background compatibility telemetry collection by the appraiser components.'
   Drawback = 'None for normal use. Program Compatibility Assistant itself is already disabled.'
   Compat = 'Windows 11 22H2+ ADMX (AppCompat.admx).'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat' 'DisableAPISamping' 1)
            (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat' 'DisableApplicationFootprint' 1)
            (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat' 'DisableInstallTracing' 1)
            (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat' 'DisableWin32AppBackup' 1) ) }

@{ Id = 'priv-diagtrack-autologger'; Name = 'Stop the telemetry ETW autologgers'; Category = 'Privacy & AI'
   Tier = 'Safe'; Option = 'core'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'AutoLogger-Diagtrack-Listener and SQMLogger Start = 0 (only if the logger keys exist).'
   Benefit = 'Two always-on kernel trace sessions (and their buffers) are no longer started at boot.'
   Drawback = 'None; DiagTrack is disabled anyway.'
   Compat = 'All supported builds; skipped if the logger is not registered.'
   Reg = @( (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\WMI\Autologger\AutoLogger-Diagtrack-Listener' 'Start' 0 -RequireKey)
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\WMI\Autologger\SQMLogger' 'Start' 0 -RequireKey) ) }

@{ Id = 'priv-license-telemetry'; Name = 'Do not send license validation telemetry'; Category = 'Privacy & AI'
   Tier = 'Safe'; Option = 'core'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Software Protection Platform policy NoGenTicket = 1 ("Turn off KMS Client Online AVS Validation").'
   Benefit = 'Stops the AVS validation ticket upload.'
   Drawback = 'None: activation and licensing are not affected.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\CurrentVersion\Software Protection Platform' 'NoGenTicket' 1) ) }

@{ Id = 'priv-msrt-reporting'; Name = 'MSRT: do not report infection information'; Category = 'Privacy & AI'
   Tier = 'Retired'; Option = 'retired'; Reversible = 'Yes'; Restart = 'None'
   RetiredReason = 'Belongs to a Windows security tool. Amethyst leaves all security components as they are.'
   Description = 'MRT policy DontReportInfectionInformation = 1.'
   Benefit = 'The monthly Malicious Software Removal Tool still runs, but does not upload a report.'
   Drawback = 'None. Defender is not affected.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\MRT' 'DontReportInfectionInformation' 1) ) }

@{ Id = 'priv-dev-telemetry'; Name = 'Opt out of PowerShell 7 and .NET CLI telemetry'; Category = 'Privacy & AI'
   Tier = 'Safe'; Option = 'core'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'Machine environment variables POWERSHELL_TELEMETRY_OPTOUT = 1 and DOTNET_CLI_TELEMETRY_OPTOUT = 1.'
   Benefit = 'Developer tools installed later do not send usage telemetry.'
   Drawback = 'None.'
   Compat = 'All builds (only matters once PowerShell 7 / .NET SDK are installed).'
   Reg = @( (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' 'POWERSHELL_TELEMETRY_OPTOUT' '1' 'String')
            (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' 'DOTNET_CLI_TELEMETRY_OPTOUT' '1' 'String') ) }

@{ Id = 'priv-search-highlights'; Name = 'Disable search highlights and cloud search'; Category = 'Privacy & AI'
   Tier = 'Safe'; Option = 'core'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'Policy EnableDynamicContentInWSB = 0; per-user: no dynamic search box, no Microsoft-account / work-account cloud results, no device search history.'
   Benefit = 'Search opens without downloading daily "highlight" content; results are local only.'
   Drawback = 'OneDrive/Outlook content no longer appears in Windows Search results.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'EnableDynamicContentInWSB' 0)
            (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsDynamicSearchBoxEnabled' 0)
            (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsAADCloudSearchEnabled' 0)
            (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsMSACloudSearchEnabled' 0)
            (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsDeviceSearchHistoryEnabled' 0) ) }

@{ Id = 'priv-settings-promos'; Name = 'Remove promotions from Settings'; Category = 'Privacy & AI'
   Tier = 'Safe'; Option = 'core'; Reversible = 'Yes'; Restart = 'None'
   Description = 'AllowOnlineTips = 0, account notifications off, "finish setting up your device" (SCOOBE) off.'
   Benefit = 'No Microsoft 365 / OneDrive / Game Pass upsell cards or online tips in Settings.'
   Drawback = 'None.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer' 'AllowOnlineTips' 0)
            (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\SystemSettings\AccountNotifications' 'EnableAccountNotifications' 0)
            (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement' 'ScoobeSystemSettingEnabled' 0) ) }

@{ Id = 'priv-spotlight-extra'; Name = 'Disable remaining Spotlight / third-party suggestions'; Category = 'Privacy & AI'
   Tier = 'Safe'; Option = 'core'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'User CloudContent policies: third-party suggestions, Spotlight welcome experience, Spotlight in Settings and notifications.'
   Benefit = 'Fewer promotional surfaces and background content downloads.'
   Drawback = 'None.'
   Compat = 'All supported builds (some values are only enforced on Enterprise/Education; harmless elsewhere).'
   Reg = @( (New-AmReg 'HKCU\Software\Policies\Microsoft\Windows\CloudContent' 'DisableThirdPartySuggestions' 1)
            (New-AmReg 'HKCU\Software\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsSpotlightWindowsWelcomeExperience' 1)
            (New-AmReg 'HKCU\Software\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsSpotlightOnActionCenter' 1)
            (New-AmReg 'HKCU\Software\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsSpotlightOnSettings' 1) ) }

@{ Id = 'priv-ink-maps'; Name = 'No Ink Workspace app suggestions, no automatic map downloads'; Category = 'Privacy & AI'
   Tier = 'Safe'; Option = 'core'; Reversible = 'Yes'; Restart = 'None'
   Description = 'AllowSuggestedAppsInWindowsInkWorkspace = 0; Maps AutoDownloadAndUpdateMapData = 0 and AllowUntriggeredNetworkTrafficOnSettingsPage = 0.'
   Benefit = 'Removes app promotion and unrequested map traffic.'
   Drawback = 'Offline maps (if ever used) are not updated automatically.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\WindowsInkWorkspace' 'AllowSuggestedAppsInWindowsInkWorkspace' 0)
            (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Maps' 'AutoDownloadAndUpdateMapData' 0)
            (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Maps' 'AllowUntriggeredNetworkTrafficOnSettingsPage' 0) ) }

@{ Id = 'update-no-auto-restart'; Name = 'No automatic restart while a user is signed in'; Category = 'Windows Update'
   Tier = 'Safe'; Option = 'core'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Windows Update policy NoAutoRebootWithLoggedOnUsers = 1.'
   Benefit = 'Updates still download and install; Windows waits for you to restart (no reboot in the middle of a game).'
   Drawback = 'Pending updates stay pending until you restart.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'NoAutoRebootWithLoggedOnUsers' 1) ) }

@{ Id = 'net-icmp-redirect'; Name = 'Ignore ICMP redirects'; Category = 'Network'
   Tier = 'Safe'; Option = 'core'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Tcpip EnableICMPRedirect = 0 (Microsoft security baseline setting).'
   Benefit = 'Routes cannot be altered by forged ICMP redirect packets.'
   Drawback = 'None on home and gaming networks.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'EnableICMPRedirect' 0) ) }

@{ Id = 'storage-last-access'; Name = 'Disable NTFS last-access timestamps'; Category = 'Storage'
   Tier = 'Retired'; Option = 'retired'; Reversible = 'Yes'; Restart = 'Reboot'
   RetiredReason = 'Windows already manages this by itself and turns the timestamps off on large volumes.'
   Description = 'NtfsDisableLastAccessUpdate = 0x80000001 (user-managed, disabled).'
   Benefit = 'Removes a metadata write on every file read (Windows already does this on most volumes > 128 GB).'
   Drawback = 'Tools that sort by "date accessed" stop updating it.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\FileSystem' 'NtfsDisableLastAccessUpdate' 0x80000001) ) }

@{ Id = 'storage-trim'; Name = 'Make sure TRIM is enabled'; Category = 'Storage'
   Tier = 'Safe'; Option = 'core'; Reversible = 'Yes'; Restart = 'None'
   Description = 'If NTFS delete notifications (TRIM) were disabled, re-enables them (fsutil DisableDeleteNotify 0).'
   Benefit = 'Keeps SSD write performance from degrading.'
   Drawback = 'None.'
   Compat = 'All supported builds.'
   Test  = { $o = & fsutil.exe behavior query DisableDeleteNotify NTFS 2>$null; if ($LASTEXITCODE -ne 0) { return $null }; return ([string]$o -match '=\s*0') }
   Apply = {
       $o = [string](& fsutil.exe behavior query DisableDeleteNotify NTFS 2>$null)
       if ($o -match '=\s*(\d)' -and -not (Get-AmState 'storage-trim')) { Save-AmState 'storage-trim' @{ Original = [int]$Matches[1] } }
       & fsutil.exe behavior set DisableDeleteNotify NTFS 0 | Out-Null
       if ($LASTEXITCODE -ne 0) { throw "fsutil exit code $LASTEXITCODE" }
       'TRIM enabled for NTFS'
   }
   Undo  = {
       $s = Get-AmState 'storage-trim'
       if (-not $s) { return 'SKIP: no original value recorded' }
       & fsutil.exe behavior set DisableDeleteNotify NTFS $s.Original | Out-Null
       Clear-AmState 'storage-trim'
       "DisableDeleteNotify restored to $($s.Original)"
   } }

@{ Id = 'ui-taskbar-endtask'; Name = 'Add "End task" to the taskbar right-click menu'; Category = 'Interface'
   Tier = 'Safe'; Option = 'core'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'TaskbarDeveloperSettings TaskbarEndTask = 1.'
   Benefit = 'Kill a hung app or game without opening Task Manager.'
   Drawback = 'None.'
   Compat = 'Windows 11 23H2+ (22631) and all supported builds.'
   MinBuild = 22631
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings' 'TaskbarEndTask' 1) ) }

# ================================ RECOMMENDED: Start menu ('clean-start') ========================

@{ Id = 'start-no-recommendations'; Name = 'Remove recommendations, recent and most-used items from Start'; Category = 'Start Menu'
   Tier = 'Recommended'; Option = 'clean-start'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'No recently opened files, recently added apps, most-used apps or recommended websites in Start (Start_TrackDocs/Start_TrackProgs = 0 and the matching Explorer policies). HideRecommendedSection is also set; Windows only honours it on Education/SE editions (see the Experimental option for other editions).'
   Benefit = 'An empty, static Start menu; no file-history tracking.'
   Drawback = 'Recent files also disappear from app jump lists and the Start "Recommended" area.'
   Compat = 'All supported builds. ShowOrHideMostUsedApps needs 22621+.'
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_TrackDocs' 0)
            (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_TrackProgs' 0)
            (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer' 'HideRecentlyAddedApps' 1)
            (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer' 'ShowOrHideMostUsedApps' 2)
            (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer' 'HideRecommendedPersonalizedSites' 1)
            (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer' 'HideRecommendedSection' 1) ) }

@{ Id = 'start-unpin-all'; Name = 'Unpin every app from Start (current user)'; Category = 'Start Menu'
   Tier = 'Recommended'; Option = 'clean-start'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Backs up the Start layout (start2.bin) and runs "Unpin from Start" on every pinned app. Apps are NOT uninstalled; they stay in All apps and Search.'
   Benefit = 'Empty pinned area.'
   Drawback = 'Promotional placeholder pins for apps that are not installed cannot be unpinned by a script (Windows blocks it); right-click > Unpin those once. Uses the English verb name: on other UI languages the step is reported as skipped.'
   Compat = 'All supported builds. Runs for the user who applies the playbook; new users get the Windows default layout minus the removed apps.'
   Test  = { $null }
   Apply = {
       $ls = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy\LocalState'
       $bk = Get-AmStateDir 'start-unpin-all'
       if ((Test-Path $ls) -and -not (Test-Path (Join-Path $bk 'start2.bin'))) {
           Get-ChildItem -LiteralPath $ls -Filter 'start*.bin' -File -ErrorAction SilentlyContinue | Copy-Item -Destination $bk -Force
       }
       $verbs = @('Unpin from Start')
       $sh = New-Object -ComObject Shell.Application
       $apps = $sh.NameSpace('shell:::{4234d49b-0245-4df3-b780-3893943456e1}')
       if (-not $apps) { throw 'Apps folder (shell:AppsFolder) not available' }
       $n = 0
       foreach ($item in @($apps.Items())) {
           foreach ($v in @($item.Verbs())) {
               if ((($v.Name) -replace '&', '') -in $verbs) { try { $v.DoIt(); $n++ } catch { } }
           }
       }
       if ($n -eq 0 -and (Get-UICulture).Name -notlike 'en-*') { return "SKIP: Windows UI language is $((Get-UICulture).Name); unpin apps manually (right-click > Unpin from Start)" }
       "unpinned $n app(s); layout backup in $bk"
   }
   Undo  = {
       $ls = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy\LocalState'
       $bk = Get-AmStateDir 'start-unpin-all'
       if (-not (Test-Path (Join-Path $bk 'start2.bin'))) { return 'SKIP: no Start layout backup found' }
       Stop-Process -Name StartMenuExperienceHost -Force -ErrorAction SilentlyContinue
       Start-Sleep -Milliseconds 500
       Copy-Item -Path (Join-Path $bk 'start*.bin') -Destination $ls -Force
       Stop-Process -Name StartMenuExperienceHost -Force -ErrorAction SilentlyContinue
       'Start layout restored (sign out and back in if pins do not appear)'
   } }

@{ Id = 'start-shortcut-cleanup'; Name = 'Move broken and bundled shortcuts out of Start'; Category = 'Start Menu'
   Tier = 'Recommended'; Option = 'clean-start'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Moves (never deletes) Start menu shortcuts whose target on the system drive no longer exists (left over after Edge/OneDrive removal) plus OneDrive / Edge / Teams shortcuts, for the current user and All Users, into C:\AmethystBackup.'
   Benefit = 'No dead entries in All apps.'
   Drawback = 'None: only shortcuts that point to missing programs or to removed bundled apps are moved.'
   Compat = 'All supported builds.'
   Test  = { $null }
   Apply = {
       $junk = @('OneDrive.lnk', 'Microsoft Edge.lnk', 'Microsoft Teams.lnk', 'Microsoft Teams (work or school).lnk')
       Move-AmShortcuts -Id 'start-shortcut-cleanup' -Filter {
           param($file, $target)
           if ($junk -contains $file.Name) { return 'bundled app shortcut' }
           if ($target -and $target.StartsWith($env:SystemDrive, [StringComparison]::OrdinalIgnoreCase) -and -not (Test-Path -LiteralPath $target)) { return "target missing: $target" }
           return $null
       }
   }
   Undo  = { Restore-AmShortcuts -Id 'start-shortcut-cleanup' } }

# ================================ RECOMMENDED: interface ('minimal-ui') ==========================

@{ Id = 'ui-visual-effects'; Name = 'Visual effects: best performance (keep font smoothing and thumbnails)'; Category = 'Interface'
   Tier = 'Recommended'; Option = 'minimal-ui'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'Custom visual-effects profile: no window/menu/taskbar animations, no fades, no list shadows, no Aero Peek. Font smoothing (ClearType) and thumbnails are kept.'
   Benefit = 'Snappier window and menu response, fewer DWM redraws.'
   Drawback = 'Windows look flatter; open/minimize happen instantly without animation.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' 'VisualFXSetting' 3)
            (New-AmReg 'HKCU\Control Panel\Desktop' 'UserPreferencesMask' ([byte[]](0x90, 0x12, 0x03, 0x80, 0x10, 0x00, 0x00, 0x00)) 'Binary')
            (New-AmReg 'HKCU\Control Panel\Desktop\WindowMetrics' 'MinAnimate' '0' 'String')
            (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarAnimations' 0)
            (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ListviewShadow' 0)
            (New-AmReg 'HKCU\Software\Microsoft\Windows\DWM' 'EnableAeroPeek' 0) ) }

@{ Id = 'ui-menu-delay'; Name = 'Faster menus'; Category = 'Interface'
   Tier = 'Recommended'; Option = 'minimal-ui'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'MenuShowDelay 400 -> 100 ms (cascading menus open sooner).'
   Benefit = 'More responsive classic menus.'
   Drawback = 'Sub-menus open as soon as the mouse passes over them.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Control Panel\Desktop' 'MenuShowDelay' '100' 'String') ) }

@{ Id = 'ui-no-shake'; Name = 'Disable title-bar shake to minimize'; Category = 'Interface'
   Tier = 'Recommended'; Option = 'minimal-ui'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'DisallowShaking = 1.'
   Benefit = 'No accidental minimizing of all windows while dragging.'
   Drawback = 'None.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'DisallowShaking' 1) ) }

@{ Id = 'ui-logon-plain'; Name = 'Plain sign-in screen background'; Category = 'Interface'
   Tier = 'Recommended'; Option = 'minimal-ui'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Policy DisableAcrylicBackgroundOnLogon = 1 (no blur on the sign-in screen).'
   Benefit = 'Slightly faster, cleaner sign-in screen.'
   Drawback = 'Cosmetic only.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'DisableAcrylicBackgroundOnLogon' 1) ) }

# ================================ RECOMMENDED: Explorer ('explorer-cleanup') =====================

@{ Id = 'exp-classic-context-menu'; Name = 'Full (classic) right-click menu'; Category = 'Explorer'
   Tier = 'Recommended'; Option = 'explorer-cleanup'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'Opens the full context menu directly instead of the Windows 11 "Show more options" menu.'
   Benefit = 'One click instead of two; the modern menu host is not loaded.'
   Drawback = 'Classic look; some app extensions that only register for the new menu appear under their classic entry instead.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32' '' '' 'String' -UndoDeleteKey 'HKCU\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}') ) }

@{ Id = 'exp-context-menu-entries'; Name = 'Remove unneeded context menu entries'; Category = 'Explorer'
   Tier = 'Recommended'; Option = 'explorer-cleanup'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'Blocks (does not delete) these shell extensions: Share, Give access to, Include in library, Cast to device, Troubleshoot compatibility, Ask Copilot.'
   Benefit = 'Shorter menus that open faster (fewer handlers loaded).'
   Drawback = 'Those entries disappear.'
   Compat = 'All supported builds. Unknown/absent extensions are simply not loaded.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked' '{e2bf9676-5f8f-435c-97eb-11607a5bedf7}' '' 'String')
            (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked' '{f81e9010-6ea4-11ce-a7ff-00aa003ca9f6}' '' 'String')
            (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked' '{3dad6c5d-2167-4cae-9914-f99e41c12cfa}' '' 'String')
            (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked' '{7AD84985-87B4-4a16-BE58-8B72A5B390F7}' '' 'String')
            (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked' '{1d27f844-3a1f-4410-85ac-14651078412d}' '' 'String')
            (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked' '{CB3B0003-8088-4EDE-8769-8B354AB2FF8C}' '' 'String') ) }

@{ Id = 'exp-hide-add-to-favorites'; Name = 'Hide "Add to Favorites" from the file context menu'; Category = 'Explorer'
   Tier = 'Recommended'; Option = 'explorer-cleanup'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'Marks the pintohomefile verb ProgrammaticAccessOnly.'
   Benefit = 'One fewer entry on every file.'
   Drawback = 'Pin files to Home is not offered in the menu.'
   Compat = '22H2+; skipped if the verb is not registered.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Classes\*\shell\pintohomefile' 'ProgrammaticAccessOnly' '' 'String' -RequireKey) ) }

@{ Id = 'exp-hide-home'; Name = 'Remove Home from the Explorer navigation pane'; Category = 'Explorer'
   Tier = 'Recommended'; Option = 'explorer-cleanup'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'Unpins the Home namespace from the tree (Explorer already opens to This PC).'
   Benefit = 'Simpler navigation pane; no recent-file/cloud feed loaded on open.'
   Drawback = 'Home is still reachable by typing "Home" in the address bar.'
   Compat = 'Windows 11 22H2+.'
   Reg = @( (New-AmReg 'HKCU\Software\Classes\CLSID\{f874310e-b6b7-47dc-bc84-b9e6b38f5903}' 'System.IsPinnedToNameSpaceTree' 0 -UndoDeleteKey 'HKCU\Software\Classes\CLSID\{f874310e-b6b7-47dc-bc84-b9e6b38f5903}') ) }

@{ Id = 'exp-quick-access-private'; Name = 'Quick access: no recent or frequent files, no cloud files'; Category = 'Explorer'
   Tier = 'Recommended'; Option = 'explorer-cleanup'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'ShowRecent = 0, ShowFrequent = 0, ShowCloudFilesInQuickAccess = 0.'
   Benefit = 'Explorer opens without building recent/frequent lists or querying cloud files.'
   Drawback = 'Recent files are not listed in Quick access.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer' 'ShowRecent' 0)
            (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer' 'ShowFrequent' 0)
            (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer' 'ShowCloudFilesInQuickAccess' 0) ) }

@{ Id = 'exp-compact-view'; Name = 'Compact Explorer view'; Category = 'Explorer'
   Tier = 'Recommended'; Option = 'explorer-cleanup'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'UseCompactMode = 1 (less padding between items).'
   Benefit = 'More files visible, denser minimal look.'
   Drawback = 'Smaller touch targets.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'UseCompactMode' 1) ) }

# ================================ RECOMMENDED: gaming & input ('gaming-input') ===================

@{ Id = 'game-hags'; Name = 'Hardware-accelerated GPU scheduling'; Category = 'Gaming'
   Tier = 'Recommended'; Option = 'gaming-input'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'GraphicsDrivers HwSchMode = 2. Windows only uses it when the GPU and driver support it (WDDM 2.7+); otherwise it is ignored.'
   Benefit = 'Lower CPU overhead and latency for GPU work; required for DLSS Frame Generation.'
   Drawback = 'Rare driver-specific stutter on old GPUs; revert if you see it.'
   Compat = 'All supported builds; needs a supporting GPU driver. No effect in most VMs.'
   Reg = @( (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' 2) ) }

@{ Id = 'game-windowed-optimizations'; Name = 'Optimizations for windowed games'; Category = 'Gaming'
   Tier = 'Recommended'; Option = 'gaming-input'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Adds SwapEffectUpgradeEnable=1 to DirectXUserGlobalSettings (Settings > Display > Graphics), keeping any other value already in that string.'
   Benefit = 'DX10/11 games in windowed/borderless mode use the flip model: lower latency, VRR and Auto HDR support.'
   Drawback = 'Very rare compatibility issues with old overlay tools.'
   Compat = 'Windows 11 all supported builds.'
   Test  = { $c = Read-AmRegValue (Get-AmRoot 'HKCU') 'Software\Microsoft\DirectX\UserGpuPreferences' 'DirectXUserGlobalSettings'
             return ($c.Exists -and ([string]$c.Value -match '(^|;)SwapEffectUpgradeEnable=1;')) }
   Apply = {
       $root = Get-AmRoot 'HKCU'; $sub = 'Software\Microsoft\DirectX\UserGpuPreferences'; $name = 'DirectXUserGlobalSettings'
       $c = Read-AmRegValue $root $sub $name
       $s = if ($c.Exists) { [string]$c.Value } else { '' }
       if (-not (Get-AmState 'game-windowed-optimizations')) { Save-AmState 'game-windowed-optimizations' @{ Existed = [bool]$c.Exists; Value = $s } }
       $parts = @($s -split ';' | Where-Object { $_ -and $_ -notlike 'SwapEffectUpgradeEnable=*' }) + 'SwapEffectUpgradeEnable=1'
       Write-AmRegValue $root $sub $name 'String' ((($parts -join ';')) + ';')
       'SwapEffectUpgradeEnable=1 set'
   }
   Undo  = {
       $s = Get-AmState 'game-windowed-optimizations'
       if (-not $s) { return 'SKIP: no original value recorded' }
       $root = Get-AmRoot 'HKCU'; $sub = 'Software\Microsoft\DirectX\UserGpuPreferences'
       # Only this one entry goes back: VRR and Auto HDR live in the same text value.
       $old = [string](@([string]$s.Value -split ';' | Where-Object { $_ -like 'SwapEffectUpgradeEnable=*' }) | Select-Object -First 1)
       $c = Read-AmRegValue $root $sub 'DirectXUserGlobalSettings'
       $parts = @(@([string]$c.Value -split ';' | Where-Object { $_ -and $_ -notlike 'SwapEffectUpgradeEnable=*' }) + $old | Where-Object { $_ })
       if ($parts.Count) { Write-AmRegValue $root $sub 'DirectXUserGlobalSettings' 'String' (($parts -join ';') + ';') } else { Remove-AmRegValue $root $sub 'DirectXUserGlobalSettings' }
       Clear-AmState 'game-windowed-optimizations'
       'DirectXUserGlobalSettings restored'
   } }

@{ Id = 'game-mouse-acceleration-off'; Name = 'Disable mouse acceleration (Enhance pointer precision)'; Category = 'Gaming'
   Tier = 'Recommended'; Option = 'gaming-input'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'MouseSpeed = 0, MouseThreshold1 = 0, MouseThreshold2 = 0 (1:1 pointer movement).'
   Benefit = 'Consistent aim: the same hand movement always moves the cursor the same distance.'
   Drawback = 'Some users prefer acceleration on high-resolution desktops; re-enable in Mouse settings.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Control Panel\Mouse' 'MouseSpeed' '0' 'String')
            (New-AmReg 'HKCU\Control Panel\Mouse' 'MouseThreshold1' '0' 'String')
            (New-AmReg 'HKCU\Control Panel\Mouse' 'MouseThreshold2' '0' 'String') ) }

@{ Id = 'game-accessibility-hotkeys'; Name = 'Disable Sticky/Filter/Toggle Keys shortcuts'; Category = 'Gaming'
   Tier = 'Recommended'; Option = 'gaming-input'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'Turns off the keyboard SHORTCUTS (Shift x5, hold right Shift 8 s, hold Num Lock 5 s). The features themselves remain available in Settings > Accessibility.'
   Benefit = 'No accessibility pop-ups stealing focus from a game.'
   Drawback = 'Users who rely on those shortcuts must enable the features from Settings.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Control Panel\Accessibility\StickyKeys' 'Flags' '506' 'String')
            (New-AmReg 'HKCU\Control Panel\Accessibility\Keyboard Response' 'Flags' '122' 'String')
            (New-AmReg 'HKCU\Control Panel\Accessibility\ToggleKeys' 'Flags' '58' 'String') ) }

@{ Id = 'game-mmcss-responsiveness'; Name = 'Multimedia scheduler: reserve 10% instead of 20% for background'; Category = 'Gaming'
   Tier = 'Retired'; Option = 'retired'; Reversible = 'Yes'; Restart = 'Reboot'
   RetiredReason = 'Only affects threads registered with the multimedia scheduler (mostly audio), not game rendering; no measured gain.'
   Description = 'SystemProfile SystemResponsiveness = 10 (Microsoft default 20).'
   Benefit = 'MMCSS-registered audio/game threads may use more CPU time when the CPU is saturated.'
   Drawback = 'Background tasks get less CPU under full load. Small effect; no effect on idle RAM.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'SystemResponsiveness' 10) ) }

@{ Id = 'game-gamebar-tips'; Name = 'No Game Bar startup tips'; Category = 'Gaming'
   Tier = 'Recommended'; Option = 'gaming-input'; Reversible = 'Yes'; Restart = 'None'
   Description = 'GameBar ShowStartupPanel = 0.'
   Benefit = 'No tip panel when a game starts. Game Bar (Win+G) itself keeps working.'
   Drawback = 'None.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\GameBar' 'ShowStartupPanel' 0) ) }

# ================================ RECOMMENDED: startup ('startup-cleanup') =======================

@{ Id = 'startup-junk-entries'; Name = 'Disable bundled Microsoft startup entries'; Category = 'Startup'
   Tier = 'Recommended'; Option = 'startup-cleanup'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'Disables (Task Manager > Startup style, via StartupApproved) Run entries for Edge auto-launch, OneDrive and classic Teams. Entries are not deleted.'
   Benefit = 'Fewer processes started at sign-in.'
   Drawback = 'Those apps no longer start with Windows (re-enable in Task Manager > Startup apps).'
   Compat = 'All supported builds.'
   Test  = { $null }
   Apply = {
       $patterns = '^MicrosoftEdgeAutoLaunch', '^OneDrive', '^com\.squirrel\.Teams', '^Teams$', '^MicrosoftTeams'
       $done = 0
       foreach ($hive in 'HKCU', 'HKLM') {
           $run = Read-AmRunEntries $hive
           foreach ($name in $run) {
               if (-not ($patterns | Where-Object { $name -match $_ })) { continue }
               if (Set-AmStartupApproved -Hive $hive -Name $name -Enabled:$false -Id 'startup-junk-entries') { $done++ }
           }
       }
       "disabled $done startup entr$(if ($done -eq 1) { 'y' } else { 'ies' })"
   }
   Undo  = { Restore-AmStartupApproved -Id 'startup-junk-entries' } }

@{ Id = 'startup-no-delay'; Name = 'Start startup apps without the built-in delay'; Category = 'Startup'
   Tier = 'Recommended'; Option = 'startup-cleanup'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'Explorer Serialize StartupDelayInMSec = 0.'
   Benefit = 'The desktop is usable sooner when only a few startup apps remain.'
   Drawback = 'With many startup apps, sign-in can feel busier for a few seconds.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize' 'StartupDelayInMSec' 0) ) }

@{ Id = 'startup-no-arso'; Name = 'Do not auto sign-in to finish updates'; Category = 'Startup'
   Tier = 'Recommended'; Option = 'startup-cleanup'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Policy DisableAutomaticRestartSignOn = 1 ("Use my sign-in info to finish setting up after an update" off).'
   Benefit = 'Windows does not sign you in and lock the session by itself after update restarts.'
   Drawback = 'After an update restart you sign in yourself (normal behaviour).'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'DisableAutomaticRestartSignOn' 1) ) }

# ================================ RECOMMENDED: one-time maintenance ('maintenance-cleanup') ======

@{ Id = 'maint-temp-files'; Name = 'Clean temporary files'; Category = 'Storage & Maintenance'
   Tier = 'Recommended'; Option = 'maintenance-cleanup'; Reversible = 'No'; Restart = 'None'
   Description = 'Deletes files older than 24 hours from the user TEMP folder, C:\Windows\Temp and the (disabled) Windows Error Reporting queue. Files in use are skipped.'
   Benefit = 'Frees disk space.'
   Drawback = 'One-time action, cannot be undone (temporary files only).'
   Compat = 'All supported builds.'
   Test  = { $null }
   Apply = {
       $limit = (Get-Date).AddHours(-24); $bytes = 0; $n = 0
       $dirs = @($env:TEMP, (Join-Path $env:SystemRoot 'Temp'), (Join-Path $env:ProgramData 'Microsoft\Windows\WER\ReportQueue'), (Join-Path $env:ProgramData 'Microsoft\Windows\WER\ReportArchive'))
       foreach ($d in $dirs | Select-Object -Unique) {
           if (-not $d -or -not (Test-Path -LiteralPath $d)) { continue }
           Get-ChildItem -LiteralPath $d -Recurse -Force -File -ErrorAction SilentlyContinue |
               Where-Object { $_.LastWriteTime -lt $limit -and $_.FullName -notmatch '\\(AME|Amethyst)' } |
               ForEach-Object { try { $len = $_.Length; Remove-Item -LiteralPath $_.FullName -Force -ErrorAction Stop; $bytes += $len; $n++ } catch { } }
       }
       '{0} file(s), {1:N0} MB removed' -f $n, ($bytes / 1MB)
   } }

@{ Id = 'maint-component-cleanup'; Name = 'Component store cleanup (DISM StartComponentCleanup)'; Category = 'Storage & Maintenance'
   Tier = 'Recommended'; Option = 'maintenance-cleanup'; Reversible = 'No'; Restart = 'None'
   Description = 'Removes superseded component versions from WinSxS. /ResetBase is NOT used, so installed updates can still be uninstalled.'
   Benefit = 'Frees typically 0.5-3 GB; same operation Windows runs during maintenance.'
   Drawback = 'Takes several minutes. Superseded component versions cannot be restored.'
   Compat = 'All supported builds (supported servicing operation).'
   Test  = { $null }
   Apply = {
       $out = & dism.exe /English /Online /Cleanup-Image /StartComponentCleanup /NoRestart 2>&1
       if ($LASTEXITCODE -notin 0, 3010) { throw "DISM exit code $LASTEXITCODE : $((@($out) | Select-Object -Last 3) -join ' ')" }
       'component store cleaned'
   } }

@{ Id = 'maint-do-cache'; Name = 'Clear the Delivery Optimization cache'; Category = 'Storage & Maintenance'
   Tier = 'Recommended'; Option = 'maintenance-cleanup'; Reversible = 'No'; Restart = 'None'
   Description = 'Delete-DeliveryOptimizationCache (peer-to-peer upload is already off: HTTP-only mode).'
   Benefit = 'Frees the update download cache.'
   Drawback = 'None (cache is rebuilt on demand).'
   Compat = 'All supported builds.'
   Test  = { $null }
   Apply = {
       if (-not (Get-Command Delete-DeliveryOptimizationCache -ErrorAction SilentlyContinue)) { return 'SKIP: DeliveryOptimization module not available' }
       Delete-DeliveryOptimizationCache -Force -ErrorAction Stop | Out-Null
       'cache cleared'
   } }

# ================================ RECOMMENDED: fast startup ('fast-startup-off') ==================

@{ Id = 'power-fast-startup-off'; Name = 'Disable Fast Startup'; Category = 'CPU & Power'
   Tier = 'Recommended'; Option = 'fast-startup-off'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'HiberbootEnabled = 0: Shut down performs a full shutdown instead of hibernating the kernel.'
   Benefit = 'Clean driver/kernel state at every boot, updates and driver changes apply reliably, dual-boot safe.'
   Drawback = 'Cold boot is a few seconds slower. RAM use is unchanged.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled' 0) ) }

# ================================ RECOMMENDED: Brave debloat (applied when Brave is chosen) ========
# Policy names/values verified against brave-core components/policy/resources/templates/
# policy_definitions/BraveSoftware/*.yaml; Brave reads HKLM\SOFTWARE\Policies\BraveSoftware\Brave
# (chromium_src/chrome/install_static/user_data_dir.cc). Policies a Brave version does not know yet
# are ignored by it. brave://policy shows what is active. Sync, Shields and extensions are untouched.

@{ Id = 'brave-debloat'; Name = 'Debloat Brave (Rewards, Wallet, VPN, Leo AI, News, Talk, telemetry)'; Category = 'Apps'
   Tier = 'Recommended'; Option = 'brave-browser'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Brave enterprise policies: disables Rewards/ads, Wallet, VPN, Leo AI chat and local AI, Brave News, Talk, Playlist, Tor windows, Wayback Machine prompts, Email Aliases, P3A analytics, the daily usage ping, Web Discovery, Chromium metrics, and background mode; turns Memory Saver on. Restart Brave to apply.'
   Benefit = 'No crypto/ads/VPN/AI components or their UI, no telemetry pings, no Brave process left running after the last window closes, inactive tabs are discarded to save RAM.'
   Drawback = 'Those features are locked off (brave://policy shows "managed by your organization"). Private windows with Tor are unavailable. Undo restores user control.'
   Compat = 'Brave 105+ (each policy is ignored by Brave versions that predate it: Local AI 149+, Email Aliases 147+). Any Windows build.'
   Reg = @( foreach ($p in 'BraveRewardsDisabled', 'BraveWalletDisabled', 'BraveVPNDisabled', 'BraveNewsDisabled', 'BraveTalkDisabled', 'TorDisabled') {
                New-AmReg 'HKLM\SOFTWARE\Policies\BraveSoftware\Brave' $p 1 }
            foreach ($p in 'BraveAIChatEnabled', 'BraveLocalAIEnabled', 'BravePlaylistEnabled', 'BraveWaybackMachineEnabled', 'EmailAliasesEnabled', 'BraveP3AEnabled', 'BraveStatsPingEnabled', 'BraveWebDiscoveryEnabled', 'MetricsReportingEnabled', 'BackgroundModeEnabled') {
                New-AmReg 'HKLM\SOFTWARE\Policies\BraveSoftware\Brave' $p 0 }
            (New-AmReg 'HKLM\SOFTWARE\Policies\BraveSoftware\Brave' 'HighEfficiencyModeEnabled' 1) ) }

@{ Id = 'brave-vpn-services'; Name = 'Disable the Brave VPN services'; Category = 'Apps'
   Tier = 'Recommended'; Option = 'brave-browser'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Sets BraveVpnService and BraveVpnWireguardService (installed with Brave, used only by Brave VPN) to Disabled. The original start type is recorded. Brave Update and the elevation service are NOT touched, so Brave keeps updating.'
   Benefit = 'Two fewer services registered for a feature the debloat policy turns off.'
   Drawback = 'Brave VPN cannot connect until undone.'
   Compat = 'Skipped when Brave (or its VPN services) is not installed.'
   Requires = { if (-not (Get-Service -Name 'BraveVpnService', 'BraveVpnWireguardService' -ErrorAction SilentlyContinue)) { 'Brave VPN services are not installed' } }
   Test  = {
       $s = @(Get-Service -Name 'BraveVpnService', 'BraveVpnWireguardService' -ErrorAction SilentlyContinue)
       if (-not $s.Count) { return $null }
       return (@($s | Where-Object { $_.StartType -ne 'Disabled' }).Count -eq 0)
   }
   Apply = {
       $prev = Get-AmState 'brave-vpn-services'; $orig = @{}
       if ($prev) { $prev.Original.PSObject.Properties | ForEach-Object { $orig[$_.Name] = $_.Value } }
       $done = @()
       foreach ($n in 'BraveVpnService', 'BraveVpnWireguardService') {
           $c = Read-AmRegValue (Get-AmRoot 'HKLM') "SYSTEM\CurrentControlSet\Services\$n" 'Start'
           if (-not $c.Exists) { continue }
           if (-not $orig.ContainsKey($n)) { $orig[$n] = [int]$c.Value }
           Stop-Service -Name $n -Force -ErrorAction SilentlyContinue
           Write-AmRegValue (Get-AmRoot 'HKLM') "SYSTEM\CurrentControlSet\Services\$n" 'Start' 'DWord' 4
           $done += $n
       }
       Save-AmState 'brave-vpn-services' @{ Original = $orig }
       "disabled: $($done -join ', ')"
   }
   Undo  = {
       $s = Get-AmState 'brave-vpn-services'
       if (-not $s) { return 'SKIP: no original start types recorded' }
       foreach ($p in $s.Original.PSObject.Properties) {
           Write-AmRegValue (Get-AmRoot 'HKLM') "SYSTEM\CurrentControlSet\Services\$($p.Name)" 'Start' 'DWord' ([int]$p.Value)
       }
       Clear-AmState 'brave-vpn-services'
       'Brave VPN service start types restored'
   } }

# ================================ ADVANCED (unchecked by default) =================================

@{ Id = 'adv-app-permissions'; Name = 'Deny apps access to personal data'; Category = 'Privacy & AI'
   Tier = 'Advanced'; Option = 'advanced-privacy'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'AppPrivacy policies (force deny): account info, contacts, calendar, call history, email, messaging, phone calls, tasks, diagnostic info of other apps, motion, trusted devices, unpaired device sync. Camera, microphone, location and radios are NOT changed.'
   Benefit = 'Store apps cannot read personal data or run those background brokers.'
   Drawback = 'Mail/Calendar/People-style apps and some UWP apps lose those features; the toggles are locked in Settings.'
   Compat = 'All supported builds.'
   Reg = @( foreach ($p in 'LetAppsAccessAccountInfo', 'LetAppsAccessContacts', 'LetAppsAccessCalendar', 'LetAppsAccessCallHistory', 'LetAppsAccessEmail', 'LetAppsAccessMessaging', 'LetAppsAccessPhone', 'LetAppsAccessTasks', 'LetAppsGetDiagnosticInfo', 'LetAppsAccessMotion', 'LetAppsAccessTrustedDevices', 'LetAppsSyncWithDevices') {
                New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' $p 2 } ) }

@{ Id = 'adv-settings-sync-off'; Name = 'Turn off settings sync ("Remember my preferences")'; Category = 'Privacy & AI'
   Tier = 'Advanced'; Option = 'advanced-privacy'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'SettingSync policies DisableSettingSync = 2 and DisableSettingSyncUserOverride = 1.'
   Benefit = 'Theme, language, passwords and other preferences are not uploaded to the Microsoft account.'
   Drawback = 'Preferences do not follow you to another PC.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\SettingSync' 'DisableSettingSync' 2)
            (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\SettingSync' 'DisableSettingSyncUserOverride' 1) ) }

@{ Id = 'adv-location-off'; Name = 'Turn off location for the whole device'; Category = 'Privacy & AI'
   Tier = 'Advanced'; Option = 'advanced-privacy'; Reversible = 'Yes'; Restart = 'None'
   Description = 'CapabilityAccessManager location consent = Deny (Settings > Privacy > Location off). The Geolocation service is already disabled.'
   Benefit = 'No app can request location.'
   Drawback = 'Automatic time zone, weather and Find my device location stop working.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location' 'Value' 'Deny' 'String') ) }

@{ Id = 'adv-hibernate-off'; Name = 'Disable hibernation (removes hiberfil.sys)'; Category = 'CPU & Power'
   Tier = 'Advanced'; Option = 'advanced-system'; Reversible = 'Yes'; Restart = 'None'; DesktopOnly = $true
   Description = 'powercfg /hibernate off. Also turns off Fast Startup.'
   Benefit = 'Frees disk space equal to ~40% of RAM.'
   Drawback = 'No hibernate; on a laptop the critical-battery action could not hibernate (skipped automatically when a battery is detected).'
   Compat = 'All supported builds; desktops only.'
   Test  = { $c = Read-AmRegValue (Get-AmRoot 'HKLM') 'SYSTEM\CurrentControlSet\Control\Power' 'HibernateEnabled'; if (-not $c.Exists) { return $null }; return ([int]$c.Value -eq 0) }
   Apply = {
       $c = Read-AmRegValue (Get-AmRoot 'HKLM') 'SYSTEM\CurrentControlSet\Control\Power' 'HibernateEnabled'
       if (-not (Get-AmState 'adv-hibernate-off')) { Save-AmState 'adv-hibernate-off' @{ WasEnabled = ($c.Exists -and [int]$c.Value -ne 0) } }
       & powercfg.exe /hibernate off
       if ($LASTEXITCODE -ne 0) { throw "powercfg exit code $LASTEXITCODE" }
       'hibernation off'
   }
   Undo  = {
       $s = Get-AmState 'adv-hibernate-off'
       if (-not $s) { return 'SKIP: no original state recorded' }
       if ($s.WasEnabled) { & powercfg.exe /hibernate on; if ($LASTEXITCODE -ne 0) { throw "powercfg exit code $LASTEXITCODE" } }
       Clear-AmState 'adv-hibernate-off'
       "hibernation restored (was enabled: $($s.WasEnabled))"
   } }

@{ Id = 'adv-power-throttling-off'; Name = 'Disable background power throttling'; Category = 'CPU & Power'
   Tier = 'Retired'; Option = 'retired'; Reversible = 'Yes'; Restart = 'Reboot'; DesktopOnly = $true
   RetiredReason = 'Works against the Windows scheduler (background work competes with the game). Per app: powercfg /powerthrottling disable /path <exe>.'
   Description = 'PowerThrottling PowerThrottlingOff = 1: background processes are no longer forced onto efficiency cores / low clocks (EcoQoS).'
   Benefit = 'Background tools (recording, voice chat, launchers) are not slowed down on hybrid CPUs.'
   Drawback = 'Higher power use and heat; desktops only (skipped when a battery is detected).'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' 'PowerThrottlingOff' 1) ) }

@{ Id = 'adv-8dot3-off'; Name = 'Stop creating 8.3 short file names'; Category = 'Storage'
   Tier = 'Retired'; Option = 'retired'; Reversible = 'Yes'; Restart = 'Reboot'
   RetiredReason = 'Only noticeable in folders with a very large number of files; can break old installers.'
   Description = 'NtfsDisable8dot3NameCreation = 1 (default 2 = per volume). Existing short names are kept.'
   Benefit = 'Faster file creation in large folders.'
   Drawback = 'Very old 16-bit era installers or scripts that rely on PROGRA~1 style names for NEW files may fail.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\FileSystem' 'NtfsDisable8dot3NameCreation' 1) ) }

@{ Id = 'adv-start-accessibility-shortcuts'; Name = 'Move Accessibility shortcuts out of Start'; Category = 'Start Menu'
   Tier = 'Advanced'; Option = 'advanced-system'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Moves the Start menu "Accessibility" folder shortcuts (Magnifier, Narrator, On-Screen Keyboard, ...) to C:\AmethystBackup. The tools are not removed.'
   Benefit = 'Shorter All apps list.'
   Drawback = 'Launch those tools from Settings > Accessibility, Win+Ctrl+Enter (Narrator) or Win+Plus (Magnifier) instead.'
   Compat = 'All supported builds.'
   Test  = { $null }
   Apply = {
       Move-AmShortcuts -Id 'adv-start-accessibility-shortcuts' -Filter {
           param($file, $target)
           if ($file.DirectoryName -match '\\Programs\\Accessibility$') { return 'accessibility shortcut' }
           return $null
       }
   }
   Undo  = { Restore-AmShortcuts -Id 'adv-start-accessibility-shortcuts' } }

# ================================ v1.0.8 EXTRAS (formerly the add-on profiles) =====================
# Classification of every tweak: docs/TWEAK-REFERENCE.md.

@{ Id = 'exp-folder-discovery-off'; Name = 'Turn off automatic folder type discovery'; Category = 'Explorer'
   Tier = 'Recommended'; Option = 'explorer-speed'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'Shell Bags AllFolders\Shell FolderType = NotSpecified: every folder uses the General items template.'
   Benefit = 'Large mixed folders (Downloads) open without the "Working on it..." delay; Explorer no longer samples every file.'
   Drawback = 'Folders no longer switch to Pictures/Music columns automatically (still settable per folder in Properties > Customize).'
   Compat = 'All supported builds. Community-documented, not a Microsoft setting.'
   Reg = @( (New-AmReg 'HKCU\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell' 'FolderType' 'NotSpecified' 'String') ) }

@{ Id = 'exp-no-thumbsdb-network'; Name = 'No thumbs.db files on network folders'; Category = 'Explorer'
   Tier = 'Recommended'; Option = 'explorer-speed'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'Policy "Turn off the caching of thumbnails in hidden thumbs.db files" (DisableThumbsDBOnNetworkFolders = 1).'
   Benefit = 'No "file in use" errors when renaming/deleting NAS folders, less SMB traffic. Thumbnails still show.'
   Drawback = 'None for local disks.'
   Compat = 'All supported builds (Policy CSP ADMX_Thumbnails).'
   Reg = @( (New-AmReg 'HKCU\Software\Policies\Microsoft\Windows\Explorer' 'DisableThumbsDBOnNetworkFolders' 1) ) }

@{ Id = 'exp-shortcut-no-search'; Name = 'Broken shortcuts fail at once (no drive-wide search)'; Category = 'Explorer'
   Tier = 'Recommended'; Option = 'explorer-speed'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'Policy "Do not use the search-based method when resolving shell shortcuts" (NoResolveSearch = 1).'
   Benefit = 'A shortcut whose target moved no longer triggers a search of the whole drive that can freeze Start / Explorer.'
   Drawback = 'Shortcuts to moved files are not re-pointed automatically.'
   Compat = 'All supported builds (Start Menu and Taskbar ADMX).'
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer' 'NoResolveSearch' 1) ) }

@{ Id = 'startup-no-idle-wait'; Name = 'Start startup apps without waiting for idle'; Category = 'Startup'
   Tier = 'Recommended'; Option = 'explorer-speed'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'Explorer Serialize WaitForIdleState = 0 (second gate next to StartupDelayInMSec).'
   Benefit = 'Run-key / Startup-folder apps start without waiting for the PC to go idle (24H2+).'
   Drawback = 'More apps compete for the disk right after sign-in on slow HDDs.'
   Compat = '24H2 and later. Community-documented, not a Microsoft setting.'
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize' 'WaitForIdleState' 0) ) }

@{ Id = 'quiet-no-new-app-alert'; Name = 'No "new apps can open this type of file" prompt'; Category = 'Interface'
   Tier = 'Recommended'; Option = 'quiet-desktop'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Policy "Do not show the new application installed notification" (NoNewAppAlert = 1).'
   Benefit = 'Installing an app no longer interrupts with an Open-with prompt; the current default stays.'
   Drawback = 'New apps must be made default in Settings > Apps > Default apps.'
   Compat = 'All supported builds (File Explorer ADMX).'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer' 'NoNewAppAlert' 1) ) }

@{ Id = 'quiet-no-internet-openwith'; Name = 'No web lookup for unknown file types'; Category = 'Privacy & AI'
   Tier = 'Recommended'; Option = 'quiet-desktop'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Policy "Turn off Internet File Association service" (NoInternetOpenWith = 1; also in the DISA STIG).'
   Benefit = 'Opening an unknown extension no longer contacts a Microsoft web service; the local Open-with list remains.'
   Drawback = 'No automatic app suggestion for unknown file types.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer' 'NoInternetOpenWith' 1) ) }

@{ Id = 'quiet-maintenance-no-wake'; Name = 'Automatic Maintenance does not wake the PC'; Category = 'Storage & Maintenance'
   Tier = 'Recommended'; Option = 'quiet-desktop'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Policy "Automatic Maintenance WakeUp Policy" = disabled (Task Scheduler\Maintenance WakeUp = 0).'
   Benefit = 'No night-time wake-ups. Maintenance (TRIM, component updates, scans) still runs while the PC is on and idle.'
   Drawback = 'Maintenance may run while you use the PC (it still waits for idle).'
   Compat = 'All supported builds (Policy CSP ADMX_msched).'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Task Scheduler\Maintenance' 'WakeUp' 0) ) }

@{ Id = 'quiet-no-index-on-battery'; Name = 'Pause search indexing on battery'; Category = 'CPU & Power'
   Tier = 'Recommended'; Option = 'quiet-desktop'; Reversible = 'Yes'; Restart = 'Reboot'
   Description = 'Policy "Prevent indexing when running on battery power to conserve energy" (PreventIndexOnBattery = 1).'
   Benefit = 'Less background CPU and disk on laptops; indexing resumes on AC. No effect on desktops or with indexing off.'
   Drawback = 'Files added on battery appear in search after plugging in.'
   Compat = 'All supported builds (Search ADMX).'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'PreventIndexOnBattery' 1) ) }

@{ Id = 'game-dvr-policy-off'; Name = 'Game recording and broadcasting off for every account'; Category = 'Gaming'
   Tier = 'Advanced'; Option = 'gaming-extras'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Policy "Enables or disables Windows Game Recording and Broadcasting" = disabled (AllowGameDVR = 0; CIS / DISA STIG).'
   Benefit = 'Background recording stays off for all accounts, including new ones; the Xbox app cannot turn it back on.'
   Drawback = 'Game Bar Record / Broadcast and Win+Alt+R are unavailable. Overlay, Game Mode and controllers keep working.'
   Compat = 'All supported builds (GameDVR ADMX).'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR' 0) ) }

@{ Id = 'lean-lockscreen-widgets'; Name = 'No widgets on the lock screen'; Category = 'Interface'
   Tier = 'Recommended'; Option = 'lean-background'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'Policy "Disable Widgets On Lock Screen" (Dsh DisableWidgetsOnLockScreen = 1).'
   Benefit = 'Targets the leftover MicrosoftStartFeedProvider.exe / WidgetService.exe still seen running on 1.0.8.'
   Drawback = 'No weather or other cards on the lock screen.'
   Compat = 'Builds with lock screen widgets (Policy CSP NewsAndInterests); ignored elsewhere.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Dsh' 'DisableWidgetsOnLockScreen' 1) ) }

@{ Id = 'lean-resume-off'; Name = 'Turn off phone app Resume'; Category = 'Privacy & AI'
   Tier = 'Recommended'; Option = 'lean-background'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'Settings > Apps > Resume off (CrossDeviceResume\Configuration IsResumeAllowed = 0).'
   Benefit = 'Targets CrossDeviceResume.exe (Phone Link is already removed by Amethyst).'
   Drawback = 'Continuing phone apps on the PC is unavailable. On some builds the process may still start.'
   Compat = '24H2 and later builds with the Resume feature.'
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\CrossDeviceResume\Configuration' 'IsResumeAllowed' 0) ) }

@{ Id = 'exp-network-icons-only'; Name = 'Icons instead of thumbnails in network folders'; Category = 'Explorer'
   Tier = 'Advanced'; Option = 'no-network-thumbnails'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'Policy "Turn off the display of thumbnails and only display icons on network folders" (DisableThumbnailsOnNetworkFolders = 1).'
   Benefit = 'Slow NAS / VPN folders browse faster: Explorer no longer reads every image or video over the network.'
   Drawback = 'Network folders show file-type icons only.'
   Compat = 'All supported builds (Policy CSP ADMX_Thumbnails).'
   Reg = @( (New-AmReg 'HKCU\Software\Policies\Microsoft\Windows\Explorer' 'DisableThumbnailsOnNetworkFolders' 1) ) }

@{ Id = 'ui-no-snap-flyout'; Name = 'No snap-layout flyout on the maximize button'; Category = 'Interface'
   Tier = 'Advanced'; Option = 'no-snap-flyout'; Reversible = 'Yes'; Restart = 'Explorer'
   Description = 'Settings > System > Multitasking "Show snap layouts when I hover over a window''s maximize button" off.'
   Benefit = 'No pop-up when the mouse rests on a maximize button.'
   Drawback = 'Use Win+Z or drag windows to screen edges to snap.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'EnableSnapAssistFlyout' 0) ) }

@{ Id = 'game-no-nexus-gamebar'; Name = 'Controller Xbox button does not open Game Bar'; Category = 'Gaming'
   Tier = 'Advanced'; Option = 'no-controller-gamebar'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Settings > Gaming > Game Bar "Open Game Bar using this button on a controller" off.'
   Benefit = 'No accidental Game Bar overlay from the controller button mid-game.'
   Drawback = 'Open Game Bar with Win+G instead.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\GameBar' 'UseNexusForGameBarEnabled' 0) ) }

# ================================ RETIRED (undo only) =============================================

@{ Id = 'exp-start-hide-recommended'; Name = 'Hide the Start "Recommended" section on Home/Pro'; Category = 'Start Menu'
   Tier = 'Retired'; Option = 'retired'; Reversible = 'Yes'; Restart = 'SignOut'
   RetiredReason = 'Unsupported: marks the PC as an Education device.'
   Description = 'Sets the MDM HideRecommendedSection policy and marks the device as an Education environment (IsEducationEnvironment = 1), the only way Windows honours that policy outside Education/SE editions.'
   Benefit = 'Start shows only the (empty) pinned area and All apps.'
   Drawback = 'Unofficial: the Education flag may change other Education-specific defaults and may stop working after an update. Not verified on every build.'
   Compat = '24H2+ (26100). Test in the VM first.'
   MinBuild = 26100
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Microsoft\PolicyManager\current\device\Start' 'HideRecommendedSection' 1)
            (New-AmReg 'HKLM\SOFTWARE\Microsoft\PolicyManager\current\device\Education' 'IsEducationEnvironment' 1) ) }

@{ Id = 'exp-global-timer-resolution'; Name = 'Allow global timer-resolution requests'; Category = 'Gaming'
   Tier = 'Retired'; Option = 'retired'; Reversible = 'Yes'; Restart = 'Reboot'
   RetiredReason = 'Unverified benefit, higher idle power use; global timer changes are out of scope.'
   Description = 'kernel GlobalTimerResolutionRequests = 1: a timer resolution requested by one process (for example 1 ms by a game or tool) applies system-wide again, as before Windows 10 2004.'
   Benefit = 'Can reduce frame-pacing jitter for games/tools that rely on the old global behaviour.'
   Drawback = 'Higher idle power use while any app requests a high resolution; benefit is game-specific and unverified.'
   Compat = 'Windows 11 (22000+) / Server 2022+ only.'
   MinBuild = 22000
   Reg = @( (New-AmReg 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel' 'GlobalTimerResolutionRequests' 1) ) }

@{ Id = 'exp-block-previous-versions'; Name = 'Hide "Restore previous versions"'; Category = 'Explorer'
   Tier = 'Retired'; Option = 'retired'; Reversible = 'Yes'; Restart = 'Explorer'
   RetiredReason = 'Hid a recovery feature (File History and restore points). Was part of exp-context-menu-entries.'
   Description = 'Blocked the Previous Versions shell extension.'
   Benefit = 'None worth losing a recovery feature for.'
   Drawback = 'The Previous Versions tab in Properties was missing.'
   Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked' '{596AB062-B4D2-4215-9F74-E9109B0A8153}' '' 'String') ) }
)
