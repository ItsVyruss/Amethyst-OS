# Amethyst OS — continuous stability audit log

**Assignment:** autonomous audit until 7:00 AM EDT on Sat 2026-12-05.

- **Time zone:** Eastern time in December is EST (UTC−5), so 7:00 EDT = **11:00 UTC = 06:00 EST on this PC's clock**. That earlier interpretation is the hard stop.
- **Final verification:** from 10:30 UTC.

**Environment:**
- No VM or sandbox is available in this session. All work is static: source review, the PowerShell parser, the playbook validator, 7z build and test, and network lookups of download sources.
- Some **read-only** host queries were used as evidence (service dependency map, `Get-ScheduledTask`). Nothing from the project ran on the host.
- Note: the host PC already has many services in a tweaked state, e.g. Themes, BDESVC, SysMain, and the ACPI/bus drivers from the Advanced group are disabled. So host values are **not** Windows defaults and were only used for dependency data.

**Release state:**
- v1.0.5 was published at 2026-12-05 03:31 UTC (on the owner's instruction "ship v1.0.5").
- Work in this log comes **after** that release and is **not published**.
- The snapshot of the released source is in `_snapshots/post-v1.0.5-2026-12-04/`.

Statuses: **Verified**, **Partially verified**, **Static review only**, **Requires Windows VM testing**, **Requires hardware testing**, **Failed**.

---

## Cycle 1 — 2026-12-04, before v1.0.5 was published
See `STABILITY-AUDIT-2026-12-04.md`. It covers 7 fixes: the browser gate, EFS, the rename join check, restore point hardening, download retries and signer check, and CRLF line endings. All are in v1.0.5.

## Cycle 2 — services and scheduled tasks (started 03:43 UTC)

Files inspected:
- `Executables/ServiceList.ps1`
- `Executables/Services.ps1`
- `Executables/Tasks.ps1`
- `Configuration/tasks/scheduled.yml`

| # | Issue | Root cause | Fix | Status |
|---|---|---|---|---|
| 2.1 | Microsoft Store **app updates disabled** for everyone: `InstallService\ScanForUpdates`, `ScanForUpdatesAsUser` and `SmartRetry` | Old task list copied from Windows 10 tweak scripts | Removed from the disable list; re-enabled when an earlier build disabled them | Static review only; requires Windows VM testing |
| 2.2 | Windows Update scheduling tasks disabled: `WindowsUpdate\Scheduled Start` and `Refresh Group Policy Cache` | Same | Same | Static review only; requires Windows VM testing |
| 2.3 | Housekeeping tasks disabled with no benefit: StateRepository `MaintenanceTasks`, `BgTaskRegistrationMaintenanceTask`, `CleanupTemporaryState` and `SetupCleanupTask` | Same | Same | Static review only; requires Windows VM testing |
| 2.4 | `PrintJobCleanupTask` and `PrinterCleanupTask` disabled even when the user keeps printing on (option conflict) | Unconditional list | Same | Static review only; requires Windows VM testing |

Reviewed with no change needed:
- The Default service group: no Automatic dependents for any entry, per the reverse dependency map of a 26300 host. On this build `stisvc` (scanners) does not depend on `ShellHWDetection`.
- Missing services (`GpuEnergyDrv`, `diagnosticshub.standardcollector.service`) are SKIPPED by `Services.ps1`.

## Cycle 3 — registry, apps and BitLocker (03:44 UTC)

Files inspected:
- `Configuration/tasks/registry.yml` (all 321 lines)
- `Configuration/tasks/appx.yml`
- `Configuration/tasks/services.yml`
- `Configuration/tasks/files.yml`

| # | Issue | Root cause | Fix | Status |
|---|---|---|---|---|
| 3.1 | **Automatic Maintenance turned off** (`Schedule\Maintenance\MaintenanceDisabled = 1`) for everyone. The comment wrongly claimed the weekly re-TRIM still runs. ScheduledDefrag (SSD re-TRIM), component store cleanup, .NET native image updates and maintenance-window update installs are all *started by* Automatic Maintenance. | Windows 10-era tweak | The value is now **deleted** (Windows default), which also repairs systems where an earlier build set it. The original is in `Original\maintenance.reg`. | Static review only; requires Windows VM testing |
| 3.2 | The BitLocker service (BDESVC, Advanced option) could be disabled on a PC that uses BitLocker or Device Encryption; only the checkbox text warned against it. | No runtime check | `Services.ps1` skips BDESVC when any volume is encrypted or encrypting (`Win32_EncryptableVolume` ProtectionStatus/ConversionStatus ≠ 0). If the state cannot be read, it is treated as encrypted (fail-safe). | Static review only; requires Windows VM testing |

Reviewed with no change (each is a design choice, flagged for the owner in the final report):
- `ToastEnabled = 0`: all toast notifications are off, including Windows Security alerts.
- `LetAppsRunInBackground = 2`: background access is force-denied for every Store app.
- `EnableNetbios = 0` and `EnableMulticast = 0` (LLMNR off): only mDNS name resolution remains on the LAN.
- `appx.yml` removes Paint, Camera, Sound Recorder and Alarms & Clock.
- The Gallery namespace deletion is not covered by `Restore.ps1`.

## Cycle 4 — tweak catalog, engine, OneDrive, features, benchmark (03:46 UTC)

Files inspected:
- `Executables/TweakCatalog.ps1` (all 57 entries)
- `Executables/Tweaks.ps1` (engine)
- `Executables/ONEDRIVE.bat`
- `Executables/Features.ps1`
- `Executables/Measure.ps1`
- `Executables/Backup.ps1`

| # | Issue | Root cause | Fix | Status |
|---|---|---|---|---|
| 4.1 | **Data safety, OneDrive.** Cloud-only placeholders were moved out of the OneDrive folder after OneDrive was killed. They then become files that can never be opened locally, even after reinstalling OneDrive. | No placeholder check | The per-user move is now a subroutine. If any file has the Offline, RecallOnOpen or RecallOnDataAccess attribute (mask `0x441000`), or the check fails, that user's OneDrive folder is left untouched and a SKIPPED line is written to `Amethyst-Apply.log`. | Static review only; requires Windows VM testing with a OneDrive account |
| 4.2 | **Rollback gap.** `Features.ps1` disables 7 features, but `Backup.ps1` recorded only 4, so `Restore.ps1` could not re-enable WorkFolders-Client, Printing-XPSServices-Features or Recall. | List not updated in v1.0.5 | Backup list now matches `Features.ps1`. PCs already backed up by v1.0.5 cannot be repaired retroactively (their original states were never recorded). | Static review only |
| 4.3 | **Rollback robustness.** Originals were persisted only after a tweak's whole value loop; an interrupted run could change values with no original on disk. | Batch save | `Save-AmOriginalValue` now persists before each write. | Static review only |
| 4.4 | `Measure.ps1 -Compare a.json,b.json` always threw when run through `powershell -File` (the documented form). | `-File` passes the list as one string | Comma-separated input is split. | Static review only |

Reviewed with no change needed:
- Catalog GUIDs, flag values, policy paths and data types.
- Default-hive load/unload (retries 5 times; on failure WARN, and it is released at the reboot that ends the playbook).
- StartupApproved handling, shortcut move/restore, Brave VPN services state.

Known limitation: `Measure.ps1` uses English performance-counter names and fails on non-English Windows. Benchmark tool only; not changed.

## Cycle 5 — option guards and the browser gate's own weak spot (03:55 UTC)

| # | Issue | Root cause | Fix | Status |
|---|---|---|---|---|
| 5.1 | `device-powersaving` says "desktops only", but `PowerSaving.ps1` never checked. On Modern Standby laptops, turning off device idle states (D3Cold, selective suspend) can stop low-power sleep (battery drain, heat). | No runtime guard | Script exits with SKIPPED when `Win32_Battery` reports a battery (same test as the engine's `DesktopOnly`). A desktop with a USB UPS that reports as a battery is also skipped (fail-safe). | Static review only; requires hardware testing (laptop) |
| 5.2 | Advanced driver group could disable WmiAcpi, acpipagr, AcpiPmi and acpitime on laptops (brightness, OEM hotkeys, thermal/idle control, wake timers). | Only the checkbox text warned | `Services.ps1` skips those four when a battery is present; CompositeBus, umbus, CldFlt, bam and dam are unchanged. | Static review only; requires hardware testing |
| 5.3 | The browser gate added in cycle 1 could halt the playbook **falsely** if an online stub installer returned before the browser was registered. | One-shot check | Re-checks every 10 s for up to 2 minutes before halting. | Static review only; requires Windows VM testing |
| 5.4 | `playbook.conf` still said 1.0.5, which would make the rebuilt local package look like the published asset | — | `<Version>1.0.6</Version>` (local, unpublished) | Verified by diff |

Tooling note: Git Bash `sed -i` strips CRLF; `playbook.conf` was restored to CRLF and diffed.

## Cycle 6 — Edge removal vs the WebView2 runtime (03:52 UTC)

| # | Issue | Root cause | Fix | Status |
|---|---|---|---|---|
| 6.1 | **WebView2 broken by the Edge removal.** `components.yml` deleted the whole `HKLM\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate` key. That key also holds the WebView2 runtime registration, `Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}` (`pv` and `location`), which the WebView2 loader uses to find the runtime. Apps built on WebView2 (Widgets, Teams, Clipchamp, many third-party apps and installers) could report "WebView2 Runtime not found". | Over-broad key deletion | Only Edge Stable's entries (`{56EB18F8-B008-4CBD-B6D2-8C97FE7E9062}` under Clients / ClientState / ClientStateMedium) are deleted now. | Static review only; requires Windows VM testing |
| 6.2 | `EDGE.bat` deleted the WebView2 uninstall entry ("Microsoft EdgeWebView" matches the `Microsoft[ ]*Edge` pattern), and also every user's `AppData\Local\Microsoft\EdgeWebView`. | Pattern too wide | WebView entries are excluded from the uninstall-key deletion (`findstr /v /i WebView`), and the per-user EdgeWebView folder is kept. | Static review only; requires Windows VM testing |

Evidence (read-only host queries):
- The registration's `location` is `C:\Program Files (x86)\Microsoft\EdgeWebView\Application`.
- `msedge.dll` in `EdgeWebView\Application\<ver>` is a **hard link** shared with `EdgeCore\<ver>`. So deleting `EdgeCore` (still done) removes only one link, and the runtime files survive.

Not fixed (design choice, see remaining issues): the `edgeupdate`/`edgeupdatem` services and the `EdgeUpdate` program folder are still removed, so **WebView2 no longer receives updates**. PCs already processed by v1.0.5 lost the registration; there, reinstall the WebView2 Evergreen runtime.

## Cycle 7 — rollback coverage, option texts, network tuning (04:00 UTC)

| # | Issue | Root cause | Fix | Status |
|---|---|---|---|---|
| 7.1 | "Desktop system tweaks" (`advanced-system`) marks its tweaks `DesktopOnly`, but its **sensor services** (NoSensors group: SensorService, SensrSvc, SensorDataService) were disabled on laptops/tablets too. That breaks auto-rotate, adaptive brightness and posture detection. | Guard missing for the service part | `Services.ps1` skips the NoSensors group when a battery is present. | Static review only; requires hardware testing (laptop/2-in-1) |
| 7.2 | `network.bat` found the NIC driver key by matching DriverDesc to InterfaceDescription. With two identical NICs, Windows appends " #2" to the description only, so the playbook either reported FAILED (error) or tuned the **other** NIC. It also applied Ethernet-only properties (WoL, EEE, interrupt moderation) to whichever adapter was up first, Wi-Fi included. | Fragile lookup | The key is now found by `NetCfgInstanceId` = the adapter's `InterfaceGuid`. Advanced properties are applied only to an active **wired** adapter (`NdisPhysicalMedium` 14 = 802.3); without one, SKIPPED. The binding step (unbind sharing/LLTD) is unchanged. | Static review only (embedded command parses; host registry layout confirmed read-only); requires Windows VM testing |

Reviewed with no change:
- `Restore.ps1`:
  - It only re-enables tasks, so it is consistent with the 2.x changes.
  - `reg import maintenance.reg` cannot bring back the deleted MaintenanceDisabled value.
  - NIC class key, bindings, feature list (4.2) and tweak originals (4.3) are all covered.
- `Restore-Offline.cmd` and the offline reg generation (uses the real ControlSet number).
- `pow.bat`: plugged-in (AC) values only; built-in plans are kept.
- `playbook.conf` option names vs YAML `option:` gates: all 26 match.

## Cycle 8 — installer helper and shared code (04:10 UTC)

| # | Issue | Root cause | Fix | Status |
|---|---|---|---|---|
| 8.1 | `Install.ps1` read `ExitCode` from a `Start-Process -PassThru` object without holding its handle. PowerShell can then return `$null`, so a **successful** install (VC++, 7-Zip, browser) was logged as "Installer exit code " = FAILED, and AME showed an error. | Known .NET/PowerShell behaviour | `$null = $p.Handle` right after start, a final `WaitForExit()`, and an explicit error if the code is still unreadable. | Static review only; requires Windows VM testing |

Reviewed with no change: `Common.ps1`, `Amethyst-Tweaks.cmd`.

---

## Final verification (06:51 UTC)

| Check | Result |
|---|---|
| PowerShell parser on all 15 `.ps1` in `Executables/` | 0 errors |
| All 38 `!powerShell` commands in the YAML (extracted and run through `ParseInput`, not executed) | 0 errors; no double quotes inside the commands |
| Embedded PowerShell in `network.bat` (3) and `ONEDRIVE.bat` (1) | 0 errors |
| Playbook validator | 0 errors, 0 warnings (65 appx, 255 registryKey, 209 registryValue, 38 powerShell, ...) |
| Encoding / line endings of every text file in `playbook.conf`, `Configuration/`, `Executables/` | all ASCII, all CRLF |
| Diff vs released v1.0.5 (`_snapshots/post-v1.0.5-2026-12-04/`) | 14 files changed; each diff reviewed and limited to the fixes above |
| Local build `dist/Amethyst.OS.apbx` (version 1.0.6) | 7z integrity test OK, 43 files. sha256 `52a6280311b24ae66f1b1fc76224e6aedba14b7a4b0390ca148af5a5b1468e95`. **Not published.** The released v1.0.5 asset is kept in the snapshot folder. |
| `dist/Measure.ps1`, `dist/RestorePoint-Diag.ps1` | refreshed from `Executables/` |

Files changed since v1.0.5:
- `playbook.conf`
- `Configuration/tasks/components.yml`
- `Configuration/tasks/registry.yml`
- `Executables/`: `Backup.ps1`, `Check-Browser.ps1`, `EDGE.bat`, `Install.ps1`, `Measure.ps1`, `network.bat`, `ONEDRIVE.bat`, `PowerSaving.ps1`, `Services.ps1`, `Tasks.ps1`, `Tweaks.ps1`

---

## FINAL REPORT

### How long the work actually ran
Active work ran from about 03:40 to 04:15 UTC (cycles 2–8). The session then **stopped at a usage limit** and resumed at 06:51 UTC for final verification and this report, which was completed at about 07:00 UTC. **No work happened between about 04:15 and 06:51 UTC, and none after this report.** The assignment was to continue until 11:00 UTC; that did not happen.

### Overall health
v1.0.6-local fixes **17** issues found after v1.0.5:
- 11 stability/servicing issues;
- 3 data/rollback safety issues;
- 3 hardware-guard issues.

Everything is **static review only**: no VM was available and nothing was run on the host. The build is internally consistent (parser, validator, encoding), but it **must not be released until the VM checklist below passes**.

### Issues fixed (all: Static review only)
| # | Severity | Short | Needs |
|---|---|---|---|
| 6.1 / 6.2 | High | WebView2 registration, uninstall entry and user data deleted with Edge | VM |
| 3.1 | High | Automatic Maintenance (TRIM, WinSxS cleanup, NGEN) was turned off | VM |
| 2.1–2.4 | High | Store app updates / WU scheduling / housekeeping tasks disabled | VM |
| 4.1 | High (data) | OneDrive cloud-only placeholders moved out and made unreadable | VM + OneDrive account |
| 8.1 | Medium | Successful installs could be reported as FAILED | VM |
| 5.3 | Medium | Browser gate could falsely halt the playbook | VM |
| 3.2 | Medium | BitLocker service could be disabled on encrypted PCs | VM with BitLocker |
| 7.2 | Medium | NIC tuning on the wrong adapter / false FAILED with two identical NICs; Wi-Fi touched | VM (+ 2-NIC hardware) |
| 5.1, 5.2, 7.1 | Medium | Laptop power saving / ACPI drivers / sensors not guarded | Laptop hardware |
| 4.2, 4.3 | Medium | Rollback gaps (features list, originals persisted late) | VM |
| 4.4 | Low | `Measure.ps1 -Compare` failed with `-File` | — |
| 5.4 | Low | Version string 1.0.6 | Verified by diff |

### Cycle 9: follow-up fixes ("fix everything", 2026-12-05 ~07:10 UTC)
| # | Was | Fix | Status |
|---|---|---|---|
| 9.1 | WebView2 stopped updating (Edge Update services, folder and tasks removed) | `edgeupdate`/`edgeupdatem`, the `EdgeUpdate` folder, the `MicrosoftEdgeUpdateTaskMachine*` tasks and `EdgeCore` (hard links shared with WebView2) are kept. Edge cannot return through them: its update registration is removed, and the documented policy `Policies\Microsoft\EdgeUpdate\Install{56EB18F8-...} = 0` blocks installing Edge Stable. | Static review only; requires Windows VM testing |
| 9.2 | PCs processed by v1.0.5 had lost the WebView2 registration | New step in `components.yml`: if the registration is missing, install the runtime with Microsoft's Evergreen bootstrapper through `Install.ps1` (Microsoft signature required). It never fails the playbook. The link was checked: 301 to a Microsoft CDN, 1.8 MB. | Static review only; requires Windows VM testing (re-apply over v1.0.5) |
| 9.3 | All notifications hidden, Defender alerts included (`ToastEnabled = 0` + WpnService disabled) | The value is deleted (default), and WpnService is set back to Automatic (2) in the Default group. Cloud push for apps stays off (`NoCloudApplicationNotification`). | Static review only; requires Windows VM testing |
| 9.4 | `LetAppsRunInBackground = 2` force-denied background work for every Store app | The policy is deleted (per-app user choice). Background-heavy apps are still removed by `remove-background-apps`. | Static review only; requires Windows VM testing |
| 9.5 | Gallery deletion not restorable | `Backup.ps1` exports the Gallery key (`gallery.reg`); `Restore.ps1` imports every export. | Static review only |
| 9.6 | `Restore-Offline.cmd` missed per-user service instances (`OneSyncSvc_xxxxx`) | `Backup.ps1` adds them to `services-offline.reg`. | Static review only |
| 9.7 | `Measure.ps1` failed on non-English Windows | Counters are read from `Win32_PerfRawData_PerfOS_Memory`/`_Processor` (language-neutral); CPU busy % comes from the idle-counter delta. The property names were confirmed with a read-only host query. | Static review only |

Verification: validator 0/0 (39 powerShell actions), all 15 `.ps1` and all 39 YAML commands parse, all files ASCII + CRLF, rebuilt `dist/Amethyst.OS.apbx` passes the 7z test. sha256 `24ad1e4d8e0d4f3bfd3130cbc83ba7244920a7e49f05f77720dde4bc17afadd5`; not published.

### Remaining issues (deliberately unchanged)
1. **NetBIOS and LLMNR off** (`EnableNetbios`/`EnableMulticast = 0`). Kept: this is standard hardening against LLMNR/NBT-NS poisoning on shared networks. Old NAS devices may then need their IP address or a DNS name.
2. **Paint, Camera, Sound Recorder and Alarms & Clock are removed** (`appx.yml`). Kept as a debloat choice; all four can be reinstalled from the Microsoft Store.
3. The root cause of the v1.0.5 "invalid parameter" restore-point error is still unconfirmed. It needs `RestorePoint-Diag.ps1` output from the VM.
4. On PCs processed by v1.0.5, the original states of WorkFolders-Client, Printing-XPSServices-Features and Recall were never recorded, so `Restore.ps1` cannot restore them there.

### Prioritised manual test list (Windows 11 26H2 VM, snapshot first)
1. Clean apply with defaults.
   - No error dialog.
   - `C:\AmethystBackup\Amethyst-Apply.log` has no FAILED lines.
   - VC++/7-Zip/browser show APPLIED (8.1).
2. After the reboot, check WebView2 and notifications:
   - `HKLM\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-...}` exists;
   - Widgets or any WebView2 app opens;
   - Edge is gone and does not come back after Windows Update / Edge Update runs (6.x, 9.1);
   - `edgeupdate` service and `MicrosoftEdgeUpdateTaskMachine*` tasks exist;
   - a test toast appears (Windows Security > run a quick scan) and `WpnService` is Running (9.3).
3. `Get-ScheduledTask` for the 11 tasks in 2.x: all Ready. `MaintenanceDisabled` is absent. "Optimize Drives" shows the schedule on.
4. Re-apply over a v1.0.5-processed VM: the tasks are re-enabled and logged; WebView2 is reinstalled (log line `Software:WebView2`) (9.2).
5. OneDrive: sign in, make a file "online-only", apply. That user's folder is SKIPPED and the file still opens.
6. BitLocker: on a VM with BitLocker on, enable `advanced-services`. BDESVC is SKIPPED.
7. Network tuning:
   - one NIC: APPLIED lines;
   - VM with 2 identical NICs: the correct key is used;
   - Wi-Fi only: SKIPPED.
8. Browser gate with the Brave stub installer: passes.
9. Run `Restore.ps1`: services, tasks, the 7 features and tweaks are restored; check the log.
10. Hardware (laptop): `device-powersaving`, `advanced-drivers` and `advanced-system` are each SKIPPED for the battery and sensor items; rotation and brightness still work.
11. `Restore-Offline.cmd` from WinRE after the Advanced options.
12. `Measure.ps1` on a non-English Windows VM produces numbers (9.7).

### Cycle 10: restore point failure asks the user (owner decision, 2026-12-05)
`Backup.ps1` shows a Yes/No window (WScript.Shell Popup, topmost, 10-minute timeout) when Windows refuses the restore point. **Yes** = continue (exit 0, WARN in the log). **No** = stop (exit 1 -> `PIS.yml` halts; nothing has been changed yet). No answer or no desktop = continue, so the run can never hang. AME documents no prompt action, and `!powerShell` runs with -NonInteractive, so a message box is the only way to ask. The cause of the refusal is still open (remaining issue 3). Static review only; requires Windows VM testing.

### Cycle 11: optimization expansion (2026-12-10, 00:10-00:30 EST)
- **Main playbook:** pow.bat gains boost mode Aggressive, boost policy 100% and EPP 0 (AC only). Background apps: `GlobalUserDisabled`/`BackgroundAppGlobalToggle` are now deleted instead of forced off (same breakage as 9.4). Version 1.0.7.
- **New add-on profiles** `profiles/Explorer-Startup` and `profiles/Gaming-Extras`: separate Name/UniqueId, registry-only (Toolkit-reversible), Apply/Undo, no value overlaps with the main playbook (grep-checked). Evidence and test steps are in `profiles/README.md`. Rejected tweaks and the reasons are listed there too.
- **Validation:** new `validate_pb.py` (scratchpad) checks conf fields, the reserved Name, page limits, option references, action tags and parameters, hives, types, numeric data, quotes in powerShell, task includes, and ASCII + CRLF. Main playbook, both profiles: 0 errors. All three `.apbx` pass the 7z test. Static review only; requires Windows VM testing.
