# Amethyst playbook: audit, fixes and VM test plan (v1.1)

**Build:** `dist/Amethyst-1.1.apbx`. It is a 7z archive with password `malte`, as the AME docs specify. It contains `playbook.conf`, `playbook.png`, `Configuration/`, `Executables/` and `Images/`.
**Unchanged originals:** `_original/` (not included in the `.apbx`).
**Syntax reference:** the AME Wizard documentation at docs.amelabs.net (formerly docs.ameliorated.io).

> **What was and was not tested.** I validated the playbook statically: YAML parsing, action and parameter names, required fields, enum values, referenced files, options and registry hives. I parse-checked every PowerShell script and dry-ran `Services.ps1` and `Tasks.ps1` read-only on Windows build 26300. I did **not** run the playbook on Windows. A clean static check does **not** prove there is no boot loop. Use the checklist at the end in your VM.

---

## 1. Most likely causes of the reported problems

### Boot loop / "Undoing changes" loop
| # | Cause | Where | Fix |
|---|---|---|---|
| 1 | `fsutil behavior set disablecompression 1`. Windows servicing stores the WinSxS manifests NTFS-compressed. With compression disabled, cumulative updates fail and roll back on every reboot. | ntfs.yml | Removed. The task now sets the default (`0`) explicitly, which also repairs PCs where an older build already changed it. |
| 2 | `!systemPackage Microsoft-Windows-Internet-Browser-Deployment` removed a CBS package from the component store. This breaks later updates, `DISM /RestoreHealth` and in-place repair, and can cause update-rollback loops. | components.yml | Removed. The IE files and registry cleanup stay. |
| 3 | Low-level drivers were disabled by default: `bam`, `dam` (system-start drivers), `PRM` (firmware runtime), `CompositeBus`, `umbus`, `acpipagr`, `AcpiPmi`, `acpitime`, `WmiAcpi` and `CldFlt` (filesystem filter). | services.yml | `PRM` is removed entirely. The others moved to an **opt-in, unchecked** "Advanced" page. |
| 4 | `DisplayVersion` was overwritten with "Amethyst". Windows Update, feature-update targeting and in-place repair setup read this value. | branding.yml | Removed. |
| 5 | Recovery tasks were disabled: `VerifyWinRE`, `RegIdleBackup` and `Chkdsk\ProactiveScan`. | scheduled.yml | These now stay enabled. |
| 6 | There was no rollback path if Windows stopped booting. | – | New **WinRE offline rollback** (`Restore-Offline.cmd`) plus a verified restore point. See section 4. |

### "Feature can't be applied" errors
| Cause | Where |
|---|---|
| `!writeStatus` is not a documented tag (the documented one is `!status`). Any task using it could fail to load completely: features, software, TB, branding, wallpaper and components. | 6 files |
| `!writeStatus {status: …}` was written without the colon, which makes it an invalid tag. The whole wallpaper task failed. | wallpaper.yml |
| `!cmd` and `!powerShell` **do not wait by default**. The wallpaper scripts started before `xcopy` had copied the image. | wallpaper.yml |
| The wallpaper `!powerShell` command contained `"` characters. AME wraps the command in `-C "…"`, so the quoting broke. | wallpaper.yml |
| Some services were deleted and then later changed, which always fails: `edgeupdate` and `OneSyncSvc`. | components → services |
| Some tasks were deleted and then later disabled, which always fails: `StartupAppTask`, `MapsToastTask`, `UsbCeip` and `Consolidator`. Two tasks were deleted twice. | files → scheduled |
| Services or tasks that do not exist on every build or PC: WSAIFabricSvc, CloudBackupRestoreSvc, intelpmt, Telemetry, NVIDIA services, La57Cleanup, SettingSync, Sustainability and others. There were also typos: `ReFsRedupSvc` and `sSyncedImageDownload`. | services, scheduled |
| NVIDIA `sc.exe stop/config` returned 1060 on every PC that does not have those services. | components.yml |
| DISM returns 3010 ("restart required") on success. PowerShell 2.0 has been removed from newer builds. | features.yml |
| Software was downloaded to `%temp%` running as TrustedInstaller, but the installer was run from `%temp%` as the user, which is a different folder. VC++ exit codes 3010 and 1638 counted as failures. | software.yml |
| Helium and LibreWolf could be selected but had **no install actions and no images**. | playbook.conf / software.yml |
| `option: "ui"` pointed to an option that does not exist, so those 3 tweaks never ran. | registry.yml |
| `UniqueId` was missing. The AME docs list it as a required field. | playbook.conf |
| `currentuserElevated` was spelled with the wrong case. | registry.yml |

## 2. Summary of every important fix

**New helper scripts** (in `Executables/`). Every item is reported as `APPLIED`, `ALREADY`, `SKIPPED (not present on this build/hardware)` or `FAILED`. Results are written to `%SystemDrive%\AmethystBackup\Amethyst-Apply.log`. If anything fails, AME shows an error and the summary line says `PARTIALLY APPLIED`. No errors are hidden.
- `Backup.ps1` runs first. It saves service start types, scheduled task states, optional feature states, network bindings, registry exports, the power plan, the BCD store, WinRE status and branding/fsutil values. It also creates a verified System Restore point (lifting the 24-hour throttle for this run only). If the backup fails, the playbook **halts**. If only the restore point fails, an error is shown.
- `Services.ps1` and `ServiceList.ps1` hold the service lists in one place, grouped as Default, AdvancedDrivers and AdvancedServices. Safety rails: the script never touches protected/critical services or any boot-start (Start=0) driver, refuses to run without a backup, verifies every write, and handles per-user service instances.
- `Tasks.ps1` **disables** tasks and never deletes them, so they can be restored. It checks that each task exists and verifies each change.
- `Features.ps1` checks that each optional feature exists and treats "restart required" as success.
- `Install.ps1` handles downloads and silent installs for VC++, 7-Zip, Brave, Helium and LibreWolf. It maps exit codes correctly and logs signature info.
- `PowerSaving.ps1` (opt-in) replaces `powersaving.bat`. It only changes values that already exist and records the originals.
- `Restore.ps1` is the rollback while Windows runs. `Restore-Offline.cmd` is the rollback from WinRE when Windows does not boot.

**Task files**
- `main.yml`: Software now runs right after the backup, so it installs before the NIC is re-bound and before Edge is removed. The new `power.yml` task was added.
- `registry.yml`: The whole Telemetry→Visuals block appeared twice, including killing Explorer and restarting it **elevated** twice in the middle of the run. It now appears once and Explorer is not restarted.
  - "Remove" tweaks used `operation: add`, which **created** empty keys. An empty "3D Edit" verb showed a broken context-menu entry. These now delete.
  - Fixed paths: `CurrentControlSet001`, the hive for `ToastEnabled` (it is per-user), the News & Interests CSP path, and a bogus StorageSense path.
  - `CdpSessionUserAuthzPolicy` was `1`, which enables the feature. It is now `0`.
  - `TaskbarDa` is write-protected on new builds. It is now logged instead of failing; the Dsh policy already hides Widgets.
- `branding.yml`: Removed the `DisplayVersion` change. The volume label now goes through `cmd`, because `!run` does not document `%var%` expansion.
- `components.yml`: Removed the hard-coded user SID from your own PC. Edge service deletes no longer fail on re-runs.
- `TB.yml`: Now uses native registry actions for all users and the default profile.
- `network.bat`:
  - No longer **forces 1 Gbps full duplex**, which can drop the link or cap 2.5/10 GbE.
  - No longer lowers RX/TX buffers to 256.
  - Keeps SMB *client* and IPv6 bound. "Prefer IPv4" is set instead, which is Microsoft-supported.
  - Keeps Hyper-V/VMware bridges bound.
  - Only writes properties the driver actually exposes.
  - Backs up the adapter key first.
  - Fixed the invalid `-ReceiveSegmentCoalescing Enable` value.
- `pow.bat` was never actually run before; it is now wired in.
  - It no longer deletes the built-in plans and is safe to run twice.
  - It changes plugged-in (AC) settings only; battery settings are untouched.
  - It falls back to Balanced when High performance is missing.
  - The core-parking value that was set to 100 and then immediately back to 0 is now 100.
- `EDGE.bat`: The user loop used `%~1` where it should have used `%%a`, so per-user Edge shortcuts were never deleted.
- `Wallpaper.ps1`: Now returns real exit codes and skips `_Classes` hives.

**Unused scripts removed** from `Executables/` (copies are kept in `_original/`):
- `bcd.bat` duplicated branding.
- `event.bat` was broken (its first line is the typo `etlocal`).
- `CLEANUP.bat` referenced a missing DLL.
- `powersaving.bat` was replaced by `PowerSaving.ps1`.

## 3. Removed or modified dangerous tweaks
| Tweak | Now | Why |
|---|---|---|
| `fsutil disablecompression 1` | removed (set to 0) | Breaks servicing (see above) |
| Removing the IE CBS package | removed | Corrupts the component store |
| Deleting `HKLM\SOFTWARE\Microsoft\Internet Explorer` | removed | MSHTML/WinINet settings that many apps and MMC need |
| Deleting `HKCR\xmlfile` | removed | Left `.xml` files with no handler |
| `DisplayVersion` = Amethyst | removed | Breaks Windows Update and in-place repair |
| `PRM` disabled | removed | Firmware runtime calls; no benefit |
| bam, dam, CompositeBus, umbus, ACPI drivers, WmiAcpi, CldFlt | opt-in | Missing devices, laptop power/brightness, boot risk |
| Themes, BDESVC, CloudIdSvc | opt-in | Shell degradation; BitLocker/Device Encryption; sign-in features |
| Deleting the `Clip\License Validation` task | removed | Breaks licensing of Microsoft Store apps |
| Disabling VerifyWinRE, RegIdleBackup, ProactiveScan, ScheduledDefrag | removed | Recovery, disk health, SSD re-TRIM |
| Deleting other scheduled tasks | now disables | Reversible |
| Deleting OneSyncSvc | now disables | Reversible |
| Forced NIC speed/duplex, lower buffers | removed | Link loss and packet drops |
| Unbinding IPv6 and the SMB client | replaced | Prefer IPv4; SMB client kept |
| powersaving.bat: DmaRemappingCompatible=0, EnumerationRetryCount=0, IdleTimeoutInMS=0, values created in unrelated keys | removed / opt-in | IOMMU/DMA-protection compatibility, USB enumeration, storage idle |
| Deleting the built-in power plans | removed | Not needed |
| Restarting Explorer elevated mid-run | removed | Shell ran as admin; the reboot covers it |

**Kept:** all other privacy/telemetry policies, AppX removals, Edge/OneDrive/IE file cleanup, Copilot/Recall/AI policies, background-app policy, SysMain, Spooler and WpnService disabled, DNS/LLMNR/NetBIOS policies, AFD and NIC latency tweaks, the power plan, and the visual/UI tweaks.

## 4. Rollback and recovery
- **Windows still boots:** run this in an elevated PowerShell, then reboot.
  ```powershell
  powershell -ExecutionPolicy Bypass -File C:\AmethystBackup\Restore.ps1
  ```
  Optional switches: `-AllServices`, `-ResetPolicies`.
- **Windows does not boot:** open WinRE → Troubleshoot → Advanced options → Command Prompt. Run `D:\AmethystBackup\Restore-Offline.cmd` (the Windows drive letter is often `D:` inside WinRE). This puts every service and driver the playbook can change back to its original start type. If that is not enough, use System Restore from the same menu with the restore point "Amethyst before playbook …".
- **Not reversible by the scripts:** removed AppX apps, Edge, OneDrive and IE files, the computer rename and the wallpaper. The restore point covers system files, but **not** removed apps' per-user data.
- **Re-runs:** `Original\` is only written on the first run. Later runs go to `Run-<timestamp>\`, so the true original state is never overwritten.

## 5. Features that still need VM testing (highest risk first)
1. **First reboot after applying.** Watch for a boot loop, and check that WinRE still works (`reagentc /info` shows *Enabled*).
2. **The opt-in Advanced page.** Test each checkbox on its own, with a reboot after each. The *advanced-drivers* option is the one most likely to reproduce the original boot problem on real hardware.
3. **Windows Update.** Install one cumulative update after applying, and run `DISM /Online /Cleanup-Image /ScanHealth`.
4. **AME syntax I could not confirm** in the docs. If AME rejects any of these, it will name the task that failed:
   - `handleExitCodes` used on `!powerShell` and `!cmd`.
   - `errorAction: Log`.
   - Whether `IsRequired` and `Overhaul` are honoured (both were already in your file).
5. **Restore point creation.** It may fail in a VM if System Protection is blocked; you will see an error, not silence. The log (`[RestorePoint]` lines) names the step that failed: Server edition, a `DisableSR`/`DisableConfig` policy, VSS/swprv disabled (they are re-enabled automatically), enabling protection, shadow storage, or creation. If creation fails, a WMI fallback is tried.
6. **Browser installs:**
   - Helium uses `--system-level`, a Chromium installer flag; I did not test it on Helium itself.
   - LibreWolf uses NSIS `/S`.
   - Brave uses `/silent /install`.
7. **network.bat** on your VM's NIC type. Hyper-V adapters will be SKIPPED for advanced properties; VMware e1000e counts as Intel.
8. **Edge removal on 24H2+:** Widgets, Teams and other apps that use WebView2 still work, because the `EdgeWebView` folder is kept. WebView2 will no longer auto-update, because EdgeUpdate is removed.
9. **Notifications:** With WpnService disabled there are no toasts, and Action Center is empty. This was the original intent.

## 6. Known compatibility limitations
- Supported builds are as listed in `playbook.conf`: 22000–28000. Items missing on a build are SKIPPED with a message.
- x64 only. The VC++ and browser installers are x64; `cpuArch` is not set.
- Disabling `Spooler` stops printing. Disabling `UCPD` only takes effect after a reboot.
- `ms_server` unbinding stops other PCs from accessing this PC's file shares.
- Automatic Maintenance stays disabled, which was the original intent. The weekly SSD re-TRIM therefore does not run automatically (real-time TRIM still works). Run Optimize Drives occasionally.
- Disabling EFS (`disableencryption 1`) makes files that are already EFS-encrypted unreadable until it is reverted.
- The Helium and LibreWolf images in `Images/` are simple placeholders I generated. Replace them with your own 128×128 PNGs.

## 7. VM testing checklist
1. Take a **VM snapshot** of a clean, updated install. Note the build number (`winver`).
2. Run AME Wizard with `Amethyst-1.1.apbx` and **leave the Advanced page unchecked**.
3. During the run, confirm that the backup/restore-point step succeeds. If AME stops at the first step, read `C:\AmethystBackup\Amethyst-Apply.log`.
4. When the run finishes, check that AME's error list is empty, or that every entry is explained in the log.
5. Open `C:\AmethystBackup\Amethyst-Apply.log` and look for `[FAILED]` lines and the `Summary:` lines.
6. Check that `C:\AmethystBackup\Original\` contains `services.csv`, `tasks.csv`, `services-offline.reg`, `bcd-backup.bcd` and the `.reg` files.
7. Run `Get-ComputerRestorePoint` and confirm the "Amethyst before playbook" restore point is listed.
8. **Reboot 3 times.** Each boot should reach the desktop without automatic repair.
9. Check that WinRE is still available: `reagentc /info` should show `Enabled`. Optionally boot into WinRE once with `shutdown /r /o`.
10. Check basic functionality:
    - Start menu and search open.
    - Settings opens.
    - Explorer has no OneDrive or Gallery entry, and no blank "3D Edit" context-menu item.
    - Network works.
    - The selected browser is installed.
    - 7-Zip and VC++ are installed.
    - The wallpaper and lock screen are set.
    - Dark mode is on.
11. Run `powercfg /getactivescheme` and confirm the Amethyst plan is active.
12. Check `Get-NetAdapterBinding`: IPv6 and *Client for Microsoft Networks* should still be enabled.
13. Run Windows Update and install one update, then reboot.
14. Run `DISM /Online /Cleanup-Image /ScanHealth` and `sfc /scannow`.
15. **Rollback test (online):** run `Restore.ps1`, reboot, and check that services such as SysMain and Spooler and the power plan are back to their original settings.
16. **Rollback test (offline):** revert to the snapshot and re-apply the playbook. Then boot WinRE → Command Prompt, run `<drive>:\AmethystBackup\Restore-Offline.cmd`, and confirm it boots.
17. **Advanced options:** revert to the snapshot. Enable **one** advanced option, apply, reboot 3 times, and check Device Manager for yellow warning icons. Repeat for each option.
18. Re-run the playbook on an already-applied VM. It should report mostly `ALREADY`/`SKIPPED`, with no new failures.

---

# v1.0.5 — lightweight pass (RAM / background processes)

**Build:** `dist/Amethyst-v1.0.5.apbx`. **Benchmark tool:** `dist/Measure.ps1` (also copied to `C:\AmethystBackup\` during a run).

> **No measured results yet.** Nothing in this pass was run on Windows. All the numbers below are *expected* effects based on how each component behaves, and they are **unverified** until you run `Measure.ps1` in the VM. Section C explains how.

## A. What changed

### Option tiers (playbook.conf)
| Tier | Default | Options |
|---|---|---|
| Safe | always applied | Services in the `Default` group of `ServiceList.ps1`, privacy policies, Edge/WebView background policies, Game DVR background capture off, app relaunch at sign-in off |
| Recommended | checked (each can be unticked) | `remove-background-apps`, `lean-svchost`, `disable-search-index`, `disable-printing` |
| Advanced | unchecked | `advanced-drivers`, `advanced-services`, `device-powersaving`, `advanced-sysmain`, `advanced-cdp` |
| Experimental | — | None shipped. I didn't find anything worth the risk that still produces a measurable saving. |

### Expected effect of each change (unverified)
| Change | Mechanism | Expected effect |
|---|---|---|
| Remove Widgets (`MicrosoftWindows.Client.WebExperience`) | Removes Widgets.exe, WidgetService.exe and their WebView2 child processes | Largest single saving when Widgets are active: several processes and roughly 100–250 MB committed |
| Remove CrossDevice, Copilot, BingSearch, DevHome, Family, Cortana | Removes processes that start at sign-in or after first launch | 1–4 processes; tens of MB |
| `lean-svchost` (SvcHostSplitThresholdInKB = 2 TB) | Groups services into shared svchost.exe processes again, as before Windows 10 1703 | Process count: typically −30 to −60 svchost.exe. RAM: modest (shared per-process overhead) |
| `disable-search-index` (WSearch) | Stops SearchIndexer.exe and its filter hosts | 1–3 processes; ~30–100 MB depending on index size, plus background disk/CPU during indexing |
| `disable-printing` | Stops spoolsv.exe and the print notification/workflow services | 1–2 processes; ~10–20 MB |
| Safe services: TrkWks, InventorySvc, WalletService, RetailDemo, MessagingService | Auto-start or triggered services with no use on a gaming PC | 1–3 services |
| Edge StartupBoost / BackgroundMode off | Prevents msedge.exe staying resident if an update reinstalls Edge | 0 now; prevents future regressions |
| GameDVR background capture off | No background recording buffer | GPU/RAM headroom while gaming; Game Bar still works |
| `RestartApps = 0` | Apps open at shutdown don't relaunch at sign-in | Lower post-logon process count |

### Deliberately NOT changed (and why)
- **SysMain is set back to Automatic** (Windows default). Earlier versions disabled it. Its cache is *standby* memory, which Windows hands back instantly when an app needs it, so disabling it saves no usable RAM and only slows app and game launches. It is available as an Advanced opt-out.
- **Not changed:** page file, memory compression, Defender, Firewall, UAC, Windows Update, servicing, Store, Xbox/GameInput/Gaming Services, audio, Bluetooth, WinRE, iphlpsvc (Teredo for Xbox party chat), TextInput/clipboard, WebView2.
- **CDPSvc/CDPUserSvc** stay on by default because they break Nearby Share and Phone Link. Turning them off is the Advanced `advanced-cdp` option.

### Services changed (full list: `Executables/ServiceList.ps1`)
- **Default:** everything listed in section 2 earlier in this document, plus TrkWks, InventorySvc, WalletService, RetailDemo and MessagingService. SysMain is set to **2** (Automatic).
- **NoPrinting:** Spooler, PrintNotify, PrintWorkflowUserSvc, Fax.
- **NoSearchIndex:** WSearch.
- **AdvancedSysMain:** SysMain.
- **AdvancedCDP:** CDPSvc and CDPUserSvc.

Every group goes through the same backup, rollback, safety rails and per-item logging as before. The offline (WinRE) rollback covers every group.

## B. Rollback
These are unchanged from section 4:
- `Restore.ps1` now also restores `SvcHostSplitThresholdInKB`.
- Removed apps (Widgets, Copilot and so on) can be reinstalled from the Microsoft Store. `Restore.ps1` cannot bring them back.

## C. Measurement protocol (VM)
1. Use one VM with **fixed RAM** (no dynamic memory or memory ballooning) and fixed vCPUs.
2. Install Windows, run all updates, and reboot twice.
3. Snapshot this state as **baseline**.
4. Reboot. Sign in, then don't touch the VM. Run this from an elevated PowerShell:
   `powershell -ExecutionPolicy Bypass -File Measure.ps1 -Label before`
   The script waits until the PC has been up 10 minutes, then samples 5 times over 60 seconds and reports the median.
5. Repeat step 4 two more times (`before2`, `before3`) to see run-to-run noise.
6. Apply the playbook with its default options and reboot twice.
7. Run `-Label after`, `after2` and `after3` under the same conditions.
8. Compare runs: `Measure.ps1 -Compare before.json,after.json`. Do this for each pair.
9. The results are written to `C:\Users\Public\Documents\AmethystBench\`.
10. Judge **InUseMB** and **CommittedMB** as the RAM results. Do **not** count changes in StandbyMB as savings.
11. To see the effect of a single option, revert to the snapshot and apply with only that option ticked.

## D. Extra VM checks for this pass
- Start menu search still finds apps and Settings pages (Search indexing off).
- The Widgets button and board are gone, and the taskbar has no blank button.
- Game Bar (Win+G) opens; an Xbox controller works.
- With `lean-svchost`: check Event Viewer → System for service crashes after 2–3 reboots, and check that Wi-Fi, audio and Bluetooth work.
- If you untick `disable-printing`: Print to PDF works.
- `Get-Service SysMain` shows Running/Automatic unless you chose `advanced-sysmain`.

> **v1.0.5 full rewrite:** see `AMETHYST-v1.0.5.md` for the tweak catalog, Start menu changes, rollback and the updated VM checklist.
