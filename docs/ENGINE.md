# Tweak engine

`Tweaks.ps1` applies, checks and undoes every tweak. The engine is in `Modules`, the tweaks are in `TweakCatalog.ps1` and `Catalog`, the profiles in `Config/profiles.json`.

- The original value is recorded before the first change, in `C:\AmethystBackup\Tweaks`. Undo puts that value back, never a guessed default.
- A tweak is applied completely or not at all. Values are read back after every change and every undo.
- `journal.jsonl` lists every change.
- Defender, Windows Security, SmartScreen, the firewall, Credential Guard and memory integrity are blocked in the engine.

## Profiles

Run in PowerShell as administrator. `-DryRun` only shows what would change.

`powershell -ExecutionPolicy Bypass -File C:\AmethystBackup\Tweaks.ps1 -Mode Profile -Name competitive -DryRun`

Names: `default`, `minimal-idle`, `max-performance`, `competitive`, `repair`, `privacy`, `laptop`, `updates`, `workstation`.

## Commands

`powershell -ExecutionPolicy Bypass -File C:\AmethystBackup\Tweaks.ps1 -Mode <mode>`

| Mode | What it does |
|---|---|
| `Menu` | everything below as a text menu |
| `Diagnose`, `Recommend` | check the PC; apply the matching tweaks after a preview |
| `List`, `Search -Name`, `Explain -Id`, `Guide` | find and understand tweaks |
| `Preview -Id`, `Status`, `Changed`, `History` | present and new values, state, what was changed |
| `Apply -Id`, `Apply -Category` | apply tweaks |
| `Undo -Id`, `Undo -Category`, `Undo -Run last`, `Undo -All` | undo |
| `Startup [-Name "user\|Steam" -To disabled]` | startup programs, switched off the way Task Manager does it |
| `Snapshot`, `Compare`, `Return` (`-Name`) | save all settings, compare, return the tweaks to that state |
| `Export -Path`, `Import -Path` | your tweaks as `.json` or `.apbx` (`.apbx` needs 7-Zip) |
| `NvidiaProfile -Path my.nip` | what a file of NVIDIA Profile Inspector would change; reads only |
| `WinRust [-Name update]` | what is installed of the Rust shell; one update ([WINRUST.md](WINRUST.md)) |
| `Database -Path folder` | all tweaks, services and removed apps as `.json` and `.csv` |
| `Report` | one HTML file in `C:\AmethystBackup` |

`Diagnose`, `List`, `Search`, `Explain`, `Preview`, `Guide`, `Compare` and `Export` change no setting.

## Files

| File in `Modules` | Task |
|---|---|
| `Amethyst.Engine.ps1` | registry, apply, undo, conflicts, order, records |
| `Amethyst.Providers.ps1` | services, tasks, features, power, network, boot entry, startup and other settings |
| `Amethyst.Hardware.ps1` | hardware detection and the conditions of the tweaks |
| `Amethyst.Diagnose.ps1` | facts about the PC, and rules that judge them |
| `Amethyst.Info.ps1` | explanations, search, left-out tweaks |
| `Amethyst.Taskbar.ps1` | finds and removes taskbar pins without a program ([TASKBAR.md](TASKBAR.md)) |
| `Amethyst.WinRust.ps1` | sets up and removes the Rust shell |
| `Amethyst.Database.ps1` | writes the databases |
| `Amethyst.Nvidia.ps1` | reads `.nip` files |
| `Amethyst.Snapshot.ps1`, `Package.ps1`, `Report.ps1`, `Menu.ps1`, `Profiles.ps1` | the features of the same name |

A new tweak is one entry in a file in `Catalog`. It needs a description, benefit, drawback, risk, Windows default and source; `tests\Run-Tests.ps1` checks that, applies it and undoes it on a pretend PC. See [tests](../tests/README.md).

## Self-test

`C:\AmethystBackup\SelfTest.ps1` (as administrator) reads every tweak and tests writing, undoing and failing on its own registry key. It changes no Windows setting. The result is `Amethyst-SelfTest.txt` on the desktop.

## Left out on purpose

The full list with reasons: [LEFT-OUT.md](LEFT-OUT.md). In short: fixed CPU affinity, core parking changes, timer resolution, network throttling values, emptying the standby cache, turning off memory compression or the page file, turning off network offloads, turning off all notifications. They have no proven benefit, or they make a PC slower, less stable or less safe.
