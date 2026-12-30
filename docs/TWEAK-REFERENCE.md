# Amethyst OS: reference of every change

Generated from the playbook files by the release tooling. Version: **1.4.0**.

Classes: **1** verified and useful, **2** valid but depends on your PC or taste, **3** redundant, **4** obsolete, **5** unsupported, **6** potentially harmful, **7** unverified. Only class 1 and 2 are applied. Everything in class 3 to 7 was removed and is only *undone* on PCs where an earlier version applied it.

"Verified" means the setting exists and does what is described (Microsoft policy definition, documentation, or component default). It does not mean a measured speed gain: Amethyst makes no FPS or latency claims.

## Options

| Option | Default | Name |
|---|---|---|
| Install a Browser | on | `install-browser` |
| Remove background apps (Widgets, Copilot, Phone Link resume, Bing Search, Dev Home, Family, Cortana) | on | `remove-background-apps` |
| Startup cleanup: disable bundled Microsoft startup entries, no startup delay | on | `startup-cleanup` |
| Lean background: contacts/mail data and sync services off, no lock screen widgets, phone app Resume off | on | `lean-background` |
| Quiet desktop: no "new app" open-with prompt, no web lookup for unknown files, maintenance never wakes the PC, no indexing on battery | on | `quiet-desktop` |
| Clean Start menu: unpin all apps, no recommendations or recent items, move broken shortcuts | on | `clean-start` |
| Simplify File Explorer: full right-click menu, fewer menu entries, no Home / recent files | on | `explorer-cleanup` |
| File Explorer: no folder type guessing, no thumbs.db on network folders, broken shortcuts fail at once | on | `explorer-speed` |
| Gaming and input: GPU scheduling, windowed-game optimizations, no mouse acceleration or Sticky Keys pop-ups | on | `gaming-input` |
| Minimal visual effects: no animations, faster menus, plain sign-in screen | on | `minimal-ui` |
| Group Windows services into fewer svchost.exe processes (slightly less RAM; one crashing service can take others with it) | on | `lean-svchost` |
| Disable Fast Startup (full, clean boot every time; a few seconds slower cold boot) | on | `fast-startup-off` |
| One-time cleanup: temporary files, component store, update cache (adds several minutes) | on | `maintenance-cleanup` |
| Use the Rust shell: downloads WinRust 0.9.1, checks it and sets it up. Win+Tab and Windows Search stop working. Can be undone. | off | `rust-shell` |
| Keep Win+Tab and virtual desktops: File Explorer stays the shell behind the Rust taskbar (uses more memory). Only with the option above. | off | `rust-shell-wintab` |
| Switch the Windows search window (SearchHost) off when the Rust search is installed. Without the Rust shell this does nothing. | on | `search-host-off` |
| I don't print: printing services off (also Microsoft Print to PDF) | off | `disable-printing` |
| Search indexing off (Start still finds apps; searching inside files, and Outlook search, get slower or incomplete) | off | `disable-search-index` |
| Game recording and broadcasting off for every account (Game Bar overlay, Game Mode and controllers keep working) | off | `gaming-extras` |
| Strict privacy: deny apps access to personal data, turn off settings sync and device location | off | `advanced-privacy` |
| Maximum clocks while plugged in: "Amethyst" power plan (more heat, noise and power use; usually no higher FPS; skipped on Ryzen X3D CPUs with two chiplets) | off | `max-performance-power` |
| Wired network drops out: Energy-Efficient Ethernet off (does not make a stable connection faster) | off | `nic-eee-off` |
| Desktop system tweaks: no hibernation, no sensor services, Accessibility shortcuts out of Start | off | `advanced-system` |
| Windows Health and Optimized Experiences (whesvc) off: Windows stops collecting local performance traces | off | `lean-whesvc` |
| Disable LAN file sharing and network discovery (this PC stops sharing folders/printers and auto-discovering devices) | off | `advanced-lan-sharing` |
| Disable Connected Devices Platform (breaks Nearby Share, Phone Link, cross-device features) | off | `advanced-cdp` |
| Xbox Live services and IP Helper off: Xbox app, Game Pass, Xbox sign-in in Store games, cloud saves and party chat stop working (controllers keep working) | off | `lean-xbox` |
| Icons instead of thumbnails in network folders (faster browsing of slow NAS/VPN shares) | off | `no-network-thumbnails` |
| Diagnostics services off: troubleshooters, network "Diagnose" and low-memory/disk warnings stop working | off | `lean-diagnostics` |
| Game DVR user service off: Game Bar recording, broadcasting and screenshots stop working | off | `lean-gamedvr` |
| Clipboard history service off: Win+V history and clipboard sync stop working (normal copy/paste keeps working) | off | `lean-clipboard` |
| No snap-layout flyout when hovering a window's maximize button (Win+Z still works) | off | `no-snap-flyout` |
| The controller Xbox button does not open Game Bar (use Win+G) | off | `no-controller-gamebar` |
| Network cable only, no data limit: data usage service off, and airplane mode service off when there is no Wi-Fi or Bluetooth | off | `wired-pc` |
| Undo other tweak tools: Windows defaults for boot timers, scheduler, page file, network and graphics switches (nothing changes on a clean PC) | off | `profile-repair` |
| More privacy: no web results in Start search, no Recall, no tips and ads, less typing and usage data for Microsoft | off | `profile-privacy` |
| Calmer updates: no restart while you are signed in, no preview updates, updates are not shared with other PCs | off | `profile-updates` |
| Laptop: longer battery life and less heat (slower on battery under heavy work; no Widgets, Store apps in the background or game recording) | off | `profile-laptop` |

## Single tweaks

Each can be applied or undone on its own with `C:\AmethystBackup\Amethyst-Tweaks.cmd`. "always" = no checkbox. "on request" = not applied by the playbook, except where the registry list below sets the same value.

| Tweak | Class | Option | What it does | Drawback |
|---|---|---|---|---|
| Disable Click to Do and the Settings AI agent (`priv-ai-clicktodo`) | 1 | always | Sets the WindowsAI policies DisableClickToDo (device + user) and DisableSettingsAgent. | Those AI features are unavailable. Recall is already blocked by the base playbook. |
| Disable AI features in Notepad (`priv-notepad-ai`) | 1 | always | WindowsNotepad policy DisableAIFeatures = 1 (Rewrite / Summarize / Write). | Notepad AI actions are hidden. |
| Do not upload activity history (`priv-activity-upload`) | 1 | always | Policy UploadUserActivities = 0 (the base playbook already stops publishing activities). | None on Windows 11 (Timeline UI no longer exists). |
| Turn off the advertising ID (policy) (`priv-advertising-id-policy`) | 1 | always | AdvertisingInfo policy DisabledByGroupPolicy = 1, for every user (the base playbook only sets the per-user switch). | None. |
| Turn off online speech recognition (`priv-online-speech`) | 1 | always | OnlineSpeechPrivacy HasAccepted = 0 (Settings > Privacy > Speech). | Voice typing (Win+H) and online dictation stop working until re-enabled in Settings. |
| Disable cloud clipboard sync and phone-PC linking (`priv-cross-device`) | 1 | always | Policies AllowCrossDeviceClipboard = 0 and EnableMmx = 0. | No clipboard sync across devices; Phone Link cannot be paired (its app is removed by default anyway). |
| Turn off application compatibility tracing (`priv-appcompat-tracing`) | 1 | always | AppCompat policies: API sampling, application footprint, install tracing, Win32 app backup scan (DisableAPISamping is the real, misspelled, value name). | None for normal use. Program Compatibility Assistant itself is already disabled. |
| Stop the telemetry ETW autologgers (`priv-diagtrack-autologger`) | 1 | always | AutoLogger-Diagtrack-Listener and SQMLogger Start = 0 (only if the logger keys exist). | None; DiagTrack is disabled anyway. |
| Do not send license validation telemetry (`priv-license-telemetry`) | 1 | always | Software Protection Platform policy NoGenTicket = 1 ("Turn off KMS Client Online AVS Validation"). | None: activation and licensing are not affected. |
| Opt out of PowerShell 7 and .NET CLI telemetry (`priv-dev-telemetry`) | 1 | always | Machine environment variables POWERSHELL_TELEMETRY_OPTOUT = 1 and DOTNET_CLI_TELEMETRY_OPTOUT = 1. | None. |
| Disable search highlights and cloud search (`priv-search-highlights`) | 1 | always | Policy EnableDynamicContentInWSB = 0; per-user: no dynamic search box, no Microsoft-account / work-account cloud results, no device search history. | OneDrive/Outlook content no longer appears in Windows Search results. |
| Remove promotions from Settings (`priv-settings-promos`) | 1 | always | AllowOnlineTips = 0, account notifications off, "finish setting up your device" (SCOOBE) off. | None. |
| Disable remaining Spotlight / third-party suggestions (`priv-spotlight-extra`) | 1 | always | User CloudContent policies: third-party suggestions, Spotlight welcome experience, Spotlight in Settings and notifications. | None. |
| No Ink Workspace app suggestions, no automatic map downloads (`priv-ink-maps`) | 1 | always | AllowSuggestedAppsInWindowsInkWorkspace = 0; Maps AutoDownloadAndUpdateMapData = 0 and AllowUntriggeredNetworkTrafficOnSettingsPage = 0. | Offline maps (if ever used) are not updated automatically. |
| No automatic restart while a user is signed in (`update-no-auto-restart`) | 1 | always | Windows Update policy NoAutoRebootWithLoggedOnUsers = 1. | Pending updates stay pending until you restart. |
| Ignore ICMP redirects (`net-icmp-redirect`) | 1 | always | Tcpip EnableICMPRedirect = 0 (Microsoft security baseline setting). | None on home and gaming networks. |
| Make sure TRIM is enabled (`storage-trim`) | 1 | always | If NTFS delete notifications (TRIM) were disabled, re-enables them (fsutil DisableDeleteNotify 0). | None. |
| Add "End task" to the taskbar right-click menu (`ui-taskbar-endtask`) | 1 | always | TaskbarDeveloperSettings TaskbarEndTask = 1. | None. |
| Remove recommendations, recent and most-used items from Start (`start-no-recommendations`) | 2 | `clean-start` | No recently opened files, recently added apps, most-used apps or recommended websites in Start (Start_TrackDocs/Start_TrackProgs = 0 and the matching Explorer policies). HideRecommendedSection is also set; Windows only honours it on Education/SE editions (see the Experimental option for other editions). | Recent files also disappear from app jump lists and the Start "Recommended" area. |
| Unpin every app from Start (current user) (`start-unpin-all`) | 2 | `clean-start` | Backs up the Start layout (start2.bin) and runs "Unpin from Start" on every pinned app. Apps are NOT uninstalled; they stay in All apps and Search. | Promotional placeholder pins for apps that are not installed cannot be unpinned by a script (Windows blocks it); right-click > Unpin those once. Uses the English verb name: on other UI languages the step is reported as skipped. |
| Move broken and bundled shortcuts out of Start (`start-shortcut-cleanup`) | 2 | `clean-start` | Moves (never deletes) Start menu shortcuts whose target on the system drive no longer exists (left over after Edge/OneDrive removal) plus OneDrive / Edge / Teams shortcuts, for the current user and All Users, into C:\AmethystBackup. | None: only shortcuts that point to missing programs or to removed bundled apps are moved. |
| Visual effects: best performance (keep font smoothing and thumbnails) (`ui-visual-effects`) | 2 | `minimal-ui` | Custom visual-effects profile: no window/menu/taskbar animations, no fades, no list shadows, no Aero Peek. Font smoothing (ClearType) and thumbnails are kept. | Windows look flatter; open/minimize happen instantly without animation. |
| Faster menus (`ui-menu-delay`) | 2 | `minimal-ui` | MenuShowDelay 400 -> 100 ms (cascading menus open sooner). | Sub-menus open as soon as the mouse passes over them. |
| Disable title-bar shake to minimize (`ui-no-shake`) | 2 | `minimal-ui` | DisallowShaking = 1. | None. |
| Plain sign-in screen background (`ui-logon-plain`) | 2 | `minimal-ui` | Policy DisableAcrylicBackgroundOnLogon = 1 (no blur on the sign-in screen). | Cosmetic only. |
| Full (classic) right-click menu (`exp-classic-context-menu`) | 2 | `explorer-cleanup` | Opens the full context menu directly instead of the Windows 11 "Show more options" menu. | Classic look; some app extensions that only register for the new menu appear under their classic entry instead. |
| Remove unneeded context menu entries (`exp-context-menu-entries`) | 2 | `explorer-cleanup` | Blocks (does not delete) these shell extensions: Share, Give access to, Include in library, Cast to device, Troubleshoot compatibility, Ask Copilot. | Those entries disappear. |
| Hide "Add to Favorites" from the file context menu (`exp-hide-add-to-favorites`) | 2 | `explorer-cleanup` | Marks the pintohomefile verb ProgrammaticAccessOnly. | Pin files to Home is not offered in the menu. |
| Remove Home from the Explorer navigation pane (`exp-hide-home`) | 2 | `explorer-cleanup` | Unpins the Home namespace from the tree (Explorer already opens to This PC). | Home is still reachable by typing "Home" in the address bar. |
| Quick access: no recent or frequent files, no cloud files (`exp-quick-access-private`) | 2 | `explorer-cleanup` | ShowRecent = 0, ShowFrequent = 0, ShowCloudFilesInQuickAccess = 0. | Recent files are not listed in Quick access. |
| Compact Explorer view (`exp-compact-view`) | 2 | `explorer-cleanup` | UseCompactMode = 1 (less padding between items). | Smaller touch targets. |
| Hardware-accelerated GPU scheduling (`game-hags`) | 2 | `gaming-input` | GraphicsDrivers HwSchMode = 2. Windows only uses it when the GPU and driver support it (WDDM 2.7+); otherwise it is ignored. | Rare driver-specific stutter on old GPUs; revert if you see it. |
| Optimizations for windowed games (`game-windowed-optimizations`) | 2 | `gaming-input` | Adds SwapEffectUpgradeEnable=1 to DirectXUserGlobalSettings (Settings > Display > Graphics), keeping any other value already in that string. | Very rare compatibility issues with old overlay tools. |
| Disable mouse acceleration (Enhance pointer precision) (`game-mouse-acceleration-off`) | 2 | `gaming-input` | MouseSpeed = 0, MouseThreshold1 = 0, MouseThreshold2 = 0 (1:1 pointer movement). | Some users prefer acceleration on high-resolution desktops; re-enable in Mouse settings. |
| Disable Sticky/Filter/Toggle Keys shortcuts (`game-accessibility-hotkeys`) | 2 | `gaming-input` | Turns off the keyboard SHORTCUTS (Shift x5, hold right Shift 8 s, hold Num Lock 5 s). The features themselves remain available in Settings > Accessibility. | Users who rely on those shortcuts must enable the features from Settings. |
| No Game Bar startup tips (`game-gamebar-tips`) | 2 | `gaming-input` | GameBar ShowStartupPanel = 0. | None. |
| Disable bundled Microsoft startup entries (`startup-junk-entries`) | 2 | `startup-cleanup` | Disables (Task Manager > Startup style, via StartupApproved) Run entries for Edge auto-launch, OneDrive and classic Teams. Entries are not deleted. | Those apps no longer start with Windows (re-enable in Task Manager > Startup apps). |
| Start startup apps without the built-in delay (`startup-no-delay`) | 2 | `startup-cleanup` | Explorer Serialize StartupDelayInMSec = 0. | With many startup apps, sign-in can feel busier for a few seconds. |
| Do not auto sign-in to finish updates (`startup-no-arso`) | 2 | `startup-cleanup` | Policy DisableAutomaticRestartSignOn = 1 ("Use my sign-in info to finish setting up after an update" off). | After an update restart you sign in yourself (normal behaviour). |
| Clean temporary files (`maint-temp-files`) | 2 | `maintenance-cleanup` | Deletes files older than 24 hours from the user TEMP folder, C:\Windows\Temp and the (disabled) Windows Error Reporting queue. Files in use are skipped. | One-time action, cannot be undone (temporary files only). |
| Component store cleanup (DISM StartComponentCleanup) (`maint-component-cleanup`) | 2 | `maintenance-cleanup` | Removes superseded component versions from WinSxS. /ResetBase is NOT used, so installed updates can still be uninstalled. | Takes several minutes. Superseded component versions cannot be restored. |
| Clear the Delivery Optimization cache (`maint-do-cache`) | 2 | `maintenance-cleanup` | Delete-DeliveryOptimizationCache (peer-to-peer upload is already off: HTTP-only mode). | None (cache is rebuilt on demand). |
| Disable Fast Startup (`power-fast-startup-off`) | 2 | `fast-startup-off` | HiberbootEnabled = 0: Shut down performs a full shutdown instead of hibernating the kernel. | Cold boot is a few seconds slower. RAM use is unchanged. |
| Debloat Brave (Rewards, Wallet, VPN, Leo AI, News, Talk, telemetry) (`brave-debloat`) | 2 | `brave-browser` | Brave enterprise policies: disables Rewards/ads, Wallet, VPN, Leo AI chat and local AI, Brave News, Talk, Playlist, Tor windows, Wayback Machine prompts, Email Aliases, P3A analytics, the daily usage ping, Web Discovery, Chromium metrics, and background mode; turns Memory Saver on. Restart Brave to apply. | Those features are locked off (brave://policy shows "managed by your organization"). Private windows with Tor are unavailable. Undo restores user control. |
| Disable the Brave VPN services (`brave-vpn-services`) | 2 | `brave-browser` | Sets BraveVpnService and BraveVpnWireguardService (installed with Brave, used only by Brave VPN) to Disabled. The original start type is recorded. Brave Update and the elevation service are NOT touched, so Brave keeps updating. | Brave VPN cannot connect until undone. |
| Deny apps access to personal data (`adv-app-permissions`) | 2 | `advanced-privacy` | AppPrivacy policies (force deny): account info, contacts, calendar, call history, email, messaging, phone calls, tasks, diagnostic info of other apps, motion, trusted devices, unpaired device sync. Camera, microphone, location and radios are NOT changed. | Mail/Calendar/People-style apps and some UWP apps lose those features; the toggles are locked in Settings. |
| Turn off settings sync ("Remember my preferences") (`adv-settings-sync-off`) | 2 | `advanced-privacy` | SettingSync policies DisableSettingSync = 2 and DisableSettingSyncUserOverride = 1. | Preferences do not follow you to another PC. |
| Turn off location for the whole device (`adv-location-off`) | 2 | `advanced-privacy` | CapabilityAccessManager location consent = Deny (Settings > Privacy > Location off). The Geolocation service is already disabled. | Automatic time zone, weather and Find my device location stop working. |
| Disable hibernation (removes hiberfil.sys) (`adv-hibernate-off`) | 2 | `advanced-system` | powercfg /hibernate off. Also turns off Fast Startup. | No hibernate; on a laptop the critical-battery action could not hibernate (skipped automatically when a battery is detected). |
| Move Accessibility shortcuts out of Start (`adv-start-accessibility-shortcuts`) | 2 | `advanced-system` | Moves the Start menu "Accessibility" folder shortcuts (Magnifier, Narrator, On-Screen Keyboard, ...) to C:\AmethystBackup. The tools are not removed. | Launch those tools from Settings > Accessibility, Win+Ctrl+Enter (Narrator) or Win+Plus (Magnifier) instead. |
| Turn off automatic folder type discovery (`exp-folder-discovery-off`) | 2 | `explorer-speed` | Shell Bags AllFolders\Shell FolderType = NotSpecified: every folder uses the General items template. | Folders no longer switch to Pictures/Music columns automatically (still settable per folder in Properties > Customize). |
| No thumbs.db files on network folders (`exp-no-thumbsdb-network`) | 2 | `explorer-speed` | Policy "Turn off the caching of thumbnails in hidden thumbs.db files" (DisableThumbsDBOnNetworkFolders = 1). | None for local disks. |
| Broken shortcuts fail at once (no drive-wide search) (`exp-shortcut-no-search`) | 2 | `explorer-speed` | Policy "Do not use the search-based method when resolving shell shortcuts" (NoResolveSearch = 1). | Shortcuts to moved files are not re-pointed automatically. |
| Start startup apps without waiting for idle (`startup-no-idle-wait`) | 2 | `explorer-speed` | Explorer Serialize WaitForIdleState = 0 (second gate next to StartupDelayInMSec). | More apps compete for the disk right after sign-in on slow HDDs. |
| No "new apps can open this type of file" prompt (`quiet-no-new-app-alert`) | 2 | `quiet-desktop` | Policy "Do not show the new application installed notification" (NoNewAppAlert = 1). | New apps must be made default in Settings > Apps > Default apps. |
| No web lookup for unknown file types (`quiet-no-internet-openwith`) | 2 | `quiet-desktop` | Policy "Turn off Internet File Association service" (NoInternetOpenWith = 1; also in the DISA STIG). | No automatic app suggestion for unknown file types. |
| Automatic Maintenance does not wake the PC (`quiet-maintenance-no-wake`) | 2 | `quiet-desktop` | Policy "Automatic Maintenance WakeUp Policy" = disabled (Task Scheduler\Maintenance WakeUp = 0). | Maintenance may run while you use the PC (it still waits for idle). |
| Pause search indexing on battery (`quiet-no-index-on-battery`) | 2 | `quiet-desktop` | Policy "Prevent indexing when running on battery power to conserve energy" (PreventIndexOnBattery = 1). | Files added on battery appear in search after plugging in. |
| Game recording and broadcasting off for every account (`game-dvr-policy-off`) | 2 | `gaming-extras` | Policy "Enables or disables Windows Game Recording and Broadcasting" = disabled (AllowGameDVR = 0; CIS / DISA STIG). | Game Bar Record / Broadcast and Win+Alt+R are unavailable. Overlay, Game Mode and controllers keep working. |
| No widgets on the lock screen (`lean-lockscreen-widgets`) | 2 | `lean-background` | Policy "Disable Widgets On Lock Screen" (Dsh DisableWidgetsOnLockScreen = 1). | No weather or other cards on the lock screen. |
| Turn off phone app Resume (`lean-resume-off`) | 2 | `lean-background` | Settings > Apps > Resume off (CrossDeviceResume\Configuration IsResumeAllowed = 0). | Continuing phone apps on the PC is unavailable. On some builds the process may still start. |
| Icons instead of thumbnails in network folders (`exp-network-icons-only`) | 2 | `no-network-thumbnails` | Policy "Turn off the display of thumbnails and only display icons on network folders" (DisableThumbnailsOnNetworkFolders = 1). | Network folders show file-type icons only. |
| No snap-layout flyout on the maximize button (`ui-no-snap-flyout`) | 2 | `no-snap-flyout` | Settings > System > Multitasking "Show snap layouts when I hover over a window's maximize button" off. | Use Win+Z or drag windows to screen edges to snap. |
| Controller Xbox button does not open Game Bar (`game-no-nexus-gamebar`) | 2 | `no-controller-gamebar` | Settings > Gaming > Game Bar "Open Game Bar using this button on a controller" off. | Open Game Bar with Win+G instead. |
| Turn off Widgets (`sys-widgets-off`) | 2 | on request | Policy "Allow widgets" (Dsh AllowNewsAndInterests) = 0. | No weather or news board. |
| Turn off Recall snapshots (`sys-recall-off`) | 2 | on request | WindowsAI policies DisableAIDataAnalysis = 1 and AllowRecallEnablement = 0. | Recall cannot be used. |
| Turn off the advertising ID (`sys-advertising-id`) | 1 | on request | The switch in Settings > Privacy > General (AdvertisingInfo Enabled = 0). | Ads in apps are less personal, not fewer. |
| No tips and suggested apps from Windows (`sys-suggestions-off`) | 1 | on request | The switches for tips, suggested content in Settings and silently installed apps (ContentDeliveryManager). | None. |
| No personalised offers from diagnostic data (`sys-tailored-off`) | 1 | on request | User policy DisableTailoredExperiencesWithDiagnosticData = 1. | None. |
| Turn off activity history (`sys-activity-history`) | 1 | on request | System policies EnableActivityFeed = 0 and PublishUserActivities = 0. | None on Windows 11, where Timeline is gone. |
| Do not let Store apps run in the background (`sys-background-apps`) | 2 | on request | App privacy policy LetAppsRunInBackground = 2 (force deny). | Mail, chat and alarm apps from the Store give no notifications while closed. |
| Turn off clipboard history (`sys-clipboard-history`) | 2 | on request | System policy AllowClipboardHistory = 0. | Win+V shows no history. Normal copy and paste keeps working. |
| Turn off Windows Error Reporting (`sys-error-reporting`) | 2 | on request | Policy "Disable Windows Error Reporting" (Disabled = 1). | Fewer details when you need to find out why a program crashes. |
| No web results in Windows Search (`sys-search-web-off`) | 2 | on request | User policy DisableSearchBoxSuggestions = 1. | No web suggestions while typing. |
| Do not reopen apps after a restart (`sys-reopen-apps-off`) | 1 | on request | The switch "Automatically save my restartable apps" in Settings > Accounts > Sign-in options (RestartApps = 0). | Apps you had open are not reopened. |
| Turn off Reserved Storage (`sys-reserved-storage`) | 2 | on request | Set-WindowsReservedStorageState. Windows normally keeps several GB free for updates. | A Windows update can fail when the drive is almost full. |
| No update sharing with other PCs (`upd-delivery-http`) | 1 | on request | Delivery Optimization policy DODownloadMode = 0 (download from Microsoft only). | Homes with several PCs download each update once per PC. |
| Active hours from 08:00 to 02:00 (`upd-active-hours`) | 1 | on request | Windows Update policies SetActiveHours = 1, ActiveHoursStart = 8, ActiveHoursEnd = 2 (18 hours is the longest range Windows allows). | The hours can no longer be changed in Settings until you undo this. |
| Always tell me when a restart is needed (`upd-restart-notice`) | 1 | on request | The switch "Notify me when a restart is required" in Windows Update > Advanced options. | One more notification. |
| No driver updates through Windows Update (`upd-no-drivers`) | 2 | on request | Policy "Do not include drivers with Windows Updates" (ExcludeWUDriversInQualityUpdate = 1). Security updates are not affected. | You must update all drivers yourself, also ones that fix security problems. |
| Turn on Game Mode (`game-mode-on`) | 2 | on request | The switch in Settings > Gaming > Game Mode (AutoGameModeEnabled = 1). | None known. Turn it off for one game if that game stutters. |
| Turn off background game recording (`game-recording-off`) | 2 | on request | The capture switches of Game Bar (AppCaptureEnabled = 0, GameDVR_Enabled = 0). | Win+Alt+R and "record what happened" stop working. Other recorders keep working. |
| Variable refresh rate for windowed games (`game-vrr-windows`) | 2 | on request | The "Variable refresh rate" switch in Settings > Display > Graphics (VRROptimizeEnable = 1). | Some monitors flicker with it. |
| Turn on Auto HDR (`game-auto-hdr`) | 2 | on request | The "Auto HDR" switch in Settings > Display > Graphics (AutoHDREnable = 1). | Costs a little graphics performance and changes how games look. |
| Do not lower game sound during calls (`game-no-audio-ducking`) | 1 | on request | Sound settings > Communications > "Do nothing" (UserDuckingPreference = 3). | Calls may be harder to hear over loud games. |
| Make sure TCP window scaling is normal (`net-tcp-window`) | 2 | on request | Receive window auto-tuning level = normal, the Windows default. Old "network boosters" often turn it off. | None. |
| Make sure receive side scaling is on (`net-rss`) | 2 | on request | Global RSS = enabled, the Windows default. | None. |
| Make sure receive segment coalescing is on (`net-rsc`) | 2 | on request | Global RSC = enabled, the Windows default. | Can slow down some virtual switches; undo it if a virtual machine has slow downloads. |
| Turn on ECN (`net-ecn`) | 2 | on request | TCP Explicit Congestion Notification = enabled. | A few old routers and servers handle it badly. |
| Windows may not switch off the network adapter (`net-adapter-awake`) | 2 | on request | The box "Allow the computer to turn off this device to save power" of each connected physical adapter. | Slightly more power use. Wake-on-LAN may stop working. Does not lower ping on a connection that already works. |
| Turn off Energy-Efficient Ethernet (`net-eee-off`) | 2 | on request | The *EEE property of the wired adapter = 0, only when the driver offers it. | Slightly more power use. Does not make a stable connection faster. |
| Wi-Fi: no power saving while plugged in (`net-wifi-performance`) | 2 | on request | Power plan > Wireless adapter settings > Power saving mode = Maximum performance (plugged in only). | Slightly more power use. |
| Show file extensions (`ui-file-extensions`) | 2 | on request | Explorer option HideFileExt = 0. | Names are longer. |
| Show hidden files (`ui-hidden-files`) | 1 | on request | Explorer option Hidden = 1. Protected system files stay hidden. | More items in each folder. |
| Open File Explorer to This PC (`ui-explorer-this-pc`) | 1 | on request | Explorer option LaunchTo = 1. | Quick access is one click away. |
| Navigation pane follows the open folder (`ui-nav-expand`) | 1 | on request | Explorer option NavPaneExpandToCurrentFolder = 1. | The tree scrolls while you browse. |
| Taskbar icons on the left (`ui-taskbar-left`) | 1 | on request | Taskbar alignment TaskbarAl = 0. | Preference only. |
| Show search as an icon only (`ui-taskbar-search-icon`) | 1 | on request | Taskbar search SearchboxTaskbarMode = 1. | Preference only. |
| Hide the Task view button (`ui-taskview-off`) | 1 | on request | Taskbar option ShowTaskViewButton = 0. | Use Win+Tab instead. |
| Alt+Tab shows windows only, no browser tabs (`ui-alttab-windows`) | 1 | on request | Multitasking option MultiTaskingAltTabFilter = 3. | Edge tabs are not listed. |
| Show This PC on the desktop (`ui-desktop-this-pc`) | 1 | on request | The box in Desktop icon settings. | One more icon. |
| Dark mode (`ui-dark`) | 1 | on request | AppsUseLightTheme = 0 and SystemUsesLightTheme = 0. | Preference only. |
| Turn off AutoPlay (`dev-autoplay-off`) | 1 | on request | The switch in Settings > Bluetooth & devices > AutoPlay (DisableAutoplay = 1). | Open drives yourself in Explorer. |
| Windows does not change the default printer (`dev-default-printer`) | 1 | on request | The switch "Let Windows manage my default printer" (LegacyDefaultPrinterMode = 1). | None. |
| USB devices are not put to sleep (`dev-usb-awake`) | 2 | on request | Power plan > USB selective suspend = off (plugged in only). | Slightly more power use. |
| Taskbar buttons: always combined, no labels (`taskbar-combine-always`) | 1 | on request | Settings > Personalization > Taskbar > Taskbar behaviors > "Combine taskbar buttons and hide labels" = Always, on the main screen (TaskbarGlomLevel = 0) and on other screens (MMTaskbarGlomLevel = 0). Removes the policy "Prevent grouping of taskbar items" (NoTaskGrouping), which would override it. | With several windows of one program you choose the window from the preview. |
| Remove blank icons from the taskbar (`fix-taskbar-pins`) | 2 | on request | Removes taskbar pins whose shortcut, program or Store app no longer exists, for example Microsoft Edge after Amethyst removed it. Working pins keep their place. If the pin list has an unknown format, nothing is changed. | File Explorer restarts once when a pin is removed; open folder windows close. |
| Use the Balanced plan (`power-plan-balanced`) | 2 | on request | Activates Windows' own Balanced plan. | None. |
| Use the High performance plan (`power-plan-high`) | 2 | on request | Activates Windows' own High performance plan. | More heat, noise and power use. Usually no higher frame rate. |
| CPU speeds up sooner (`power-cpu-responsive`) | 2 | on request | Energy performance preference = 0 (performance) in the active plan, plugged in. | More power use at light load. The highest clock does not change. |
| PCI Express link power saving off (`power-pcie-full`) | 2 | on request | Link State Power Management = off in the active plan, plugged in. | More power use at idle. |
| Never sleep while plugged in (`power-no-sleep`) | 2 | on request | Sleep after = never in the active plan, plugged in. The display still turns off. | The PC uses power all day when you leave it on. |
| Display off after 10 minutes (`power-display-10`) | 1 | on request | Turn off the display after 600 seconds in the active plan, plugged in. | Preference only. |
| Remove timer switches from the boot entry (`fix-boot-timers`) | 2 | on request | Deletes useplatformclock, useplatformtick, disabledynamictick and tscsyncpolicy from the boot entry (bcdedit). | None. |
| Let Windows use all processors and all memory (`fix-boot-limits`) | 2 | on request | Deletes numproc, truncatememory and removememory from the boot entry. The "Number of processors" and "Maximum memory" boxes of msconfig write them. | None, unless you limit them on purpose for testing. |
| Remove the global timer resolution switch (`fix-timer-requests`) | 2 | on request | Deletes GlobalTimerResolutionRequests. | None. |
| Normal processor scheduling (`fix-scheduler`) | 2 | on request | Win32PrioritySeparation = 2. | None. |
| Normal multimedia scheduler (`fix-multimedia-scheduler`) | 2 | on request | SystemResponsiveness = 20, NetworkThrottlingIndex = 10, the "Games" task back to its defaults, NoLazyMode and AlwaysOn deleted. | None. |
| Remove forced process priorities (`fix-process-priorities`) | 2 | on request | Deletes CpuPriorityClass and IoPriority below Image File Execution Options where they are raised above normal. | A priority you set there on purpose is gone until you undo this. |
| Remove TCP registry "boosters" (`fix-tcp-registry`) | 2 | on request | Deletes values that TCP optimizer packs add to the Tcpip parameters and to every network interface. | None. |
| Standard TCP congestion control (`fix-tcp-congestion`) | 2 | on request | Congestion provider of the Internet template = CUBIC. | None. |
| Turn IPv6 back on (`fix-ipv6`) | 2 | on request | DisabledComponents = 0. | On a network with broken IPv6, set "prefer IPv4" (0x20) instead of turning it off. |
| Wired network adapter: driver defaults (`fix-adapter-defaults`) | 2 | on request | Interrupt moderation, checksum and segmentation offloads, receive scaling, flow control and buffers back to the default that the driver itself names. | Values you tuned on purpose are reset. The connection drops for a moment after the restart. |
| Normal graphics driver recovery (`fix-gpu-timeouts`) | 2 | on request | Deletes TdrDelay, TdrDdiDelay, TdrLevel, TdrLimitCount, TdrLimitTime and the EnablePreemption switch. | Programs that compute for a long time on the graphics card, such as some renderers, may ask you to raise TdrDelay. |
| Normal full screen behaviour (`fix-fullscreen`) | 2 | on request | The GameDVR_FSEBehavior group of values = 0. | For one old game that needs it, use its Properties > Compatibility > Disable fullscreen optimizations. |
| Normal memory manager (`fix-memory-manager`) | 2 | on request | DisablePagingExecutive = 0, LargeSystemCache = 0, SecondLevelDataCache = 0, IoPageLockLimit deleted. | None. |
| Let Windows manage the page file (`fix-page-file`) | 2 | on request | PagingFiles = automatic, the same as the box "Automatically manage paging file size for all drives". | A size or drive you chose yourself is replaced. |
| SysMain and prefetching on (`fix-sysmain`) | 2 | on request | Service SysMain = automatic, EnablePrefetcher = 3. | None. Its cache is given back to programs at once when they need memory. |
| Memory compression on (`fix-memory-compression`) | 2 | on request | Enable-MMAgent -MemoryCompression. | None measurable. The "Memory Compression" process shows memory that would otherwise be on the drive. |
| Let the processor reach its highest clock (`fix-cpu-limit`) | 2 | on request | Maximum processor state = 100% in the active plan, plugged in. | More heat than with the limit. |
| Windows maintenance on (`fix-maintenance`) | 2 | on request | Switches the tasks for drive optimization (TRIM), disk checks, component cleanup and recovery checks on, and deletes MaintenanceDisabled. | None. Windows runs these while the PC is idle. |
| No turbo boost on battery (`power-no-boost-battery`) | 2 | on request | Processor boost mode = off in the active plan, on battery only. | Heavy work takes longer while on battery. |
| Energy Saver from 50% battery (`power-saver-50`) | 1 | on request | Energy Saver threshold = 50% in the active plan, on battery. | The screen is darker below 50%. |
| Wi-Fi: no power saving on battery (`power-wifi-battery`) | 2 | on request | Wireless adapter power saving = maximum performance, on battery. | Shorter running time on battery. |
| Programs cannot wake the PC (`power-no-wake-timers`) | 1 | on request | Allow wake timers = off in the active plan, plugged in. | Planned recordings, backups and update installs wait until you use the PC. |
| Hard disks keep spinning (`storage-hdd-awake`) | 2 | on request | Turn off hard disk after = never in the active plan, plugged in. | More noise, power use and running hours. |
| NVMe drives rest later (`storage-nvme-awake`) | 2 | on request | Primary and secondary NVMe idle timeout = 60 seconds (the longest Windows allows) in the active plan, plugged in. | The drive runs warmer and uses more power at idle. No gain on a drive without that problem. |
| USB 3 link power saving off (`dev-usb3-link`) | 2 | on request | USB 3 Link Power Management = off in the active plan, plugged in. | Slightly more power use. No gain without such a problem. |
| Windows may not switch off USB hubs (`dev-usb-hubs-awake`) | 2 | on request | The box "Allow the computer to turn off this device to save power" of every USB root hub. | Slightly more power use. |
| Turn off LLMNR (`net-llmnr-off`) | 2 | on request | DNS client policy EnableMulticast = 0. | Very old devices without DNS or mDNS are not found by name. |
| Wired adapter: no interrupt moderation (`net-interrupt-moderation-off`) | 2 | on request | The *InterruptModeration property of the connected wired adapter = 0. | Costs processor time on every packet, and downloads can lower the frame rate. Measure before you keep it. |
| Turn off multiplane overlay (MPO) (`game-mpo-off`) | 2 | on request | Desktop Window Manager value OverlayTestMode = 5. | Unsupported switch. Windowed games can get more delay, and variable refresh rate in windows may stop working. |
| Prefer performance cores (`power-prefer-pcores`) | 2 | on request | Thread scheduling policy (also for short threads) = prefer performant processors, plugged in. | Works against Thread Director. Can lower performance in most programs, and uses more power. |
| Shortest key repeat delay (`game-keyboard-delay`) | 1 | on request | Keyboard property "Repeat delay" = short (KeyboardDelay = 0). | Does not change how fast a single key press reaches a game. |
| Printing off (`svc-print-off`) | 2 | on request | Services Spooler and PrintNotify = disabled. | No printing at all, also not to PDF. |
| Search indexing off (`svc-search-index-off`) | 2 | on request | Service WSearch = disabled. | Searching inside files and in Outlook gets slow or incomplete. Start still finds programs. |
| Sharing files from this PC off (`svc-file-sharing-off`) | 2 | on request | Services LanmanServer, FDResPub and SSDPSRV = disabled. | Shared folders and printers of this PC and automatic discovery of TVs and media devices stop working. You can still open folders of other PCs. |
| Connected Devices Platform off (`svc-connected-devices-off`) | 2 | on request | Services CDPSvc and CDPUserSvc = disabled. | Nearby sharing, Phone Link, clipboard sync and some Bluetooth pairing screens stop working. |
| Xbox Live services off (`svc-xbox-off`) | 2 | on request | Services XblAuthManager, XblGameSave and XboxNetApiSvc = disabled. | Xbox app, Game Pass, Xbox sign-in in games, cloud saves and party chat stop working. Controllers keep working. |
| Compatibility Appraiser off (`task-compat-appraiser`) | 2 | on request | Disables the tasks that collect data about installed programs for Windows upgrades. | Windows cannot warn about incompatible programs before a feature update. |
| Customer Experience tasks off (`task-customer-experience`) | 2 | on request | Disables Consolidator, UsbCeip and the disk check reporting task Autochk\Proxy. | None. |
| Disk diagnostics upload off (`task-disk-data`) | 1 | on request | Disables the DiskDiagnosticDataCollector task. | None. Windows still warns about failing drives. |
| Office telemetry tasks off (`task-office-telemetry`) | 1 | on request | Disables every task in \Microsoft\Office whose name contains Telemetry. | None at home. |
| DirectPlay for old games (`feat-directplay`) | 1 | on request | Turns the Windows feature DirectPlay on. | Old network code is installed. Only turn it on when a game needs it. |
| .NET Framework 3.5 (`feat-netfx35`) | 1 | on request | Turns the Windows feature NetFx3 on. Windows downloads it from Windows Update. | Only useful for such programs. |
| Windows Media Player Legacy off (`feat-media-player-off`) | 1 | on request | Turns the Windows feature WindowsMediaPlayer off. | Some old games and programs use it to play videos. |
| SMB 1.0 off (`feat-smb1-off`) | 2 | on request | Turns the Windows feature SMB1Protocol off. | Network drives from before about 2010 are no longer reachable. |
| Virtual machine features off (`feat-virtual-machines-off`) | 2 | on request | Turns the Windows features VirtualMachinePlatform, HypervisorPlatform and Microsoft-Hyper-V-All off. | WSL 2, Docker, Windows Sandbox, Hyper-V and some Android emulators stop working. |
| Ready for WSL 2 and Docker (`dev-wsl2`) | 2 | on request | Turns the Windows feature VirtualMachinePlatform on. Afterwards install a distribution with: wsl --install | The hypervisor runs all the time. |
| Windows Sandbox (`dev-sandbox`) | 2 | on request | Turns the Windows feature Containers-DisposableClientVM on. | The hypervisor runs all the time. |
| Helper services of other programs only on demand (`svc-app-helpers-manual`) | 2 | on request | Start type manual instead of automatic for the crash reporter of Autodesk, and for the SQL Server VSS writer when no SQL Server is installed. Only services that exist on this PC. | Autodesk may not send crash reports. |
| Data usage and airplane mode services off (`svc-wired-pc`) | 2 | `wired-pc` | Service DusmSvc (Data Usage) = disabled. RmSvc (Radio Management) = disabled as well, but only on a PC without any Wi-Fi or Bluetooth adapter. | The Data usage page stays empty and data limits do not work. If you add Wi-Fi or Bluetooth later, undo this tweak, or the switches in Settings do not work. |
| Feature updates half a year later (`upd-feature-delay`) | 2 | on request | Windows Update policies DeferFeatureUpdates = 1 and DeferFeatureUpdatesPeriodInDays = 180. | New features arrive later. |
| Monthly updates four days later (`upd-quality-delay`) | 2 | on request | Windows Update policies DeferQualityUpdates = 1 and DeferQualityUpdatesPeriodInDays = 4. | Security fixes arrive four days later. |
| No optional preview updates (`upd-no-previews`) | 1 | on request | Policy "Enable optional updates" = disabled (SetAllowOptionalContent = 0). | New features arrive with the normal updates. |
| Updates use at most a quarter of the line (`upd-background-bandwidth`) | 1 | on request | Delivery Optimization policy DOPercentageMaxBackgroundBandwidth = 25. | Updates take longer. |
| Websites cannot read your language list (`priv-language-list`) | 1 | on request | HttpAcceptLanguageOptOut = 1. | Some websites open in English. |
| Do not record which programs you start (`priv-app-launch-tracking`) | 1 | on request | Explorer option Start_TrackProgs = 0. | Start and search cannot put your most used programs first. |
| Do not learn from typing and handwriting (`priv-inking-typing`) | 1 | on request | RestrictImplicitInkCollection = 1, RestrictImplicitTextCollection = 1, HarvestContacts = 0. | Suggestions of the touch keyboard and handwriting get worse. |
| Windows does not ask for feedback (`priv-feedback`) | 1 | on request | Feedback frequency NumberOfSIUFInPeriod = 0. | None. |
| No tips and ads on the lock screen (`priv-lockscreen-ads`) | 1 | on request | RotatingLockScreenOverlayEnabled = 0 and SubscribedContent-338387Enabled = 0. | None. |
| Paths longer than 260 characters (`sys-long-paths`) | 1 | on request | LongPathsEnabled = 1. | Only programs that support it benefit. File Explorer does not. |
| Turn on Storage Sense (`sys-storage-sense`) | 1 | on request | Policy "Allow Storage Sense" = enabled (AllowStorageSenseGlobal = 1). | The main switch in Settings is locked until you undo this. |
| Stay on the crash screen (`sys-stop-on-crash`) | 1 | on request | CrashControl AutoReboot = 0. | After a crash you have to restart the PC yourself. |
| Show what Windows does at start and shutdown (`sys-verbose-status`) | 1 | on request | Policy "Display highly detailed status messages" (VerboseStatus = 1). | More text on the screen. |
| Seconds in the taskbar clock (`ui-clock-seconds`) | 1 | on request | Taskbar option ShowSecondsInSystemClock = 1. | Slightly more power use on laptops, as Windows itself notes. |
| No suggestions and account notices in Start (`ui-start-notices-off`) | 1 | on request | Start_IrisRecommendations = 0 and Start_AccountNotifications = 0. | None. |
| No notices in File Explorer (`ui-explorer-notices-off`) | 1 | on request | Explorer option ShowSyncProviderNotifications = 0. | Other cloud programs cannot show notices there either. |
| Rust shell: keep Win+Tab and virtual desktops (`shell-keep-wintab`) | 2 | `rust-shell-wintab` | Sets NativeDesktop = 1 for WinRust. File Explorer stays the shell and draws the desktop; the taskbar, file manager, search and task manager of WinRust keep working. Without WinRust it changes nothing. | File Explorer keeps running, so the memory that the full Rust shell saves is not saved. The Rust desktop is not shown. |
| Rust shell (WinRust) (`shell-winrust`) | 2 | `rust-shell` | Downloads WinRust 0.9.1 from its GitHub release, checks it (SHA-256) and installs the full shell: taskbar and Start, desktop and file manager, search, task manager, settings, photo viewer and disk map. Taskbar buttons stay combined without labels. Parts you already have are kept. | Young software by a small project, without a code signature; some antivirus programs block it. Its taskbar runs with administrator rights. Win+Tab does not work (see shell-keep-wintab), Windows Search is switched off, and some tools that extend the Windows desktop do not work. |
| Windows search window off (SearchHost) (`search-host-off`) | 2 | `search-host-off` | Windows policy "Fully disable Search UI" (DisableSearch = 1). No file of Windows is changed or removed. | No search from Start or with Win+S. Use the search of WinRust (Alt+Space). File Explorer keeps its own search box. Whether the search inside Settings is affected was not tested. |
| Check and repair Windows files (`maint-check-files`) | 1 | on request | Runs DISM /RestoreHealth, then sfc /scannow. | Takes 10 to 30 minutes and needs the Internet. |
| Check the Windows drive for errors (`maint-check-drive`) | 1 | on request | Runs chkdsk /scan while Windows is running. Nothing is repaired without asking. | Takes a few minutes. |
| Optimize the Windows drive now (`maint-optimize-drives`) | 1 | on request | Runs defrag /O: TRIM for an SSD, defragmentation for a hard disk. | A hard disk can take hours. |
| Clear the DirectX shader cache (`maint-shader-cache`) | 1 | on request | Deletes the files in %LocalAppData%\D3DSCache. | Games build the cache again: the first minutes stutter more. Do not do this regularly. |
| Clear the DNS cache (`maint-flush-dns`) | 1 | on request | Clear-DnsClientCache. | None. |
| Set the clock from the Internet (`maint-sync-clock`) | 1 | on request | Starts the Windows time service and runs w32tm /resync. | None. |
| Write a battery report (`maint-battery-report`) | 1 | on request | Runs powercfg /batteryreport. | None. |

### Retired tweaks (undone automatically)

| Tweak | Class | Why |
|---|---|---|
| MSRT: do not report infection information (`priv-msrt-reporting`) | 2 | Belongs to a Windows security tool. Amethyst leaves all security components as they are. |
| Disable NTFS last-access timestamps (`storage-last-access`) | 3 | Windows already manages this by itself and turns the timestamps off on large volumes. |
| Multimedia scheduler: reserve 10% instead of 20% for background (`game-mmcss-responsiveness`) | 7 | Only affects threads registered with the multimedia scheduler (mostly audio), not game rendering; no measured gain. |
| Disable background power throttling (`adv-power-throttling-off`) | 6 | Works against the Windows scheduler (background work competes with the game). Per app: powercfg /powerthrottling disable /path <exe>. |
| Stop creating 8.3 short file names (`adv-8dot3-off`) | 2 | Only noticeable in folders with a very large number of files; can break old installers. |
| Hide the Start "Recommended" section on Home/Pro (`exp-start-hide-recommended`) | 5 | Unsupported: marks the PC as an Education device. |
| Allow global timer-resolution requests (`exp-global-timer-resolution`) | 7 | Unverified benefit, higher idle power use; global timer changes are out of scope. |
| Hide "Restore previous versions" (`exp-block-previous-versions`) | 6 | Hid a recovery feature (File History and restore points). Was part of exp-context-menu-entries. |

## Services

Original start types are in `AmethystBackup\Original\services.csv`. Windows Update, Defender, Firewall, networking, audio, Bluetooth, USB, Store, Installer, Event Log, Task Scheduler and recovery services are never changed.

| Service | Result | When | Note |
|---|---|---|---|
| DiagTrack | disabled | always | Connected User Experiences and Telemetry (resident) |
| dmwappushservice | disabled | always | WAP push message routing (telemetry / MDM) |
| InventorySvc | disabled | always | Inventory and Compatibility Appraisal (24H2+, telemetry) |
| Telemetry | disabled | always | Intel(R) telemetry service (OEM, may not exist) |
| NvTelemetryContainer | disabled | always | NVIDIA telemetry (older drivers only) |
| MapsBroker | disabled | always | Downloaded Maps Manager (Maps app is removed) |
| WSAIFabricSvc | disabled | always | AI Fabric service (24H2+; Recall / Click to Do are off) |
| TrkWks | disabled | always | Distributed Link Tracking Client (follows shortcuts across domain PCs) |
| RemoteRegistry | disabled | always | Remote Registry (already disabled by Windows; enforced) |
| WebClient | disabled | always | WebDAV client (NTLM-relay attack surface; web drives stop working) |
| Spooler | disabled | `disable-printing` | Print Spooler (spoolsv.exe, always running) - PRINTING/PDF PRINTER STOP WORKING |
| PrintNotify | disabled | `disable-printing` | Printer Extensions and Notifications |
| PrintWorkflowUserSvc | disabled | `disable-printing` | Print Workflow (template; per-user instances handled too) |
| Fax | disabled | `disable-printing` | Fax (not installed on every edition) |
| WSearch | disabled | `disable-search-index` | Windows Search (indexer) |
| CDPSvc | disabled | `advanced-cdp` | Connected Devices Platform Service |
| CDPUserSvc | disabled | `advanced-cdp` | Connected Devices Platform User Service (template; per-user instances handled too) |
| LanmanServer | disabled | `advanced-lan-sharing` | Server (SMB file/printer sharing FROM this PC; admin shares) |
| SSDPSRV | disabled | `advanced-lan-sharing` | SSDP Discovery (UPnP device discovery) |
| upnphost | disabled | `advanced-lan-sharing` | UPnP Device Host |
| FDResPub | disabled | `advanced-lan-sharing` | Function Discovery Resource Publication (announces this PC) |
| fdPHost | disabled | `advanced-lan-sharing` | Function Discovery Provider Host |
| lltdsvc | disabled | `advanced-lan-sharing` | Link-Layer Topology Discovery Mapper (network map) |
| SensorService | disabled | `advanced-system` | Sensor Service |
| SensrSvc | disabled | `advanced-system` | Sensor Monitoring Service |
| SensorDataService | disabled | `advanced-system` | Sensor Data Service |
| PimIndexMaintenanceSvc | disabled | `lean-background` | Contact Data (template) |
| UnistoreSvc | disabled | `lean-background` | User Data Storage (template) |
| UserDataSvc | disabled | `lean-background` | User Data Access (template) |
| OneSyncSvc | disabled | `lean-background` | Sync Host (template): syncs the mail, contacts and calendar data above |
| DPS | disabled | `lean-diagnostics` | Diagnostic Policy Service |
| WdiServiceHost | disabled | `lean-diagnostics` | Diagnostic Service Host |
| WdiSystemHost | disabled | `lean-diagnostics` | Diagnostic System Host |
| BcastDVRUserService | disabled | `lean-gamedvr` | GameDVR and Broadcast User Service (template) |
| cbdhsvc | disabled | `lean-clipboard` | Clipboard User Service (template) |
| whesvc | disabled | `lean-whesvc` | Windows Health and Optimized Experiences |
| XblAuthManager | disabled | `lean-xbox` | Xbox Live Auth Manager |
| XblGameSave | disabled | `lean-xbox` | Xbox Live Game Save |
| XboxNetApiSvc | disabled | `lean-xbox` | Xbox Live Networking Service |
| iphlpsvc | disabled | `lean-xbox` | IP Helper (Teredo / 6to4 / IP-HTTPS) |

### Services set back to the Windows default

Only when they are disabled; the start type recorded before Amethyst wins over the default shown here.

| Service | Default | Note |
|---|---|---|
| diagnosticshub.standardcollector.service | Manual | Diagnostics Hub collector |
| diagsvc | Manual | Diagnostic Execution Service |
| DPS | Automatic | Diagnostic Policy Service |
| WdiServiceHost | Manual | Diagnostic Service Host |
| WdiSystemHost | Manual | Diagnostic System Host |
| pla | Manual | Performance Logs & Alerts |
| Wecsvc | Manual | Windows Event Collector |
| WerSvc | Manual | Windows Error Reporting (sending stays off by policy) |
| wmiApSrv | Manual | WMI Performance Adapter |
| DusmSvc | Automatic | Data Usage (data limits / metered networks) |
| Ndu | Automatic | Network Data Usage monitor driver (feeds DusmSvc) |
| DSSvc | Manual | Data Sharing Service |
| svsvc | Manual | Spot Verifier (file-system corruption checks) |
| fhsvc | Manual | File History (backup) |
| WpnService | Automatic | Push Notifications (disabling it hid Defender alerts too) |
| SysMain | Automatic | SysMain (its cache is standby memory: given back to apps on demand) |
| PcaSvc | Manual | Program Compatibility Assistant (fixes for old games and installers) |
| OneSyncSvc | Automatic | Sync Host (account sync; still disabled by 'lean-background') |
| ShellHWDetection | Automatic | Shell Hardware Detection (camera / card import, device pop-ups) |
| UCPD | Automatic | User Choice Protection (stops programs hijacking default apps) |
| lmhosts | Manual | NetBIOS name lookup (older NAS boxes and printers) |
| QWAVE | Manual | Audio / video streaming quality on home networks |
| lfsvc | Manual | Geolocation (automatic time zone, Find my device) |
| WPCMonSvc | Manual | Parental Controls |
| SEMgrSvc | Manual | NFC / payments |
| wcncsvc | Manual | Wi-Fi setup with the WPS button |
| WMPNetworkSvc | Manual | Media Player network sharing |
| wisvc | Manual | Windows Insider Service |
| CloudBackupRestoreSvc | Manual | Windows Backup |
| TroubleshootingSvc | Manual | Recommended troubleshooting |
| wercplsupport | Manual | Problem Reports page |
| WalletService | Manual | Wallet |
| RetailDemo | Manual | Retail demo mode |
| MessagingService | Manual | Text message relay (template) |
| SmsRouter | Manual | SMS router |
| AssignedAccessManagerSvc | Manual | Kiosk mode |
| autotimesvc | Manual | Cellular time |
| PeerDistSvc | Manual | BranchCache |
| CscService | Manual | Offline Files |
| NvContainerLocalSystem | Automatic | NVIDIA app / overlay / driver settings |
| GpuEnergyDrv | Automatic | GPU energy use in Task Manager (absent on newer builds) |
| intelpmt | Boot | Intel Platform Monitoring Technology (boot driver) |
| kdnic | Manual | Kernel debug network adapter |
| Beep | System | System beep |
| acpipagr | Manual | ACPI Processor Aggregator (thermal protection) |
| AcpiPmi | Manual | ACPI Power Meter |
| acpitime | Manual | ACPI Wake Alarm (wake timers) |
| WmiAcpi | Manual | Laptop hotkeys, battery, brightness |
| CompositeBus | Manual | Composite Bus Enumerator |
| umbus | Manual | UMBus Enumerator |
| CldFlt | Automatic | Cloud Files filter (OneDrive / iCloud / Dropbox online-only files) |
| bam | System | Background Activity Moderator |
| dam | System | Desktop Activity Moderator (Modern Standby) |
| Themes | Automatic | Themes |
| BDESVC | Manual | BitLocker |
| CloudIdSvc | Manual | Microsoft Cloud Identity (Microsoft-account sign-in) |

## Scheduled tasks

**Disabled** (telemetry, maps, retired features):

- `\Microsoft\Windows\Application Experience\MareBackup`
- `\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser`
- `\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser Exp`
- `\Microsoft\Windows\Application Experience\ProgramDataUpdater`
- `\Microsoft\Windows\Customer Experience Improvement Program\Consolidator`
- `\Microsoft\Windows\Customer Experience Improvement Program\KernelCeipTask`
- `\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip`
- `\Microsoft\Windows\Autochk\Proxy`
- `\Microsoft\Windows\Flighting\FeatureConfig\UsageDataReceiver`
- `\Microsoft\Windows\Flighting\FeatureConfig\UsageDataReporting`
- `\Microsoft\Windows\Flighting\FeatureConfig\UsageDataFlushing`
- `\Microsoft\Windows\Flighting\FeatureConfig\BootstrapUsageDataReporting`
- `\Microsoft\Windows\Feedback\Siuf\DmClient`
- `\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload`
- `\Microsoft\Windows\Sustainability\SustainabilityTelemetry`
- `\Microsoft\Windows\Sustainability\PowerGridForecastTask`
- `\Microsoft\Windows\Speech\SpeechModelDownloadTask`
- `\Microsoft\Windows\Maps\MapsToastTask`
- `\Microsoft\Windows\Maps\MapsUpdateTask`
- `\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector`
- `\Microsoft\Windows\Maintenance\WinSAT`
- `\Microsoft\Windows\PI\Sqm-Tasks`
- `\Microsoft\Windows\Windows Error Reporting\QueueReporting`
- `\Microsoft\Windows\Application Experience\PcaWallpaperAppDetect`
- `\Microsoft\Windows\Device Information\Device`
- `\Microsoft\Windows\Device Information\Device User`
- `\Microsoft\Windows\Power Efficiency Diagnostics\AnalyzeSystem`

**Enabled again** if an earlier version disabled them:

- `\Microsoft\Windows\InstallService\ScanForUpdates`
- `\Microsoft\Windows\InstallService\ScanForUpdatesAsUser`
- `\Microsoft\Windows\InstallService\SmartRetry`
- `\Microsoft\Windows\WindowsUpdate\Scheduled Start`
- `\Microsoft\Windows\WindowsUpdate\Refresh Group Policy Cache`
- `\Microsoft\Windows\StateRepository\MaintenanceTasks`
- `\Microsoft\Windows\BrokerInfrastructure\BgTaskRegistrationMaintenanceTask`
- `\Microsoft\Windows\ApplicationData\CleanupTemporaryState`
- `\Microsoft\Windows\Setup\SetupCleanupTask`
- `\Microsoft\Windows\Printing\PrintJobCleanupTask`
- `\Microsoft\Windows\Printing\PrinterCleanupTask`
- `\Microsoft\Windows\Sysmain\ResPriStaticDbSync`
- `\Microsoft\Windows\Sysmain\WsSwapAssessmentTask`
- `\Microsoft\Windows\Application Experience\SdbinstMergeDbTask`
- `\Microsoft\Windows\Application Experience\PcaPatchDbTask`
- `\Microsoft\Windows\Application Experience\StartupAppTask`
- `\Microsoft\Windows\NetTrace\GatherNetworkInfo`
- `\Microsoft\Windows\Storage Tiers Management\Storage Tiers Management Initialization`
- `\Microsoft\Windows\SpacePort\SpaceAgentTask`
- `\Microsoft\Windows\SpacePort\SpaceManagerTask`
- `\Microsoft\Windows\Kernel\La57Cleanup`
- `\Microsoft\Windows\Task Manager\Interactive`
- `\Microsoft\Windows\ReFsDedupSvc\Initialization`
- `\Microsoft\Windows\DUSM\dusmtask`
- `\Microsoft\Windows\Printing\EduPrintProv`
- `\Microsoft\Windows\USB\Usb-Notifications`
- `\Microsoft\Windows\Flighting\FeatureConfig\ReconcileFeatures`
- `\Microsoft\Windows\Flighting\OneSettings\RefreshCache`
- `\Microsoft\Windows\Containers\CmCleanup`
- `\Microsoft\Windows\ApplicationData\appuriverifierdaily`
- `\Microsoft\Windows\ApplicationData\appuriverifierinstall`
- `\Microsoft\Windows\ApplicationData\DsSvcCleanup`
- `\Microsoft\Windows\Security\Pwdless\IntelligentPwdlessTask`
- `\Microsoft\Windows\PerformanceTrace\RequestTrace`
- `\Microsoft\Windows\UPnP\UPnPHostConfig`
- `\Microsoft\Windows\Active Directory Rights Management Services Client\AD RMS Rights Policy Template Management (Manual)`
- `\Microsoft\Windows\ExploitGuard\ExploitGuard MDM policy Refresh`
- `\Microsoft\Windows\BitLocker\BitLocker MDM policy Refresh`
- `\Microsoft\Windows\BitLocker\BitLocker Encrypt All Drives`
- `\Microsoft\Windows\CloudRestore\Restore`
- `\Microsoft\Windows\CloudRestore\Backup`
- `\Microsoft\Windows\Input\TouchPadSyncDataAvailable`
- `\Microsoft\Windows\Input\InputSettingsRestoreDataAvailable`
- `\Microsoft\Windows\Input\LocalUserSyncDataAvailable`
- `\Microsoft\Windows\Input\MouseSyncDataAvailable`
- `\Microsoft\Windows\Input\PenSyncDataAvailable`
- `\Microsoft\Windows\EDP\StorageCardEncryption Task`
- `\Microsoft\Windows\DiskFootprint\StorageSense`
- `\Microsoft\Windows\DiskFootprint\Diagnostics`
- `\Microsoft\Windows\Shell\ThemesSyncedImageDownload`
- `\Microsoft\Windows\Shell\FamilySafetyMonitor`
- `\Microsoft\Windows\Shell\FamilySafetyRefreshTask`
- `\Microsoft\Windows\Location\Notifications`
- `\Microsoft\Windows\Location\WindowsActionDialog`
- `\Microsoft\Windows\FileHistory\File History (maintenance mode)`
- `\Microsoft\Windows\Data Integrity Scan\Data Integrity Scan for Crash Recovery`
- `\Microsoft\Windows\Data Integrity Scan\Data Integrity Scan`
- `\Microsoft\Windows\Data Integrity Scan\Data Integrity Check And Scan`
- `\Microsoft\Windows\AppListBackup\Backup`
- `\Microsoft\Windows\AppListBackup\BackupNonMaintenance`
- `\Microsoft\Windows\Diagnosis\Scheduled`
- `\Microsoft\Windows\Diagnosis\RecommendedTroubleshootingScanner`
- `\Microsoft\Windows\AppxDeploymentClient\UCPD velocity`
- `\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticResolver`
- `\Microsoft\Windows\MemoryDiagnostic\RunFullMemoryDiagnostic`
- `\Microsoft\Windows\MemoryDiagnostic\ProcessMemoryDiagnosticEvents`
- `\Microsoft\Windows\Device Setup\Metadata Refresh`
- `\Microsoft\Windows\Management\Provisioning\Cellular`
- `\Microsoft\Windows\Ras\MobilityManager`
- `\Microsoft\Windows\WDI\ResolutionHost`
- `\Microsoft\Windows\SettingSync\BackgroundUploadTask`
- `\Microsoft\Windows\SettingSync\NetworkStateChangeTask`
- `\Microsoft\Windows\RemoteAssistance\RemoteAssistanceTask`
- `\Microsoft\Windows\Wininet\CacheTask`
- `\Microsoft\Windows\WlanSvc\CDSSync`
- `\Microsoft\Windows\HelloFace\FODCleanupTask`
- `\Microsoft\Windows\RetailDemo\CleanupOfflineContent`
- `\Microsoft\Windows\Work Folders\Work Folders Logon Synchronization`
- `\Microsoft\Windows\Work Folders\Work Folders Maintenance Work`
- `\Microsoft\Windows\Windows Media Sharing\UpdateLibrary`

## Registry values (always applied unless an option is named)

Basis **policy**: the value is defined in the Windows policy templates (ADMX) of the PC that generated this list, class 1. Basis **setting**: a value that Windows, Edge or an app uses for a setting but that has no policy template here; valid, class 2.

| Key | Value | Data | Basis | Option |
|---|---|---|---|---|
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent` | `DisableCloudOptimizedContent` | `1` | policy |  |
| `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Device Metadata` | `PreventDeviceMetadataFromNetwork` | `1` | setting |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search` | `DisableWebSearch` | `1` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search` | `AllowSearchToUseLocation` | `0` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search` | `AllowCloudSearch` | `0` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search` | `ConnectedSearchUseWeb` | `0` | policy |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Search` | `BingSearchEnabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Policies\Microsoft\Windows\Explorer` | `DisableSearchBoxSuggestions` | `1` | policy |  |
| `HKLM\SOFTWARE\Microsoft\Speech_OneCore\Preferences` | `VoiceActivationEnableAboveLockscreen` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\InputPersonalization` | `RestrictImplicitTextCollection` | `1` | setting |  |
| `HKCU\SOFTWARE\Microsoft\InputPersonalization` | `RestrictImplicitInkCollection` | `1` | setting |  |
| `HKCU\SOFTWARE\Microsoft\InputPersonalization\TrainedDataStore` | `AcceptedPrivacyPolicy` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\InputPersonalization\TrainedDataStore` | `HarvestContacts` | `0` | setting |  |
| `HKCU\Software\Microsoft\Speech_OneCore\Settings\VoiceActivation\UserPreferenceForAllApps` | `AgentActivationEnabled` | `0` | setting |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\System` | `EnableActivityFeed` | `0` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\System` | `PublishUserActivities` | `0` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI` | `AllowRecallEnablement` | `0` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI` | `DisableAIDataAnalysis` | `1` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE` | `DisablePrivacyExperience` | `1` | policy |  |
| `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System` | `EnableFirstLogonAnimation` | `0` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Dsh` | `AllowNewsAndInterests` | `0` | policy |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\AdvertisingInfo` | `Enabled` | `0` | setting |  |
| `HKCU\Control Panel\International\User Profile` | `HttpAcceptLanguageOptOut` | `1` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer` | `NoDriveTypeAutoRun` | `181` | policy |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers` | `DisableAutoplay` | `1` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer` | `NoAutorun` | `1` | policy |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `RotatingLockScreenEnabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `RotatingLockScreenOverlayEnabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SilentInstalledAppsEnabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SlideshowEnabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SoftLandingEnabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `ContentDeliveryAllowed` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `OemPreInstalledAppsEnabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `PreInstalledAppsEnabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `PreInstalledAppsEverEnabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SubscribedContent-310093Enabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SubscribedContent-314563Enabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SubscribedContent-338387Enabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SubscribedContent-338388Enabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SubscribedContent-338389Enabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SubscribedContent-338393Enabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SubscribedContent-353694Enabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SubscribedContent-353696Enabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SubscribedContent-353698Enabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SystemPaneSuggestionsEnabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SubscribedContentEnabled` | `0` | setting |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent` | `DisableConsumerAccountStateContent` | `1` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent` | `DisableWindowsConsumerFeatures` | `1` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent` | `DisableSoftLanding` | `1` | policy |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced` | `LaunchTo` | `1` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced` | `HideFileExt` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced` | `Hidden` | `1` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced` | `ShowCopilotButton` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced` | `Start_IrisRecommendations` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced` | `Start_AccountNotifications` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced` | `TaskbarGlomLevel` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced` | `MMTaskbarGlomLevel` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced` | `AutoCheckSelect` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced` | `ShowSyncProviderNotifications` | `0` | setting |  |
| `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced` | `ShowTaskViewButton` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced` | `TaskbarDa` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.SystemToast.BackupReminder` | `Enabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Policies\Microsoft\Windows\CloudContent` | `DisableSpotlightCollectionOnDesktop` | `1` | policy |  |
| `HKCU\SOFTWARE\Policies\Microsoft\Windows\CloudContent` | `DisableWindowsSpotlightFeatures` | `1` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection` | `AllowTelemetry` | `0` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection` | `LimitDumpCollection` | `1` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection` | `LimitDiagnosticLogCollection` | `1` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection` | `AllowDeviceNameInTelemetry` | `0` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection` | `DisableOneSettingsDownloads` | `1` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting` | `Disabled` | `1` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\SQMClient\Windows` | `CEIPEnable` | `0` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat` | `DisableInventory` | `1` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat` | `DisableUAR` | `1` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat` | `AITEnable` | `0` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\DeviceInstall\Settings` | `DisableSendRequestAdditionalSoftwareToWER` | `1` | policy |  |
| `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection` | `DoNotShowFeedbackNotifications` | `1` | policy |  |
| `HKCU\SOFTWARE\Microsoft\Siuf\Rules` | `NumberOfSIUFInPeriod` | `0` | setting |  |
| `HKCU\Software\Microsoft\Windows\CurrentVersion\CDP` | `NearShareChannelUserAuthzPolicy` | `0` | setting |  |
| `HKCU\Software\Microsoft\Windows\CurrentVersion\CDP` | `CdpSessionUserAuthzPolicy` | `0` | setting |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent` | `DisableTailoredExperiencesWithDiagnosticData` | `1` | policy |  |
| `HKCU\SOFTWARE\Policies\Microsoft\Windows\CloudContent` | `DisableTailoredExperiencesWithDiagnosticData` | `1` | policy |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Privacy` | `TailoredExperiencesWithDiagnosticDataEnabled` | `0` | setting |  |
| `HKLM\SYSTEM\CurrentControlSet\Control\Remote Assistance` | `fAllowToGetHelp` | `0` | setting |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization` | `DODownloadMode` | `0` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer` | `DisableGraphRecentItems` | `1` | policy |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userNotificationListener` | `Value` | `Deny` | setting |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\TabletPC` | `PreventHandwritingDataSharing` | `1` | policy |  |
| `HKCU\Software\Microsoft\Input\TIPC` | `Enabled` | `0` | setting |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\HandwritingErrorReports` | `PreventHandwritingErrorReports` | `1` | policy |  |
| `HKCU\Software\Microsoft\Personalization\Settings` | `AcceptedPrivacyPolicy` | `0` | setting |  |
| `HKLM\SOFTWARE\Policies\Microsoft\InputPersonalization` | `AllowInputPersonalization` | `0` | policy |  |
| `HKCU\Software\Microsoft\Input\Settings` | `InsightsEnabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize` | `EnableTransparency` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize` | `SystemUsesLightTheme` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize` | `AppsUseLightTheme` | `0` | setting |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient` | `EnableMulticast` | `0` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient` | `EnableNetbios` | `2` | policy |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Edge` | `StartupBoostEnabled` | `0` | setting |  |
| `HKLM\SOFTWARE\Policies\Microsoft\Edge` | `BackgroundModeEnabled` | `0` | setting |  |
| `HKCU\System\GameConfigStore` | `GameDVR_Enabled` | `0` | setting |  |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\GameDVR` | `AppCaptureEnabled` | `0` | setting |  |
| `HKCU\Software\Microsoft\GameBar` | `AutoGameModeEnabled` | `1` | setting |  |
| `HKCU\Software\Microsoft\Windows\CurrentVersion\Winlogon` | `RestartApps` | `0` | setting |  |
| `HKLM\SYSTEM\CurrentControlSet\Control` | `SvcHostSplitThresholdInKB` | `2147483647` | setting | `lean-svchost` |

### Registry values set back to the Windows default

| Key | Value | Class | Why |
|---|---|---|---|
| `HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer` | `NoTaskGrouping` | 6 | removed in v1.0.5 - v1.0.8; see the comment in registry.yml |
| `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer` | `NoTaskGrouping` | 6 | removed in v1.0.5 - v1.0.8; see the comment in registry.yml |
| `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\Maintenance` | `MaintenanceDisabled` | 6 | turned off automatic maintenance (TRIM, updates, health checks) |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy` | `LetAppsRunInBackground` | 6 | blocked notifications and sync of every Store app |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\NetworkConnectivityStatusIndicator` | `NoActiveProbe` | 6 | broke "connected to the Internet" detection and hotel / cafe sign-in pages |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications` | `GlobalUserDisabled` | 6 | blocked background work of every Store app |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Search` | `BackgroundAppGlobalToggle` | 6 | blocked background work of every Store app |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\PushNotifications` | `ToastEnabled` | 6 | hid every notification, including Defender alerts |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search` | `AlwaysUseAutoLangDetection` | 3 | indexer language guess; no benefit |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search` | `ConnectedSearchUseWebOverMeteredConnections` | 3 | covered by ConnectedSearchUseWeb |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search` | `AllowCortana` | 4 | Cortana was removed from Windows 11 |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search` | `AllowIndexingEncryptedStoresOrItems` | 3 | repeats the default |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Search` | `CortanaConsent` | 4 | Cortana was removed |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Search` | `CortanaInAmbientMode` | 4 | Cortana was removed |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Search` | `HistoryViewEnabled` | 4 | Windows 10 search history |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Search` | `HasAboveLockTips` | 7 | nothing in Windows reads it |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\SearchSettings` | `SafeSearchMode` | 6 | turned SafeSearch off, also on family PCs |
| `HKLM\SOFTWARE\Microsoft\Speech_OneCore\Preferences` | `VoiceActivationDefaultOn` | 7 | nothing in Windows reads it |
| `HKLM\SOFTWARE\Microsoft\Speech_OneCore\Preferences` | `ModelDownloadAllowed` | 7 | nothing in Windows reads it |
| `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\OOBE` | `DisableVoice` | 4 | only used during setup |
| `HKCU\Software\Microsoft\Speech_OneCore\Settings\VoiceActivation\UserPreferenceForAllApps` | `AgentActivationLastUsed` | 3 | a status value, not a setting |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI` | `AllowGenerativeAI` | 7 | nothing in Windows reads it |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI` | `TurnOffAIDataAnalysis` | 7 | nothing in Windows reads it; the real policy is DisableAIDataAnalysis |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds` | `EnableFeeds` | 4 | Windows 10 News and Interests; Widgets use the Dsh policy |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Chat` | `ChatIcon` | 4 | the Chat icon no longer exists |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot` | `TurnOffWindowsCopilot` | 4 | deprecated; Copilot is an ordinary app and is removed as one |
| `HKCU\Software\Policies\Microsoft\Windows\WindowsCopilot` | `TurnOffWindowsCopilot` | 4 | deprecated; Copilot is an ordinary app and is removed as one |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced` | `ShowCortanaButton` | 4 | Cortana was removed |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced` | `TaskbarMn` | 4 | the Chat icon no longer exists |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer` | `EnableAutoTray` | 4 | Windows 10 notification area |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer` | `HideSCAMeetNow` | 4 | Meet Now no longer exists |
| `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer` | `NoWinBackupNotifications` | 7 | nothing in Windows reads it |
| `HKLM\SYSTEM\CurrentControlSet\Control\Diagnostics\Performance` | `DisableDiagnosticTracing` | 7 | no benefit found; hides performance diagnostics |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection` | `LimitEnhancedDiagnosticDataWindowsAnalytics` | 4 | Windows Analytics was shut down |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection` | `DisableDiagnosticDataViewer` | 6 | blocked the user from seeing their own diagnostic data |
| `HKLM\SOFTWARE\Policies\Microsoft\PCHealth\ErrorReporting` | `DoReport` | 4 | Windows XP error reporting |
| `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\CompatTelRunner.exe\PerfOptions` | `CpuPriorityClass` | 3 | priority of telemetry tools whose tasks are off anyway |
| `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\DeviceCensus.exe\PerfOptions` | `CpuPriorityClass` | 3 | priority of telemetry tools whose tasks are off anyway |
| `HKCU\Software\Microsoft\Windows\CurrentVersion\CDP\SettingsPage` | `BluetoothLastDisabledNearShare` | 3 | a status value, not a setting |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\StorageSense` | `AllowStorageSenseGlobal` | 6 | blocked Storage Sense, a built-in maintenance feature |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\System` | `RSoPLogging` | 3 | no benefit; hides Group Policy results |
| `HKCU\Software\Policies\Microsoft\Windows\Explorer` | `HidePeopleBar` | 4 | the People bar no longer exists |
| `HKLM\SOFTWARE\Policies\Microsoft\Edge\WebView2` | `DefaultGeolocationSetting` | 6 | blocked location in every WebView2 app |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\CurrentVersion\PushNotifications` | `NoCloudApplicationNotification` | 6 | blocked push notifications of Store apps |
| `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize` | `EnabledBlurBehind` | 7 | nothing in Windows reads it |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient` | `EnableLMHOSTS` | 3 | no benefit |
| `HKLM\SYSTEM\CurrentControlSet\Services\AFD\Parameters` | `DoNotHoldNICBuffers` | 7 | undocumented; no benefit shown |
| `HKLM\SYSTEM\CurrentControlSet\Services\AFD\Parameters` | `DynamicSendBufferDisable` | 3 | repeats the default |
| `HKCU\Control Panel\Accessibility\SlateLaunch` | `LaunchAT` = 1 | 6 | set back to the Windows default |
| `HKLM\SOFTWARE\Microsoft\PolicyManager\default\NewsAndInterests\AllowNewsAndInterests` | `value` = 1 | 6 | set back to the Windows default |
| `HKLM\SOFTWARE\Microsoft\PolicyManager\default\WiFi\AllowWiFiHotSpotReporting` | `value` = 1 | 6 | set back to the Windows default |
| `HKLM\SOFTWARE\Microsoft\PolicyManager\default\WiFi\AllowAutoConnectToWiFiSenseHotspots` | `value` = 1 | 6 | set back to the Windows default |

## Removed apps

Reinstall any of them from the Microsoft Store. The Store itself, Xbox apps, Gaming Services, Terminal, Notepad, Calculator, Photos, Paint, Snipping Tool, Camera, Clock and Media Player are not removed.

- `Clipchamp`
- `Disney`
- `FeedbackHub`
- `Getstarted`
- `Microsoft.MicrosoftOfficeHub`
- `Microsoft.MicrosoftSolitaireCollection`
- `Microsoft.ZuneVideo`
- `Microsoft.Messaging`
- `Microsoft.OneConnect`
- `Microsoft.People`
- `Microsoft.Todos`
- `MicrosoftTeams`
- `MSTeams`
- `OneNote`
- `OutlookForWindows`
- `PowerAutomate`
- `SkypeApp`
- `Sway`
- `Wallet`
- `WindowsMaps`
- `YourPhone`
- `AdobeExpress`
- `LinkedIn`
- `Microsoft.BingNews`
- `Microsoft.BingWeather`
- `microsoft.windowscommunicationsapps`
- `Microsoft.BingFinance`
- `Microsoft.BingSports`
- `Microsoft.BingTravel`
- `Microsoft.BingFoodAndDrink`
- `Microsoft.BingHealthAndFitness`
- `Microsoft.BingTranslator`
- `Microsoft.News`
- `Microsoft.MixedReality.Portal`
- `Microsoft.Edge.GameAssist`
- `MicrosoftPCManager`
- `king.com`
- `CandyCrush`
- `Facebook`
- `Instagram`
- `TikTok`
- `AmazonVideo.PrimeVideo`
- `MicrosoftWindows.Client.WebExperience` (option `remove-background-apps`)
- `MicrosoftWindows.CrossDevice` (option `remove-background-apps`)
- `Microsoft.Copilot` (option `remove-background-apps`)
- `Microsoft.Windows.Ai.Copilot.Provider` (option `remove-background-apps`)
- `Microsoft.BingSearch` (option `remove-background-apps`)
- `Microsoft.Windows.DevHome` (option `remove-background-apps`)
- `MicrosoftCorporationII.MicrosoftFamily` (option `remove-background-apps`)
- `Microsoft.549981C3F5F10` (option `remove-background-apps`)

## Edge and OneDrive removal

Edge and OneDrive are uninstalled, then 238 registry keys they leave behind (browser, protocol and sync registrations) are deleted (`Configuration/tasks/components.yml`, `EDGE.bat`, `ONEDRIVE.bat`). The WebView2 runtime and its updater are kept, because other apps need them. The playbook stops before this step if no other browser is installed. Class 2: `Restore.ps1` cannot put these back; reinstall Edge or OneDrive from Microsoft.
