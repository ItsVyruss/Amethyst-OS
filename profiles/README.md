# Amethyst add-on profiles

> **Merged in v1.0.8.** Every profile below is now an option on the EXTRAS pages of the main `Amethyst.OS.apbx`; no separate download is needed. These folders stay in the repository for reference and so v1.0.7 installs can still be rolled back.


Small, separate playbooks (`.apbx`) that sit on top of Amethyst OS (or stock Windows 11). Each one:

- is its own playbook (its own `Name` and `UniqueId`), so Amethyst Toolkit imports and rolls it back on its own and never mistakes it for the official Amethyst playbook;
- only uses `!registryValue` actions, which Amethyst Toolkit backs up and rolls back (History > Roll back);
- has an **Apply / Undo** choice. Undo deletes the values again (= Windows default), for AME Wizard users who have no automatic rollback;
- sets nothing that the main playbook or its tweak catalog also sets (checked: no overlapping values).

Built files: `dist/profiles/Amethyst-<profile>.apbx`. They are 7z archives with password `malte`, like every AME playbook.

Supported builds: Windows 11 24H2 (26100), 25H2 (26200), 26H2 (26300) and 26H1 (28000), the same as the main playbook.

Status: **static validation only**. Nothing was applied on a real or virtual Windows machine while building these profiles. Each tweak below says how to verify it.

---

## Amethyst - Explorer and Startup Responsiveness (`Amethyst-Explorer-Startup.apbx`)

| # | Location | Windows default | Applied value | Expected benefit | Drawback | Evidence |
|---|---|---|---|---|---|---|
| 1 | `HKCU\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell` `FolderType` (REG_SZ) | absent (automatic folder type discovery) | `NotSpecified` | Big mixed folders, such as Downloads, open without the "Working on it..." delay. Explorer no longer samples every file to pick a Pictures/Music/Videos template. | Folders keep the General layout and don't switch to picture or music columns automatically. You can still set it per folder in Properties > Customize. | Consistent community reports ([Windows Latest](https://www.windowslatest.com/2024/03/04/windows-11-can-open-big-folders-in-file-explorer-faster-if-you-turn-off-folder-discovery/), [Neowin](https://www.neowin.net/news/these-two-default-windows-11-features-could-be-making-your-pc-performance-slow/), [Pureinfotech](https://pureinfotech.com/speed-up-folder-browsing-file-explorer-windows-11/)); not a documented Microsoft setting. |
| 2 | `HKCU\Software\Policies\Microsoft\Windows\Explorer` `DisableThumbsDBOnNetworkFolders` (DWORD) | absent | `1` | No hidden thumbs.db files are written on network shares, so no "file in use" errors when renaming or deleting NAS folders, and less SMB traffic. Network thumbnails still show. | None for local disks. | Documented Group Policy "Turn off the caching of thumbnails in hidden thumbs.db files" ([Microsoft Policy CSP - ADMX_Thumbnails](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-thumbnails)). |
| 3 | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize` `WaitForIdleState` (DWORD) | absent (startup apps wait for idle) | `0` | Startup apps (Run key, Startup folder) start without waiting for the PC to go idle. The main playbook already removes the fixed delay (`StartupDelayInMSec = 0`). | More apps compete for the disk right after sign-in, so a slow HDD may feel busier for a few seconds. | Community-documented ([Windows Latest](https://www.windowslatest.com/2026/11/13/your-pc-isnt-slow-to-start-windows-11-is-quietly-holding-your-apps-back-on-purpose-and-one-tweak-cut-a-users-wait-from-2-5-minutes-to-30-seconds/), [ElevenForum](https://www.elevenforum.com/t/enable-or-disable-delay-of-running-startup-apps-in-windows-11.9144/latest)); not a documented Microsoft setting. Reported gains vary widely. |
| 4 | `HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer` `NoResolveSearch` (DWORD) | absent (searches the drive) | `1` | When a shortcut's target was moved or deleted, Windows no longer searches the whole drive before giving up, a search that can freeze Start or Explorer for seconds. The shortcut fails at once and offers to delete itself. | Shortcuts to moved files are no longer re-pointed automatically. | Group Policy "Do not use the search-based method when resolving shell shortcuts" (Start Menu and Taskbar; [Microsoft TechNet](https://msdn.microsoft.com/en-us/library/cc939469(v=technet.10)), [Policy CSP - ADMX_StartMenu](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-startmenu)). |
| 5 (optional, unchecked) | `HKCU\Software\Policies\Microsoft\Windows\Explorer` `DisableThumbnailsOnNetworkFolders` (DWORD) | absent | `1` | Explorer no longer reads every image or video over the network to draw thumbnails, so slow NAS or VPN folders browse faster. | Network folders show file-type icons only. | Group Policy "Turn off the display of thumbnails and only display icons on network folders" ([Policy CSP - ADMX_Thumbnails](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-thumbnails)). |

**Reversibility:** all are reversible (Toolkit rollback, or Undo). Explorer picks up 1, 2, 4 and 5 after `explorer.exe` restarts or you sign out; 3 takes effect at the next sign-in.

### Test instructions
1. **VM snapshot first.** Then import the profile in Amethyst Toolkit and check that the Inspect view lists 12 actions: a status line plus 5 registry values for Apply (one of them optional), and the same for Undo. The Undo ones are skipped by condition.
2. Apply with **Apply** selected, then sign out and back in.
3. Check each value:
   ```powershell
   Get-ItemProperty 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell' FolderType
   ```
   ```powershell
   Get-ItemProperty 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' DisableThumbsDBOnNetworkFolders
   ```
   ```powershell
   Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize' WaitForIdleState
   ```
4. **Folder speed.** Put about 3,000 mixed files (images, videos, documents) in a folder. Time the first open before and after applying (sign out between runs to clear Explorer's cache). It should open without the green "Working on it..." bar.
5. **Startup speed.** Add a test entry to the Startup folder (for example a shortcut to `notepad.exe`). Measure the seconds from the desktop appearing to Notepad opening, before and after.
6. **Broken shortcut.** Make a desktop shortcut to a test file, move the file to another folder, then open the shortcut. A "problem with shortcut" message appears at once instead of a search.
7. **Rollback.** Toolkit History > Roll back, or run the profile again with Undo. All profile values are gone. Other values in the same keys, such as other Explorer policies, are untouched.

---

## Amethyst - Quiet Desktop (`Amethyst-Quiet-Desktop.apbx`)

| # | Location | Windows default | Applied value | Expected benefit | Drawback | Evidence |
|---|---|---|---|---|---|---|
| 1 | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer` `NoNewAppAlert` (DWORD) | absent (prompt shown) | `1` | No "You have new apps that can open this type of file" prompt after installing an app. The current default app stays. | New apps must be made default in Settings > Apps > Default apps. | Group Policy "Do not show the 'new application installed' notification" (Windows Components > File Explorer; [TenForums](https://www.tenforums.com/tutorials/4171-new-app-installed-notification-enable-disable-windows-10-a.html), [Netwrix](https://docs.netwrix.com/docs/endpointpolicymanager/troubleshooting/startscreentaskbar/windows10disablenotification)). |
| 2 | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer` `NoInternetOpenWith` (DWORD) | absent | `1` | Opening a file with an unknown extension no longer asks a Microsoft web service for an app. The local "Open with" list still appears. | No automatic app suggestion for unknown file types. | Group Policy "Turn off Internet File Association service" (Internet Communication Management; in the DISA STIG: [V-15674](https://stigviewer.com/stig/windows_8/2014-01-07/finding/V-15674)). |
| 3 | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Task Scheduler\Maintenance` `WakeUp` (DWORD) | absent (Control Panel setting, usually wake allowed) | `0` | Automatic Maintenance no longer wakes a sleeping PC at night. Maintenance itself (TRIM, component updates, scans) still runs whenever the PC is on and idle. | Maintenance may run while you use the PC instead of at night. It still waits for idle. | Group Policy "Automatic Maintenance WakeUp Policy" ([Policy CSP - ADMX_msched](https://learn.microsoft.com/windows/client-management/mdm/policy-csp-admx-msched), [Microsoft: desktop wakes up unexpectedly](https://learn.microsoft.com/en-us/troubleshoot/windows-client/setup-upgrade-and-drivers/desktop-wakes-up-unexpectedly-from-sleep-hibernation)). The Amethyst power plan already blocks wake timers on AC; this also covers battery and other plans. |
| 4 | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search` `PreventIndexOnBattery` (DWORD) | absent (indexes on battery) | `1` | The search indexer pauses on battery and resumes on AC: less background CPU and disk use on laptops. No effect on desktops or when the Windows Search service is off. | Files added on battery appear in search after plugging in. | Group Policy "Prevent indexing when running on battery power to conserve energy" (Windows Components > Search; [ADMX reference](https://admx-offsec-nl.pages.dev/policy/windows/windows-components/search/prevent-indexing-when-running-on-battery-power-t/), [Winaero](https://winaero.com/disable-search-indexing-battery-windows-10)). |
| 5 (optional, unchecked) | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced` `EnableSnapAssistFlyout` (DWORD) | absent (on) | `0` | No snap-layout pop-up when the mouse rests on a maximize button. | You use Win+Z or drag to screen edges to snap instead. | The Settings > System > Multitasking switch "Show snap layouts when I hover over a window's maximize button" ([NinjaOne](https://www.ninjaone.com/blog/how-to-enable-or-disable-windows-11-snap-layouts/), [ElevenForum](https://www.elevenforum.com/t/enable-or-disable-snap-layouts-for-maximize-button-in-windows-11.61/post-606034)). |

**Reversibility:** all are reversible (Toolkit rollback, or Undo). Policies 1 to 4 apply at once or after a restart; 5 after Explorer restarts or you sign out.

### Test instructions
1. **VM snapshot first.** Import the profile and check that Inspect lists 12 actions (6 Apply, 6 Undo). Apply with **Apply**, and optionally tick the snap option.
2. Check the values:
   ```powershell
   Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer' NoNewAppAlert
   ```
   ```powershell
   Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer' NoInternetOpenWith
   ```
   ```powershell
   Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Task Scheduler\Maintenance' WakeUp
   ```
   ```powershell
   Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' PreventIndexOnBattery
   ```
3. Create a file named `test.zzz` and open it. The "Open with" list appears without a Store or web suggestion.
4. Control Panel > Security and Maintenance > Maintenance shows "Allow scheduled maintenance to wake up my computer" greyed out (managed by policy).
5. **Rollback.** Toolkit History > Roll back, or Undo. All profile values are gone, and the other Windows Search and Explorer policies that the main playbook set are still there.

---

## Amethyst - Gaming Extras (`Amethyst-Gaming-Extras.apbx`)

| # | Location | Windows default | Applied value | Expected benefit | Drawback | Evidence |
|---|---|---|---|---|---|---|
| 1 | `HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR` `AllowGameDVR` (DWORD) | absent (recording allowed) | `0` | Background recording (GPU encoder plus capture buffer) stays off for **every** account, including accounts created later, and the Xbox app can't turn it back on. The main playbook only switches it off for the accounts that exist when it runs. | Game Bar Record / Broadcast and Win+Alt+R are unavailable. The Game Bar overlay, widgets, Game Mode, controllers and anti-cheat are unaffected. | Documented Group Policy "Enables or disables Windows Game Recording and Broadcasting" (GameDVR.admx). Also in the CIS and DISA STIG baselines ([STIG V-253399](https://www.stigviewer.com/stigs/microsoft_windows_11/2026-05-19/finding/V-253399), [CIS](https://www.tenable.com/audits/items/CIS_MS_Windows_11_Enterprise_Level_1_Bitlocker_Next_Generation_Windows_Security_v1.0.0.audit:9647e8ae456131a7d575eea1d4a5ee1e)). |
| 2 (optional, unchecked) | `HKCU\Software\Microsoft\GameBar` `UseNexusForGameBarEnabled` (DWORD) | on (absent or 1) | `0` | The controller's Xbox button no longer pops Game Bar over a game. | You open Game Bar with Win+G instead. | This is the Settings > Gaming > Game Bar switch "Open Game Bar using this button on a controller". |

**Reversibility:** both are reversible (Toolkit rollback, or Undo). The policy applies immediately to new captures; restart the game.

### Test instructions
1. **VM snapshot first.** Then import the profile and apply it with **Apply**. Optionally tick the controller option.
2. Check the policy value:
   ```powershell
   Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR' AllowGameDVR
   ```
   Settings > Gaming > Captures shows that recording is managed by your organisation.
3. Press Win+G: Game Bar still opens and the Performance widget works. Win+Alt+R does not start a recording.
4. Start a game that has anti-cheat (for example Fortnite or another EAC/BattlEye title) and confirm it launches normally.
5. **Rollback.** Toolkit History > Roll back, or Undo. The value is gone and recording works again.

---

## Amethyst - Lean Background (`Amethyst-Lean-Background.apbx`)

Turns off background services that have nothing left to serve on Amethyst OS. It only changes service startup types: the Toolkit records every change and can roll it back, and services that don't exist on a build are skipped and shown as skipped. Ratings are from Microsoft's service guidance ([Optimize services, Windows IoT Enterprise](https://learn.microsoft.com/en-us/windows/iot/iot-enterprise/optimize/services)). Per-user services are disabled through their template, as Microsoft documents in [Per-user services in Windows](https://learn.microsoft.com/en-us/windows/application-management/per-user-services-in-windows). Changes take effect after a restart.

| Option | Services | Microsoft rating | Windows default -> applied | What stops working | Expected benefit |
|---|---|---|---|---|---|
| Contacts, mail and calendar data (**checked**) | `PimIndexMaintenanceSvc`, `UnistoreSvc`, `UserDataSvc` (per-user) | OK to disable | Manual (3) -> Disabled (4) | Contacts in the Share window and in search results; third-party Store apps that read Windows contacts or calendars. The apps that normally use them (People, Mail/Calendar, Outlook) are already removed by Amethyst OS. | Up to 3 per-user service instances that no longer start. Not measured; check with `Measure-Amethyst.ps1`. |
| Diagnostics (unchecked) | `DPS`, `WdiServiceHost`, `WdiSystemHost` | Don't disable | Automatic / Manual / Manual -> Disabled | Troubleshooters, "Diagnose" for network problems, low-memory and low-disk detection, the boot-time event that `Measure-Amethyst.ps1` reads. | DPS is always running (one service, a few MB). The hosts only start when a problem is detected. |
| Game DVR user service (unchecked) | `BcastDVRUserService` (per-user) | OK to disable | Manual (3) -> Disabled (4) | Game Bar record, broadcast and screenshot. Overlay, widgets, Game Mode, controllers and anti-cheat keep working. | One per-user service that no longer starts while a game runs. |
| Lock screen widgets + app Resume (**checked**) | policy `Dsh\DisableWidgetsOnLockScreen = 1` (HKLM); `CrossDeviceResume\Configuration\IsResumeAllowed = 0` (HKCU) | Documented policy ([Policy CSP NewsAndInterests](https://learn.microsoft.com/windows/client-management/mdm/policy-csp-newsandinterests)); Settings > Apps > Resume toggle | absent -> set | Weather and other cards on the lock screen; continuing phone apps on the PC | Targets `MicrosoftStartFeedProvider.exe`, `WidgetService.exe` and `CrossDeviceResume.exe`, which were still running in the 1.0.8 VM list. Not yet confirmed that the processes stop; some sources say Resume's process can start anyway. |
| Clipboard history (unchecked) | `cbdhsvc` (per-user) | OK to disable | Manual (3) -> Disabled (4) | Win+V history, pinned clips, clipboard sync. Plain copy/paste keeps working. | 1 process (about 5 MB private in the VM list). |
| Windows Health and Optimized Experiences (unchecked) | `whesvc` | No Microsoft guidance; local performance/power/thermal trace collection, no security role ([overview](https://www.thewindowsclub.com/windows-health-and-optimized-experiences-service)) | Automatic (2) -> Disabled (4) | Local performance traces Windows uses for troubleshooting | 1 process (about 7 MB private in the VM list). |
| Xbox Live + IP Helper (unchecked) | `XblAuthManager`, `XblGameSave`, `XboxNetApiSvc`, `iphlpsvc` | OK to disable (Xbox: "Should be disabled" for IoT) | Manual / Automatic -> Disabled | Xbox app, Game Pass, Xbox sign-in in Store games (e.g. Minecraft Bedrock), cloud saves, party chat, IPv6 tunnels some VPNs use. Controllers keep working (`XboxGipSvc`, `GameInputSvc` untouched). | Small: the Xbox services only start for Xbox games; `iphlpsvc` shares an svchost. |

**Undo** sets every service back to its Windows default (`DPS`, `whesvc` and `iphlpsvc` Automatic, the others Manual) and deletes the two registry values. Toolkit rollback restores the exact previous values.

**Interaction with Amethyst OS 1.0.8:** the main playbook sets the three diagnostics services to their Windows defaults. If you re-run Amethyst OS after applying this profile with the diagnostics option, apply this profile again. Nothing else overlaps.

### Test instructions
1. **VM snapshot first.** Run the baseline: `powershell -ExecutionPolicy Bypass -File .\Measure-Amethyst.ps1 -Label before`. It waits until the PC has been up for 10 minutes, then samples for 60 s.
2. Import and apply the profile with the options you want, then restart.
3. Check the services:
   ```powershell
   Get-Service PimIndexMaintenanceSvc*,UnistoreSvc*,UserDataSvc*,DPS,WdiServiceHost,WdiSystemHost,BcastDVRUserService* | Format-Table Name,Status,StartType
   ```
   The selected ones are Stopped and Disabled. Per-user copies have a suffix such as `_1a2b3`.
4. Run `Measure-Amethyst.ps1 -Label after` under the same conditions. Then run `Measure-Amethyst.ps1 -Compare before.json,after.json`. The compare lists exactly which services stopped running.
5. **Function checks:** Start search finds apps and settings; the Share window opens; with the Game DVR option, Win+G still opens Game Bar; Windows Update, Windows Security and the network all work.
6. **Rollback.** Toolkit History > Roll back, or Undo. Restart; the services are back at their Windows defaults.

---

## Investigated and NOT added (with reasons)

Popular tweaks from tweak lists, checked against the requirements (evidence, no security loss, nothing breaks):

| Tweak | Why not |
|---|---|
| `Win32PrioritySeparation` changes (e.g. 0x26 / 0x28) | No measured benefit over the Windows client default (short, variable quanta with foreground boost). Changes how every process is scheduled. |
| `NetworkThrottlingIndex = 0xFFFFFFFF`, `TcpAckFrequency`, `TCPNoDelay`, Nagle off | Generic TCP tweaks. The throttling index only affects multimedia-class traffic during MMCSS playback. Nagle / ACK changes only matter for some old TCP games and add packets for everything else. |
| MMCSS "Games" task Priority / GPU Priority / Scheduling Category | Repeated across tweak lists with no reproducible measurements. Amethyst already sets the documented `SystemResponsiveness`. |
| `bcdedit useplatformtick` / `disabledynamictick` / `useplatformclock` | Benchmarks show no gain on modern hardware. `useplatformclock` (forced HPET) measurably **increases** timer overhead. Boot configuration changes also can't be rolled back by the Toolkit. |
| Disable Memory Integrity (HVCI) / VBS | Measurable gaming gain (a few %), but it is a core security feature. Excluded by your requirements. |
| Disable memory compression | Compression keeps working sets in RAM instead of the page file. Turning it off lowers the "compressed" number but causes more paging under pressure. |
| `LargeSystemCache = 1`, `DisablePagingExecutive = 1`, `NtfsMemoryUsage = 2` | Server-era settings. They take RAM from applications or have no effect on 64-bit Windows 11 desktops. |
| `GameDVR_FSEBehaviorMode = 2` (fullscreen optimizations off globally) | Disables flip-model presentation, which Amethyst's "Optimizations for windowed games" relies on, and can increase latency in borderless games. |
| Multiplane overlay off (`OverlayTestMode = 5`) | A workaround for specific NVIDIA flicker bugs, not a performance tweak. It removes MPO's power and latency benefits. |
| Teredo / IP Helper (`iphlpsvc`) off | Breaks Xbox Live multiplayer and party chat ("Teredo is unable to qualify"). |
| More services to Manual/Disabled (TrkWks, PcaSvc and so on) | Already covered by the main playbook's service groups. The remaining Automatic services are needed for networking, security, audio, input or updates. |
| `HKCU\...\BackgroundAccessApplications\GlobalUserDisabled = 1` | It was in the main playbook. It **removed** background work for every Store app (notifications, sync, alarms), so it was taken **out** in 1.0.7 (see the changelog). |
| "Suggested" notification toggle (`Windows.SystemToast.Suggested`) | Sources disagree about which key the Settings switch uses (`SmartOptOut` vs `Suggested`). Not added, so no key is guessed. |
| `NoResolveTrack` (tracking-based shortcut resolution off) | Microsoft's old documentation contradicts itself on the effect. Amethyst already sets the link-tracking service (TrkWks) to manual. |
| `KeyboardDelay` / `KeyboardSpeed` | Windows already defaults to the fastest repeat rate. Undo would have to guess the user's old string value. |
| Store auto-updates off, Defender CPU limit, reserved storage off | They affect app security updates, security scanning or update reliability. Excluded by your requirements. |
| Explorer window preloading off | Only in Insider builds (26220+), and sources disagree on the registry value name (`ShouldPrelaunchFileExplorer` vs `PreloadFileExplorer`). Not added, so no key is guessed. |
| `NPSMSvc` (Now Playing), `cbdhsvc` (clipboard), `UdkUserSvc` (shell), `TabletInputService` (touch keyboard / emoji panel), `camsvc` (app permission checks) | Small, always-on, and they power visible features: media controls, Win+V, Start/taskbar, the emoji panel and IME, camera/microphone privacy prompts. Microsoft gives no guidance or rates them OK only for single-purpose IoT devices. |
| Store, account and update services (`AppXSvc`, `ClipSVC`, `InstallService`, `LicenseManager`, `TokenBroker`, `wlidsvc`, `NcbService`, `BITS`, `DoSvc`, `wuauserv`) | Rated "OK to disable" only for locked-down IoT devices. On a PC they break the Microsoft Store, sign-in, Xbox, or Windows Update. |
| Xbox services (`XblAuthManager`, `XblGameSave`, `XboxNetApiSvc`, `XboxGipSvc`), `iphlpsvc` | Needed for Xbox app / Game Pass, cloud saves, controllers and party chat. They are manual or trigger-started, so they cost nothing at idle. |
| `RmSvc`, `WlanSvc`, `bthserv`, `Audiosrv`, `Wcmsvc`, `NlaSvc` | Airplane mode, Wi-Fi, Bluetooth, audio and networking. Excluded by your requirements. |
| More scheduled tasks | Amethyst already disables about 100. The rest are Windows Update, servicing, Defender, licensing, maintenance and recovery tasks. |
| More app removals | Amethyst already removes about 60 inbox apps. The rest (Store, Xbox, Photos, Calculator, Notepad, Terminal, Snipping Tool) are needed or used. |
| Pagefile, memory compression, standby list, SysMain off | Memory-management features. Turning them off only changes what Task Manager reports; under load it causes more paging. SysMain stays an opt-in on the main playbook's Advanced page. |
| A separate "Network" profile | After removing duplicates, unsupported settings and generic TCP tweaks, no evidence-backed changes were left. The RAM and process work is in Lean Background and the 1.0.8 main playbook. |
