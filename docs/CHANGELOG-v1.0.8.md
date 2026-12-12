# Amethyst OS v1.0.8: RAM and background process audit

Status: **static validation only, not yet VM-tested.** No idle RAM or process numbers are claimed here; measure them with `tools/Measure-Amethyst.ps1` (see "How to measure").

## Method
- **Sources.** Every Windows service was compared with Microsoft's own service guidance ([Optimize services, Windows IoT Enterprise](https://learn.microsoft.com/en-us/windows/iot/iot-enterprise/optimize/services), ratings "OK to disable" / "Don't disable") and with [Per-user services in Windows](https://learn.microsoft.com/en-us/windows/application-management/per-user-services-in-windows).
- **Coverage check.** Every candidate was checked against what Amethyst already does: about 60 app removals, about 100 disabled tasks, the service groups, svchost grouping and the startup cleanup. Most legitimate opportunities were already covered.
- **What counts.** A change only counts if the service actually runs at idle, or starts for a feature that no longer exists. Manual or trigger-started services that are not running cost no RAM, so disabling them only removes functionality.

## Main playbook (`Amethyst.OS.apbx`)

### Changed: 14 services set back to Windows defaults (stability)
Amethyst disabled these, but Microsoft rates them **"Don't disable"**. Most are Manual: they start only when needed and then exit, so disabling them saved no idle RAM and only broke features.

| Service | Before | Now (Windows default) | What works again |
|---|---|---|---|
| `fhsvc` File History | Disabled | Manual | File History backups |
| `svsvc` Spot Verifier | Disabled | Manual | On-line file-system corruption checks |
| `DusmSvc` Data Usage + `Ndu` driver | Disabled | Automatic | Data limits, metered-network data usage, per-app network usage |
| `DPS`, `WdiServiceHost`, `WdiSystemHost` | Disabled | Automatic / Manual / Manual | Troubleshooters, network "Diagnose", low-memory and low-disk detection, boot-time performance events |
| `diagsvc` | Disabled | Manual | Diagnostic actions run by troubleshooters |
| `WerSvc` Error Reporting | Disabled | Manual | Local crash handling and reports. **Sending stays off**: the `Windows Error Reporting\Disabled = 1` policy is unchanged. |
| `pla`, `wmiApSrv` | Disabled | Manual | Performance Monitor data collector sets; WMI performance counters for monitoring tools |
| `Wecsvc`, `DSSvc`, `diagnosticshub.standardcollector.service` | Disabled | Manual | Event subscriptions, data sharing between apps, Visual Studio diagnostics |

**Expected RAM effect:** DPS and DusmSvc are always running, a few MB each, and they share an svchost when "Group Windows services" is on. The others only run while in use. If you want DPS and its hosts off, use the Lean Background profile's diagnostics option, which is reversible.

**Existing installs:** re-running v1.0.8 sets these services back to their defaults.

### Changed: `Measure.ps1`
`-Compare` now also lists which services were running before but not after, and the reverse, so any saving can be traced to a cause.

## New add-on profile: `Amethyst-Lean-Background.apbx` (1.1.0)

The second page of options was added after reviewing the full process list from a 1.0.8 VM (94 processes, 2232 MB in use).

| Option | Default | Services | What stops working |
|---|---|---|---|
| Contacts, mail and calendar data | **on** | `PimIndexMaintenanceSvc`, `UnistoreSvc`, `UserDataSvc` | Contacts in Share and search. Their apps (People, Mail, Outlook) are already removed by Amethyst OS. |
| Diagnostics | off | `DPS`, `WdiServiceHost`, `WdiSystemHost` | Troubleshooters and problem detection |
| Game DVR user service | off | `BcastDVRUserService` | Game Bar record, broadcast and screenshot |
| Lock screen widgets + app Resume | **on** | policy `DisableWidgetsOnLockScreen`, `IsResumeAllowed = 0` | Lock screen weather/cards, phone app Resume |
| Clipboard history | off | `cbdhsvc` | Win+V history and sync |
| Windows Health and Optimized Experiences | off | `whesvc` | Local performance traces |
| Xbox Live + IP Helper | off | `XblAuthManager`, `XblGameSave`, `XboxNetApiSvc`, `iphlpsvc` | Xbox app, Game Pass, Store-game Xbox sign-in, cloud saves, party chat |

- **Rollback:** service startup changes only, so the Toolkit can roll them back. Undo restores the Windows defaults.
- **Missing services:** a service that doesn't exist is skipped and reported, never created.

Details and test steps are in `profiles/README.md`.

## New: `tools/Measure-Amethyst.ps1`
This is the same benchmark the playbook copies to `C:\AmethystBackup`, published standalone so you can take the **baseline before** installing anything. It measures:
- RAM in use, committed, standby, modified and compressed;
- process count and svchost count;
- running services and startup entries;
- idle CPU (median of 5 samples) and boot time;
- the top 15 processes by private memory.

By default it waits until the PC has been up for 10 minutes.

## Investigated and not added
See the "Investigated and NOT added" table in `profiles/README.md`. In short:
- Explorer preloading (Insider builds only, and the key name is unclear);
- shell services behind visible features: media controls, clipboard, emoji/IME, privacy prompts;
- Store, account, update, Xbox, radio and network services;
- memory-management features: pagefile, memory compression, standby list, SysMain;
- more tasks or app removals (what's left is needed).

## How to measure (VM, snapshot first)
1. Fresh Windows install with drivers, no other changes. Restart, wait, then run `powershell -ExecutionPolicy Bypass -File .\Measure-Amethyst.ps1 -Label baseline`.
2. Apply Amethyst OS 1.0.8, restart, then run `-Label amethyst`.
3. Apply Lean Background, restart, then run `-Label lean`.
4. Compare: `-Compare baseline.json,amethyst.json`, then `-Compare amethyst.json,lean.json`.
5. Keep the conditions identical: same VM, RAM, drivers, network and startup apps, the same wait, and don't touch the VM while it settles.
6. Function checks after each step:
   - boot, shutdown, and sleep/wake;
   - Windows Update, Windows Security and the network;
   - audio, USB and Bluetooth;
   - installing and removing an app;
   - one game with anti-cheat.

## Compatibility
- Windows 11 24H2 (26100), 25H2 (26200), 26H2 (26300) and 26H1 (28000).
- The v1.0.7 profiles (Explorer-Startup, Gaming-Extras, Quiet-Desktop) are unchanged and compatible.
- Defender, Firewall, Windows Update, UAC, Store, activation, networking, audio, Bluetooth, USB and recovery are not touched.
