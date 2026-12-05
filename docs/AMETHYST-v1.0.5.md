# Amethyst v1.0.5: full rewrite notes

The deliverable is `dist/Amethyst.OS.apbx`; `dist/Measure.ps1` is the benchmark helper. The GitHub release will be named **v1.0.5**. It is **not published yet**; it waits for your VM test.

**Status:** the playbook has passed static checks only:
- the AME structure, option and file references;
- a 4-options-per-page limit check;
- parsing every PowerShell script and catalog entry;
- the archive test.

Nothing was executed on the build PC. Every claim below about effects is either documented Windows behaviour or an expectation. **No benchmark numbers exist yet**: measure them in the VM (section 8).

---

## 1. What is new in the structure

| Piece | Purpose |
|---|---|
| `Executables/TweakCatalog.ps1` | 57 individually described tweaks. Each entry has a name, description, category, tier, default, benefit, drawback, compatibility, restart need, apply and undo. |
| `Executables/Tweaks.ps1` | The tweak engine, with five modes: **Apply / Undo / Status / List / Menu**. Before acting, it checks the build, desktop-only flags, required keys and prerequisites. It records the exact original of every value it touches, verifies each write and logs every result. |
| `Executables/Amethyst-Tweaks.cmd` | After install: double-click (as administrator) to pick tweaks in a grid, then apply or undo them. |
| `Configuration/tasks/tweaks.yml` | Runs the catalog from AME: one step per playbook option, then the final status report. |
| `C:\AmethystBackup\Tweaks\registry-originals.json` | Original type and data, or "did not exist", for every value changed. Undo restores exactly this. |
| `C:\AmethystBackup\Tweaks\history.csv` | History of every apply and undo: time, user, build, tweak, result, detail. |
| `C:\AmethystBackup\Tweaks-Status-before.csv` / `-after.csv` | Per-tweak state before and after the playbook: Applied / Partial / NotApplied / Unsupported (with the reason) / One-time. |

Tiers and how to choose them:
- **Safe**: always applied, with no checkbox.
- **Recommended**: checked by default.
- **Advanced**: unchecked by default.
- **Experimental**: unchecked, on a separate warning page. From the command line it also needs `-AllowExperimental`. In the Menu you must type `I UNDERSTAND`.

AME Wizard allows at most 4 checkboxes per page, so the options are spread over 6 pages:

| Page | Options |
|---|---|
| Recommended 1/3 (on) | remove-background-apps, lean-svchost, disable-search-index, disable-printing |
| Recommended 2/3 (on) | **clean-start**, **minimal-ui**, **explorer-cleanup**, **gaming-input** |
| Recommended 3/3 (on) | **startup-cleanup**, network-tweaks *(was always on)*, **fast-startup-off**, **maintenance-cleanup** |
| Advanced 1/2 (off) | advanced-drivers, advanced-services, device-powersaving, advanced-sysmain |
| Advanced 2/2 (off) | advanced-cdp, **advanced-lan-sharing**, **advanced-privacy**, **advanced-system** |
| Experimental (off) | **experimental-start**, **experimental-timer** |

The **bold** options are new.

The engine never applies anything to the build PC on its own. In the playbook it runs as the signed-in user (elevated). HKCU tweaks are also written to the **Default profile**, so accounts created later get them. Other accounts that already exist on the PC do **not** get them; see section 6.

## 2. Added tweaks (57 catalog entries + service, task, app and feature additions)

The table below is generated from `TweakCatalog.ps1`.

### Safe (20)

| Id | Option | Category | What it does | Benefit | Drawback | Compatibility | Undo | Restart |
|---|---|---|---|---|---|---|---|---|
| `ui-taskbar-endtask` | core | Interface | Add "End task" to the taskbar right-click menu | Kill a hung app or game without opening Task Manager. | None. | Windows 11 23H2+ (22631) and all supported builds. | Yes | Explorer |
| `net-icmp-redirect` | core | Network | Ignore ICMP redirects | Routes cannot be altered by forged ICMP redirect packets. | None on home and gaming networks. | All supported builds. | Yes | Reboot |
| `priv-activity-upload` | core | Privacy & AI | Do not upload activity history | Completes the Timeline/activity-history opt-out. | None on Windows 11 (Timeline UI no longer exists). | All supported builds. | Yes | None |
| `priv-advertising-id-policy` | core | Privacy & AI | Turn off the advertising ID (policy) | Apps cannot read an advertising identifier; users cannot re-enable it by accident. | None. | All supported builds. | Yes | None |
| `priv-ai-clicktodo` | core | Privacy & AI | Disable Click to Do and the Settings AI agent | Stops the Click to Do screen-analysis overlay and the agentic Settings search (background model hosts). | Those AI features are unavailable. Recall is already blocked by the base playbook. | Policies exist on 24H2+ builds that ship the features (Copilot+ PCs); ignored elsewhere. | Yes | SignOut |
| `priv-appcompat-tracing` | core | Privacy & AI | Turn off application compatibility tracing | Less background compatibility telemetry collection by the appraiser components. | None for normal use. Program Compatibility Assistant itself is already disabled. | Windows 11 22H2+ ADMX (AppCompat.admx). | Yes | Reboot |
| `priv-cross-device` | core | Privacy & AI | Disable cloud clipboard sync and phone-PC linking | Clipboard contents are not uploaded; no "link your phone" prompts. Local clipboard history (Win+V) still works. | No clipboard sync across devices; Phone Link cannot be paired (its app is removed by default anyway). | All supported builds. | Yes | SignOut |
| `priv-dev-telemetry` | core | Privacy & AI | Opt out of PowerShell 7 and .NET CLI telemetry | Developer tools installed later do not send usage telemetry. | None. | All builds (only matters once PowerShell 7 / .NET SDK are installed). | Yes | SignOut |
| `priv-diagtrack-autologger` | core | Privacy & AI | Stop the telemetry ETW autologgers | Two always-on kernel trace sessions (and their buffers) are no longer started at boot. | None; DiagTrack is disabled anyway. | All supported builds; skipped if the logger is not registered. | Yes | Reboot |
| `priv-ink-maps` | core | Privacy & AI | No Ink Workspace app suggestions, no automatic map downloads | Removes app promotion and unrequested map traffic. | Offline maps (if ever used) are not updated automatically. | All supported builds. | Yes | None |
| `priv-license-telemetry` | core | Privacy & AI | Do not send license validation telemetry | Stops the AVS validation ticket upload. | None: activation and licensing are not affected. | All supported builds. | Yes | None |
| `priv-msrt-reporting` | core | Privacy & AI | MSRT: do not report infection information | The monthly Malicious Software Removal Tool still runs, but does not upload a report. | None. Defender is not affected. | All supported builds. | Yes | None |
| `priv-notepad-ai` | core | Privacy & AI | Disable AI features in Notepad | No cloud AI calls or Copilot sign-in prompts from Notepad. | Notepad AI actions are hidden. | Notepad 11.2501+ (Store app). Ignored by older Notepad versions. | Yes | None |
| `priv-online-speech` | core | Privacy & AI | Turn off online speech recognition | Voice input is not sent to Microsoft cloud speech services. | Voice typing (Win+H) and online dictation stop working until re-enabled in Settings. | All supported builds. | Yes | None |
| `priv-search-highlights` | core | Privacy & AI | Disable search highlights and cloud search | Search opens without downloading daily "highlight" content; results are local only. | OneDrive/Outlook content no longer appears in Windows Search results. | All supported builds. | Yes | Explorer |
| `priv-settings-promos` | core | Privacy & AI | Remove promotions from Settings | No Microsoft 365 / OneDrive / Game Pass upsell cards or online tips in Settings. | None. | All supported builds. | Yes | None |
| `priv-spotlight-extra` | core | Privacy & AI | Disable remaining Spotlight / third-party suggestions | Fewer promotional surfaces and background content downloads. | None. | All supported builds (some values are only enforced on Enterprise/Education; harmless elsewhere). | Yes | SignOut |
| `storage-last-access` | core | Storage | Disable NTFS last-access timestamps | Removes a metadata write on every file read (Windows already does this on most volumes > 128 GB). | Tools that sort by "date accessed" stop updating it. | All supported builds. | Yes | Reboot |
| `storage-trim` | core | Storage | Make sure TRIM is enabled | Keeps SSD write performance from degrading. | None. | All supported builds. | Yes | None |
| `update-no-auto-restart` | core | Windows Update | No automatic restart while a user is signed in | Updates still download and install; Windows waits for you to restart (no reboot in the middle of a game). | Pending updates stay pending until you restart. | All supported builds. | Yes | None |

### Recommended (28)

| Id | Option | Category | What it does | Benefit | Drawback | Compatibility | Undo | Restart |
|---|---|---|---|---|---|---|---|---|
| `brave-debloat` | brave-browser | Apps | Debloat Brave (Rewards, Wallet, VPN, Leo AI, News, Talk, telemetry) | No crypto/ads/VPN/AI components or their UI, no telemetry pings, no Brave process left running after the last window closes, inactive tabs are discarded to save RAM. | Those features are locked off (brave://policy shows "managed by your organization"). Private windows with Tor are unavailable. Undo restores user control. | Brave 105+ (each policy is ignored by Brave versions that predate it: Local AI 149+, Email Aliases 147+). Any Windows build. | Yes | None |
| `brave-vpn-services` | brave-browser | Apps | Disable the Brave VPN services | Two fewer services registered for a feature the debloat policy turns off. | Brave VPN cannot connect until undone. | Skipped when Brave (or its VPN services) is not installed. | Yes | None |
| `start-no-recommendations` | clean-start | Start Menu | Remove recommendations, recent and most-used items from Start | An empty, static Start menu; no file-history tracking. | Recent files also disappear from app jump lists and the Start "Recommended" area. | All supported builds. ShowOrHideMostUsedApps needs 22621+. | Yes | Explorer |
| `start-shortcut-cleanup` | clean-start | Start Menu | Move broken and bundled shortcuts out of Start | No dead entries in All apps. | None: only shortcuts that point to missing programs or to removed bundled apps are moved. | All supported builds. | Yes | None |
| `start-unpin-all` | clean-start | Start Menu | Unpin every app from Start (current user) | Empty pinned area. | Promotional placeholder pins for apps that are not installed cannot be unpinned by a script (Windows blocks it); right-click > Unpin those once. Uses the English verb name: on other UI languages the step is reported as skipped. | All supported builds. Runs for the user who applies the playbook; new users get the Windows default layout minus the removed apps. | Yes | None |
| `exp-classic-context-menu` | explorer-cleanup | Explorer | Full (classic) right-click menu | One click instead of two; the modern menu host is not loaded. | Classic look; some app extensions that only register for the new menu appear under their classic entry instead. | All supported builds. | Yes | Explorer |
| `exp-compact-view` | explorer-cleanup | Explorer | Compact Explorer view | More files visible, denser minimal look. | Smaller touch targets. | All supported builds. | Yes | Explorer |
| `exp-context-menu-entries` | explorer-cleanup | Explorer | Remove unneeded context menu entries | Shorter menus that open faster (fewer handlers loaded). | Those entries disappear; "Previous Versions" tab in Properties is hidden too (File History is disabled anyway). | All supported builds. Unknown/absent extensions are simply not loaded. | Yes | Explorer |
| `exp-hide-add-to-favorites` | explorer-cleanup | Explorer | Hide "Add to Favorites" from the file context menu | One fewer entry on every file. | Pin files to Home is not offered in the menu. | 22H2+; skipped if the verb is not registered. | Yes | Explorer |
| `exp-hide-home` | explorer-cleanup | Explorer | Remove Home from the Explorer navigation pane | Simpler navigation pane; no recent-file/cloud feed loaded on open. | Home is still reachable by typing "Home" in the address bar. | Windows 11 22H2+. | Yes | Explorer |
| `exp-quick-access-private` | explorer-cleanup | Explorer | Quick access: no recent or frequent files, no cloud files | Explorer opens without building recent/frequent lists or querying cloud files. | Recent files are not listed in Quick access. | All supported builds. | Yes | Explorer |
| `power-fast-startup-off` | fast-startup-off | CPU & Power | Disable Fast Startup | Clean driver/kernel state at every boot, updates and driver changes apply reliably, dual-boot safe. | Cold boot is a few seconds slower. RAM use is unchanged. | All supported builds. | Yes | Reboot |
| `game-accessibility-hotkeys` | gaming-input | Gaming | Disable Sticky/Filter/Toggle Keys shortcuts | No accessibility pop-ups stealing focus from a game. | Users who rely on those shortcuts must enable the features from Settings. | All supported builds. | Yes | SignOut |
| `game-gamebar-tips` | gaming-input | Gaming | No Game Bar startup tips | No tip panel when a game starts. Game Bar (Win+G) itself keeps working. | None. | All supported builds. | Yes | None |
| `game-hags` | gaming-input | Gaming | Hardware-accelerated GPU scheduling | Lower CPU overhead and latency for GPU work; required for DLSS Frame Generation. | Rare driver-specific stutter on old GPUs; revert if you see it. | All supported builds; needs a supporting GPU driver. No effect in most VMs. | Yes | Reboot |
| `game-mmcss-responsiveness` | gaming-input | Gaming | Multimedia scheduler: reserve 10% instead of 20% for background | MMCSS-registered audio/game threads may use more CPU time when the CPU is saturated. | Background tasks get less CPU under full load. Small effect; no effect on idle RAM. | All supported builds. | Yes | Reboot |
| `game-mouse-acceleration-off` | gaming-input | Gaming | Disable mouse acceleration (Enhance pointer precision) | Consistent aim: the same hand movement always moves the cursor the same distance. | Some users prefer acceleration on high-resolution desktops; re-enable in Mouse settings. | All supported builds. | Yes | SignOut |
| `game-windowed-optimizations` | gaming-input | Gaming | Optimizations for windowed games | DX10/11 games in windowed/borderless mode use the flip model: lower latency, VRR and Auto HDR support. | Very rare compatibility issues with old overlay tools. | Windows 11 all supported builds. | Yes | None |
| `maint-component-cleanup` | maintenance-cleanup | Storage & Maintenance | Component store cleanup (DISM StartComponentCleanup) | Frees typically 0.5-3 GB; same operation Windows runs during maintenance. | Takes several minutes. Superseded component versions cannot be restored. | All supported builds (supported servicing operation). | No | None |
| `maint-do-cache` | maintenance-cleanup | Storage & Maintenance | Clear the Delivery Optimization cache | Frees the update download cache. | None (cache is rebuilt on demand). | All supported builds. | No | None |
| `maint-temp-files` | maintenance-cleanup | Storage & Maintenance | Clean temporary files | Frees disk space. | One-time action, cannot be undone (temporary files only). | All supported builds. | No | None |
| `ui-logon-plain` | minimal-ui | Interface | Plain sign-in screen background | Slightly faster, cleaner sign-in screen. | Cosmetic only. | All supported builds. | Yes | None |
| `ui-menu-delay` | minimal-ui | Interface | Faster menus | More responsive classic menus. | Sub-menus open as soon as the mouse passes over them. | All supported builds. | Yes | SignOut |
| `ui-no-shake` | minimal-ui | Interface | Disable title-bar shake to minimize | No accidental minimizing of all windows while dragging. | None. | All supported builds. | Yes | Explorer |
| `ui-visual-effects` | minimal-ui | Interface | Visual effects: best performance (keep font smoothing and thumbnails) | Snappier window and menu response, fewer DWM redraws. | Windows look flatter; open/minimize happen instantly without animation. | All supported builds. | Yes | SignOut |
| `startup-junk-entries` | startup-cleanup | Startup | Disable bundled Microsoft startup entries | Fewer processes started at sign-in. | Those apps no longer start with Windows (re-enable in Task Manager > Startup apps). | All supported builds. | Yes | SignOut |
| `startup-no-arso` | startup-cleanup | Startup | Do not auto sign-in to finish updates | Windows does not sign you in and lock the session by itself after update restarts. | After an update restart you sign in yourself (normal behaviour). | All supported builds. | Yes | None |
| `startup-no-delay` | startup-cleanup | Startup | Start startup apps without the built-in delay | The desktop is usable sooner when only a few startup apps remain. | With many startup apps, sign-in can feel busier for a few seconds. | All supported builds. | Yes | SignOut |

### Advanced (7)

| Id | Option | Category | What it does | Benefit | Drawback | Compatibility | Undo | Restart |
|---|---|---|---|---|---|---|---|---|
| `adv-app-permissions` | advanced-privacy | Privacy & AI | Deny apps access to personal data | Store apps cannot read personal data or run those background brokers. | Mail/Calendar/People-style apps and some UWP apps lose those features; the toggles are locked in Settings. | All supported builds. | Yes | SignOut |
| `adv-location-off` | advanced-privacy | Privacy & AI | Turn off location for the whole device | No app can request location. | Automatic time zone, weather and Find my device location stop working. | All supported builds. | Yes | None |
| `adv-settings-sync-off` | advanced-privacy | Privacy & AI | Turn off settings sync ("Remember my preferences") | Theme, language, passwords and other preferences are not uploaded to the Microsoft account. | Preferences do not follow you to another PC. | All supported builds. | Yes | SignOut |
| `adv-hibernate-off` | advanced-system | CPU & Power | Disable hibernation (removes hiberfil.sys) | Frees disk space equal to ~40% of RAM. | No hibernate; on a laptop the critical-battery action could not hibernate (skipped automatically when a battery is detected). | All supported builds; desktops only. | Yes | None |
| `adv-power-throttling-off` | advanced-system | CPU & Power | Disable background power throttling | Background tools (recording, voice chat, launchers) are not slowed down on hybrid CPUs. | Higher power use and heat; desktops only (skipped when a battery is detected). | All supported builds. | Yes | Reboot |
| `adv-start-accessibility-shortcuts` | advanced-system | Start Menu | Move Accessibility shortcuts out of Start | Shorter All apps list. | Launch those tools from Settings > Accessibility, Win+Ctrl+Enter (Narrator) or Win+Plus (Magnifier) instead. | All supported builds. | Yes | None |
| `adv-8dot3-off` | advanced-system | Storage | Stop creating 8.3 short file names | Faster file creation in large folders. | Very old 16-bit era installers or scripts that rely on PROGRA~1 style names for NEW files may fail. | All supported builds. | Yes | Reboot |

### Experimental (2)

| Id | Option | Category | What it does | Benefit | Drawback | Compatibility | Undo | Restart |
|---|---|---|---|---|---|---|---|---|
| `exp-start-hide-recommended` | experimental-start | Start Menu | Hide the Start "Recommended" section on Home/Pro | Start shows only the (empty) pinned area and All apps. | Unofficial: the Education flag may change other Education-specific defaults and may stop working after an update. Not verified on every build. | 24H2+ (26100). Test in the VM first. | Yes | SignOut |
| `exp-global-timer-resolution` | experimental-timer | Gaming | Allow global timer-resolution requests | Can reduce frame-pacing jitter for games/tools that rely on the old global behaviour. | Higher idle power use while any app requests a high resolution; benefit is game-specific and unverified. | Windows 11 (22000+) / Server 2022+ only. | Yes | Reboot |

### Other additions (outside the catalog)

| Area | Added |
|---|---|
| Services, Default group (Safe) | Each one is checked before changes: it must exist, not be protected, not be boot-start, and not be required by an Automatic service. The added services: WMPNetworkSvc, RemoteRegistry, AssignedAccessManagerSvc, autotimesvc, PeerDistSvc (BranchCache), CscService (Offline Files), WebClient (WebDAV), wcncsvc, SmsRouter |
| Services, `NoLanSharing` (advanced-lan-sharing) | LanmanServer, SSDPSRV, upnphost, FDResPub, fdPHost, lltdsvc. SMB **client** access to a NAS or other PCs still works. |
| Services, `NoSensors` (advanced-system) | SensorService (**moved out of the default**: it broke auto-rotate and brightness on laptops), SensrSvc, SensorDataService |
| Services.ps1 | New **dependency check**: it refuses to disable a service that an Automatic service still depends on, unless that dependent is disabled in the same group. |
| Scheduled tasks (disabled, never deleted) | PcaWallpaperAppDetect, Device Information (Device, Device User), Power Efficiency Diagnostics AnalyzeSystem, Windows Media Sharing UpdateLibrary, Work Folders (2), Input settings sync (4). Missing tasks are SKIPPED. |
| Brave debloat (applied only when Brave is chosen) | `brave-debloat`: Brave enterprise policies switch off Rewards/ads, Wallet, VPN, Leo AI chat and local AI, News, Talk, Playlist, Tor windows, Wayback prompts, Email Aliases, P3A, usage ping, Web Discovery, metrics and background mode, and turn Memory Saver on. `brave-vpn-services`: disables the two Brave VPN services. Brave Update, Sync, Shields and extensions are untouched. Policy names come from brave-core `policy_definitions/BraveSoftware`; the key is `HKLM\SOFTWARE\Policies\BraveSoftware\Brave`. Check `brave://policy`. |
| Apps removed (default list) | Mail & Calendar, Bing Finance/Sports/Travel/Food/Health/Translator, News, Mixed Reality Portal, Print 3D, Journal, Edge Game Assist, PC Manager, and the third-party promo installs (king.com/Candy Crush, Facebook, Instagram, TikTok, Prime Video) |
| Optional features | WorkFolders-Client, XPS Services, Recall |
| Optional capabilities (Remove-WindowsCapability, re-addable) | Math Input Panel, IE-mode files, Steps Recorder, WordPad. Their original state goes to `capabilities-original.csv`. |
| Diagnostics | A **before** status report at backup time. The log records build, UBR, edition, VM/battery detection and the user. |

## 3. Modified and removed tweaks

| Change | Why |
|---|---|
| **Removed** `NoActiveProbe = 1` (the value is now deleted) | Without the connectivity probe, Windows shows "No Internet access". The Store, Xbox app, MS-account sign-in and some launchers then refuse to go online. |
| `network.bat` moved behind the **network-tweaks** option (still on by default) | It unbinds File and Printer Sharing. That is now visible and can be unticked. |
| `SensorService` moved from Default to the opt-in `NoSensors` group | Keeps laptops and tablets working (auto-rotate, adaptive brightness). |
| `SupportedBuilds`: now 26100, 26200, 26300, 28000 | 22000, 22621 and 22631 are out of servicing (Microsoft release information). |
| Advanced page split into two pages | AME limit of 4 options per page ("checkbox page must not have more than 4 options"). |
| Restore.ps1 extended | Re-adds capabilities and runs `Tweaks.ps1 -Mode Undo -All -IncludeDefaultProfile`. |
| **Removed** `fsutil behavior set disableencryption 1` (stability audit) | It disabled EFS, so EFS-encrypted files became unreadable, with no performance benefit. |
| Computer rename skipped on domain-joined and Entra ID-joined PCs (stability audit) | Renaming breaks the domain trust relationship or the device identity in Intune. |
| New browser safety gate `Check-Browser.ps1` (stability audit) | Runs before Edge is removed. If no other browser is installed (a failed download, or "Install a Browser" unticked), the playbook **stops** so the PC is never left without a browser. |
| Installer downloads retried 3 times; the VC++ download must carry a valid Microsoft signature (stability audit) | Fewer failed installs on flaky networks; a tampered VC++ download is never run. |
| Restore point step hardened (stability audit) | Shadow storage is set up before protection is enabled; a failed Enable no longer aborts the attempt; the label has no `:`; errors are logged in full (type, HRESULT, error id, inner exceptions). On failure the playbook writes `C:\AmethystBackup\RestorePoint-Diag.txt`. New stand-alone `RestorePoint-Diag.ps1`. |
| `Amethyst-Tweaks.cmd` converted to CRLF line endings (stability audit) | cmd.exe can miss `goto`/`call` labels in LF-only batch files. |

Everything from v1.0.4 and the earlier lightweight pass is unchanged: the boot-loop fixes, the backup/restore point, SysMain on by default, Defender/Firewall/UAC/Update kept, and the svchost grouping option.

### Deliberately NOT added (researched and rejected)

| Tweak | Reason |
|---|---|
| Disable VBS / Memory Integrity / Spectre mitigations | Weakens security. Some anti-cheats (Vanguard, FACEIT) require or check these. |
| Disable memory compression, page file, SysMain by default | Increases real memory pressure and paging, so idle RAM looks lower while the system gets slower. |
| Disable fullscreen optimizations globally | Outdated. On Windows 11 the flip-model path is equal or better; the catalog enables windowed-game optimizations instead. |
| `NetworkThrottlingIndex = 0xFFFFFFFF`, Nagle/TcpAckFrequency, `Win32PrioritySeparation`, MMCSS "Games" priorities | Folklore: no reproducible gain on current builds, and some add latency or CPU cost. |
| `bcdedit disabledynamictick / useplatformclock` | Can worsen timer precision and break sleep. These are boot-configuration changes, which the playbook avoids. |
| `DisablePagingExecutive`, `LargeSystemCache` | No benefit on 64-bit systems with enough RAM. |
| DISM `/ResetBase`, reserved storage off, deleting `SoftwareDistribution` | Breaks update uninstall, or makes updates fail on low disk space. |
| Writing `ConfigureStartPins` directly to the registry (to empty the pins) | Admins report that on 25H2 the Start menu stops opening when this value is written directly. Only the official MDM/GPO route is safe. |
| Disabling WpnUserService, UnistoreSvc/UserDataSvc, TabletInputService, Xbox services, Windows Hello, IP Helper | They break the notification center, Settings pages, the emoji panel and IME, gaming, sign-in, or Xbox networking (Teredo). |

## 4. Start menu changes (option `clean-start`, plus Experimental)

| Step | What happens | Uninstalls anything? |
|---|---|---|
| `start-unpin-all` | Backs up `start2.bin`, then runs "Unpin from Start" on every pinned app for the current user. | **No.** The app stays in All apps and Search. |
| `start-no-recommendations` | No recent files, recently added apps, most-used apps or recommended websites. `HideRecommendedSection` is also set; Windows only honours it on Education/SE. | No |
| `start-shortcut-cleanup` | **Moves** (never deletes) shortcuts to missing programs on the system drive, plus OneDrive/Edge/Teams shortcuts. This applies to both the current-user and All Users Start menus. The shortcuts go to `C:\AmethystBackup\Tweaks\state\...`. | No |
| Already in the base playbook | Bing/web results off, tips/suggestions/"Iris" recommendations off, account notifications off, consumer features and silent app installs off (so Windows does not auto-pin promoted apps). | No |
| `adv-start-accessibility-shortcuts` (Advanced) | Moves the Accessibility folder shortcuts out of Start. The tools keep working from Settings and their hotkeys. | No |
| `exp-start-hide-recommended` (Experimental) | Hides the whole Recommended section on Home/Pro by marking the PC as an Education environment. Unofficial. | No |

Apps are removed only by the app-removal list (`appx.yml`), never just to hide a shortcut. Search, Settings, All apps and launching apps keep working.

Known limits:
- **Placeholder pins** for apps that are *not installed* (promotional tiles) cannot be removed by a script on current Windows 11. Microsoft blocks programmatic Start-layout changes outside MDM. Right-click each one and choose Unpin, once.
- **The unpin step only works on an English UI.** It matches the English verb "Unpin from Start". On other UI languages it reports **SKIPPED** with the reason.
- **New users** start with Windows' default pin layout, minus the removed apps.

## 5. Compatibility

| Windows 11 | Build | Status |
|---|---|---|
| 26H2 (latest GA, 2026-09-29) | 26300 | Primary target |
| 25H2 | 26200 | Supported |
| 24H2 | 26100 | Supported (minimum for some tweaks, e.g. `exp-start-hide-recommended`) |
| 26H1 (new devices only) | 28000 | Supported |

Most policies apply to Home, Pro, Enterprise and Education. Where an edition ignores a policy, Windows applies nothing and reports no error. In the status report such a tweak shows "Applied", because the value is set, even though the feature may not change on that edition. These cases are noted in the Compatibility column.

The checks the engine runs before each tweak:
- **Build range:** `MinBuild` / `MaxBuild`.
- **Required keys:** `RequireKey`, used for keys that only exist on some builds.
- **Desktop-only:** these tweaks are skipped when a battery is detected.
- **Logging:** build, UBR, edition and VM detection are written to the log.
- **Unsupported tweaks** are reported as `SKIPPED - <reason>`. A failing tweak is reported as `FAILED` (or `PARTIALLY APPLIED`, with the failed values), and the playbook continues.

## 6. Known risks and limitations

- **No benchmarks yet.** RAM and process savings are expectations only; measure them (section 8).
- **HKCU tweaks reach only some accounts:** the user who ran the playbook and the Default profile (new accounts). Other existing accounts must sign in and run `Tweaks.ps1 -Mode Apply -All`.
- **`network-tweaks` unbinds File and Printer Sharing**, which was the previous default. Untick the option if you share folders from this PC.
- **The Default profile hive may be held by AME.** If AME has the Default profile loaded at that moment, the engine logs a WARN and applies HKCU to the current user only.
- **Some changes need a restart:** a visual-effects mask change needs a sign-out, and HAGS and the timer tweak need a reboot. The playbook ends with a reboot.
- **One-time cleanups cannot be undone:** temp files, DISM component cleanup and the Delivery Optimization cache.
- **App removals are not undone by Restore.ps1.** Reinstall the apps from the Microsoft Store.
- **Both Experimental options are unofficial or unverified.** Use them in the VM first.

## 7. Rollback

| Situation | Action |
|---|---|
| Undo one tweak | Run `C:\AmethystBackup\Amethyst-Tweaks.cmd` as administrator, select the tweak, then type **U**. Or: `.\Tweaks.ps1 -Mode Undo -Id <id>` |
| Undo all catalog tweaks | `.\Tweaks.ps1 -Mode Undo -All -IncludeDefaultProfile` |
| Undo everything restorable | Elevated: `powershell -ExecutionPolicy Bypass -File C:\AmethystBackup\Restore.ps1`. This restores services, tasks, features, capabilities, network bindings, power plan, BCD description, fsutil and branding values, registry exports, and all catalog tweaks. |
| Windows does not boot | In WinRE, open Command Prompt and run `C:\AmethystBackup\Restore-Offline.cmd`. It restores service start types offline. |
| Full revert | Use the System Restore point "Amethyst before playbook" (if creation succeeded), or the VM snapshot. |

`Tweaks-Status-*.csv` and `Tweaks\history.csv` show exactly what was changed.

## 8. VM testing checklist

Setup:
1. Fresh, fully updated Windows 11 **26H2 (26300)** in a VM with **fixed RAM** (e.g. 8 GB) and 4 vCPUs. Take snapshot **A**.
2. Baseline: wait 10 minutes after sign-in. Run `Measure.ps1 -Label before` **three times**, rebooting between runs.

Apply:

3. Apply `Amethyst.OS.apbx` with the default options. Watch for any red AME error and note which step it was on.
4. After the reboot, open `C:\AmethystBackup\Amethyst-Apply.log` and search for `FAILED` and `PARTIALLY`. Every FAILED line includes the reason.
5. Open `Tweaks-Status-after.csv`. All Safe and Recommended tweaks should read Applied, One-time or Unsupported (with a reason).
6. Run `Measure.ps1 -Label after` three times, then compare: `Measure.ps1 -Compare before.json,after.json`. Count **in-use and committed** memory, processes, services and svchost count as the result. A drop in standby memory is not a saving.

Functional checks:

7. Every item must still work:
   - Brave (if chosen): `brave://policy` lists the Amethyst policies; there is no Rewards/Wallet/VPN/Leo UI; `brave.exe` exits after the last window closes; Brave updates from About Brave.
   - Start opens and is empty; All apps lists the apps; Search finds apps and Settings.
   - Settings opens.
   - Windows Update scans and installs; the Microsoft Store installs an app; the Xbox app signs in.
   - Defender real-time protection is on; Firewall is on; UAC prompts.
   - Network shows "Internet access" (the NoActiveProbe fix).
   - Audio plays.
   - Sleep / restart / shutdown work.
   - WinRE boots: Settings > Recovery > Advanced startup.
   - Explorer: the right-click menu opens directly in classic form, Home is gone, and there are no recent files.
   - Game Bar (Win+G) opens; a controller is detected.
   - Taskbar right-click > End task works.

Rollback:

8. Run `Amethyst-Tweaks.cmd`, undo `exp-classic-context-menu`, and restart Explorer. The Windows 11 menu should be back.
9. Run `Restore.ps1`, then reboot. Compare the result with snapshot A: a Status report should show almost everything NotApplied. The exceptions are one-time cleanups and removed apps.
10. Re-apply with **all Advanced options**:
    - Check device manager for missing devices and that network discovery is off.
    - On a desktop VM, check that hibernation is off.
11. Re-apply with **Experimental**: Start should have no Recommended section, and it must still open after a reboot and after a Windows Update.
12. Repeat steps 3 and 7 on **25H2 (26200)** and **24H2 (26100)** if possible.
13. Gaming: in the VM the GPU is virtual, so HAGS has no effect there. On bare metal, compare frame times with PresentMon or CapFrameX, same game and scene, 3 runs before and after.

Stability-audit checks:

14. Restore point: in `Amethyst-Apply.log`, the `[RestorePoint]` lines must end with `APPLIED System Restore point created`. If they do not, send `C:\AmethystBackup\RestorePoint-Diag.txt`. Also run `RestorePoint-Diag.ps1 -TryCreate` from an elevated PowerShell and send its report.
15. Browser gate: on snapshot A, untick "Install a Browser" (with no other browser installed). The playbook must stop at "Checking that a browser other than Edge is installed", and Edge must still be present.
16. Rename: on a normal VM the PC is renamed to Amethyst-PC. On a domain-joined test VM, the log shows `SKIPPED: PC is domain or Entra ID joined`.
17. VC++: the log shows `Signature: Valid CN=Microsoft Corporation...` and `Installed, exit code 0` (or 1638/3010) for both runtimes.
