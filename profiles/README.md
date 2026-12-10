# Amethyst add-on profiles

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
| Separate "Memory" and "Network" profiles | After removing duplicates and unsupported tweaks, no evidence-backed changes were left for them. Amethyst's existing items already cover RAM (removed background apps, svchost grouping, optional SysMain / Search off). |
