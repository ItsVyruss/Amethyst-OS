# Amethyst OS v1.0.8: Extreme RAM and process optimization

Status: **tested in a VM.** All add-on profiles are now built into the main playbook: one `Amethyst.OS.apbx`, nothing extra to download.

## Lower RAM use, fewer processes

The same Windows 11 26H2 VM (build 26300, 16 GB), idle after sign-in, measured with `tools/Measure-Amethyst.ps1`:

| | v1.0.7 | v1.0.8 (with the extra options) | Change |
|---|---|---|---|
| **RAM in use** | 2330 MB | **2208 MB** | **-122 MB (-5%)** |
| **Committed memory** | 2109 MB | **1942 MB** | **-167 MB (-8%)** |
| **Processes** | 100 | **92** | **-8** |
| svchost processes | 36 | 35 | -1 |
| Running services | 73 | 72 | -1 |
| Startup entries | 4 | 2 | -2 |
| Idle CPU | 6% | 2% | -4 points |

These figures come from one run on each version, and the v1.0.7 VM had been up longer (11 vs 4 minutes), so read them as "slightly lower", not as an exact saving. To check your own PC, see "How to measure" below.

## One package: the add-on profiles are now options
The separate v1.0.7 profiles and Lean Background now appear in the installer as three **EXTRAS** pages. Every option is reversible with `Restore.ps1` or `Amethyst-Tweaks.cmd`.

**EXTRAS (1/3): checked by default**

| Option | What it does | What you lose |
|---|---|---|
| Lean background | Turns off the contacts/mail/calendar data services (`PimIndexMaintenanceSvc`, `UnistoreSvc`, `UserDataSvc`), lock screen widgets (policy `DisableWidgetsOnLockScreen`) and phone app Resume | Contacts in Share/search (their apps are already removed); weather on the lock screen; continuing phone apps on the PC |
| Faster File Explorer | No folder type sniffing, no thumbs.db on network folders, broken shortcuts fail at once, startup apps start without waiting for idle | Folders no longer switch to Pictures/Music columns automatically |
| Quiet desktop | No "new app can open this file" prompt, no web lookup for unknown file types, maintenance never wakes the PC, no indexing on battery | New apps must be made default in Settings |
| Game recording off | Policy `AllowGameDVR = 0` for every account | Game Bar Record / Broadcast (overlay, Game Mode and controllers keep working) |

**EXTRAS (2/3) and (3/3): unchecked, your choice**

| Option | Turns off | What stops working |
|---|---|---|
| Diagnostics | `DPS`, `WdiServiceHost`, `WdiSystemHost` | Troubleshooters, network "Diagnose", low-memory/disk warnings |
| Game DVR user service | `BcastDVRUserService` | Game Bar recording and screenshots |
| Clipboard history | `cbdhsvc` | Win+V history and sync (copy/paste keeps working) |
| Windows Health and Optimized Experiences | `whesvc` | Local performance traces |
| Xbox Live + IP Helper | `XblAuthManager`, `XblGameSave`, `XboxNetApiSvc`, `iphlpsvc` | Xbox app, Game Pass, Xbox sign-in in Store games, cloud saves, party chat (controllers keep working) |
| Network folder icons | Thumbnails on network folders | Network folders show icons only |
| No snap flyout | Snap layouts on the maximize button | Use Win+Z instead |
| Controller button | Xbox button opening Game Bar | Use Win+G instead |

**Already used the v1.0.7 profiles?** They keep working, and you can roll them back with AME Wizard as before. For a new install, use only `Amethyst.OS.apbx`.

## Stability: 14 services set back to Windows defaults
Amethyst used to disable these, but Microsoft rates them **"Don't disable"** ([Optimize services](https://learn.microsoft.com/en-us/windows/iot/iot-enterprise/optimize/services)). Most are Manual: they start only when needed and then exit, so disabling them saved no idle RAM and only broke features.

| Service | Now (Windows default) | What works again |
|---|---|---|
| `fhsvc` File History | Manual | File History backups |
| `svsvc` Spot Verifier | Manual | On-line file-system corruption checks |
| `DusmSvc` + `Ndu` | Automatic | Data limits, metered networks, per-app network usage |
| `DPS`, `WdiServiceHost`, `WdiSystemHost` | Automatic / Manual / Manual | Troubleshooters and problem detection (the Diagnostics option above turns them off again) |
| `diagsvc` | Manual | Diagnostic actions run by troubleshooters |
| `WerSvc` | Manual | Local crash handling. **Sending reports stays off** (policy unchanged). |
| `pla`, `wmiApSrv` | Manual | Performance Monitor collector sets, WMI performance counters |
| `Wecsvc`, `DSSvc`, `diagnosticshub.standardcollector.service` | Manual | Event subscriptions, app data sharing, Visual Studio diagnostics |

## New: `tools/Measure-Amethyst.ps1`
This is the same benchmark the playbook copies to `C:\AmethystBackup`, published standalone so you can take a baseline before installing. It measures:
- RAM: in use, committed, standby, modified and compressed;
- process and svchost counts;
- running services and startup entries;
- idle CPU and boot time;
- the top 15 processes by memory.

`-Compare a.json,b.json` also lists which services stopped or started running between the two runs.

## Unchanged on purpose
- **Security:** Defender, the Firewall, SmartScreen, UAC, Secure Boot and TPM.
- **Updates and the Store:** Windows Update, the Microsoft Store and activation.
- **Hardware:** networking, audio, Bluetooth and USB.
- **Recovery:** System Restore and recovery.
- **Memory management:** memory compression, the pagefile, the standby list and SysMain.
- **Start search:** its WebView2 helper processes stay, because Start search needs them.

## How to measure (VM, snapshot first)
1. Restart, close every window, then run `powershell -ExecutionPolicy Bypass -File .\Measure-Amethyst.ps1 -Label before`.
2. Apply Amethyst OS, restart, and run `-Label after`, using the same `-SettleMinutes` value both times.
3. Run `-Compare before.json,after.json`.

## Compatibility
- **Windows 11 builds:**
  - 24H2 (26100);
  - 25H2 (26200);
  - 26H2 (26300);
  - 26H1 (28000).
- A service or setting that doesn't exist on your build is skipped and logged, never created.
