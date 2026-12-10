# Amethyst OS v1.0.7

Status: passed static validation and was tested by the owner in a VM; the standalone power plan script (`tools/Apply-AmethystPowerPlan.ps1`) was also tested on a real PC.

## Main playbook (`dist/Amethyst.OS.apbx`)

### Changed
- **Power plan (`Executables/pow.bat`).** The Amethyst plan now also sets these, plugged in (AC) only; battery behaviour is unchanged:
  - turbo boost mode = Aggressive (`PERFBOOSTMODE 2`);
  - boost policy = 100% (`PERFBOOSTPOL 100`);
  - Energy Performance Preference = 0, maximum performance, for P-cores and E-cores (`PERFEPP 0`, `PERFEPP1 0`).

  Intel Speed Shift and AMD CPPC follow EPP, so without it the CPU firmware can still choose lower clocks at a 100% minimum processor state. All four settings exist on 26H2 (`powercfg /aliases`).
- **Background apps (`Configuration/tasks/registry.yml`).** `BackgroundAccessApplications\GlobalUserDisabled = 1` and `Search\BackgroundAppGlobalToggle = 0` are removed. They are now **deleted**, which is the Windows default and repairs PCs that ran earlier builds. The old Windows 10 global switch blocked background work for every Store app: Phone Link, mail and calendar sync, alarms, and WhatsApp and Teams notifications. v1.0.6 already removed the matching policy (audit 9.4).
- `playbook.conf` version 1.0.7.

### Unchanged
Everything else is the same as v1.0.6, including the restore-point Yes/No prompt you tested.

## New add-on profiles (`dist/profiles/`)

Each profile is a separate playbook with Apply/Undo, reversible in Amethyst Toolkit. Details, evidence and test steps are in `profiles/README.md`.

| File | Changes |
|---|---|
| `Amethyst-Explorer-Startup.apbx` | Turns off File Explorer automatic folder-type discovery. Stops thumbs.db caching on network folders (policy). Startup apps no longer wait for idle (`WaitForIdleState = 0`). Broken shortcuts fail at once instead of searching the drive (policy). Optional: icons instead of thumbnails on network folders (policy). |
| `Amethyst-Gaming-Extras.apbx` | Game Recording and Broadcasting policy off for all accounts. Optional: the controller's Xbox button doesn't open Game Bar. |
| `Amethyst-Quiet-Desktop.apbx` | No "new app can open this file" prompt, no web lookup for unknown file types, Automatic Maintenance no longer wakes the PC, no search indexing on battery (all Group Policies). Optional: no snap-layout flyout. |

## Added / modified / removed tweaks

| Tweak | Where | Change |
|---|---|---|
| PERFBOOSTMODE / PERFBOOSTPOL / PERFEPP / PERFEPP1 | pow.bat | **Added** |
| GlobalUserDisabled / BackgroundAppGlobalToggle | registry.yml | **Removed** (now deleted = default) |
| FolderType = NotSpecified | Explorer-Startup profile | **Added** (new profile) |
| DisableThumbsDBOnNetworkFolders = 1 | Explorer-Startup profile | **Added** (new profile) |
| WaitForIdleState = 0 | Explorer-Startup profile | **Added** (new profile) |
| AllowGameDVR = 0 (policy) | Gaming-Extras profile | **Added** (new profile) |
| UseNexusForGameBarEnabled = 0 | Gaming-Extras profile (optional) | **Added** (new profile) |
| NoResolveSearch = 1 (policy) | Explorer-Startup profile | **Added** |
| DisableThumbnailsOnNetworkFolders = 1 (policy) | Explorer-Startup profile (optional) | **Added** |
| NoNewAppAlert = 1 (policy) | Quiet-Desktop profile | **Added** (new profile) |
| NoInternetOpenWith = 1 (policy) | Quiet-Desktop profile | **Added** (new profile) |
| Maintenance WakeUp = 0 (policy) | Quiet-Desktop profile | **Added** (new profile) |
| PreventIndexOnBattery = 1 (policy) | Quiet-Desktop profile | **Added** (new profile) |
| EnableSnapAssistFlyout = 0 | Quiet-Desktop profile (optional) | **Added** (new profile) |

## Compatibility
Windows 11 24H2 (26100), 25H2 (26200), 26H2 (26300) and 26H1 (28000). The profiles work with AME Wizard and Amethyst Toolkit. They contain only registry actions, so the Toolkit can roll back every change.

## Test order (VM, snapshot before each)
1. Main playbook 1.0.7, clean apply:
   - `powercfg /query 11111111-1111-1111-1111-111111111111 SUB_PROCESSOR PERFEPP` shows AC index 0;
   - Store-app notifications arrive (for example a test reminder in Microsoft To Do, or Phone Link);
   - `GlobalUserDisabled` is absent.
2. Explorer-Startup profile: apply, check, roll back (`profiles/README.md`).
3. Gaming-Extras profile: apply, check, roll back.
4. Quiet-Desktop profile: apply, check, roll back.
5. All three profiles together on top of the main playbook, then roll back each one: the others' values stay.
