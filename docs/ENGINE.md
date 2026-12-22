# Tweak engine

`Tweaks.ps1` applies, checks and undoes every tweak. The engine is in `Modules`, the tweaks are in `TweakCatalog.ps1` and `Catalog`, the profiles in `Config/profiles.json`.

- The original value is recorded before the first change, in `C:\AmethystBackup\Tweaks`. Undo puts that value back, never a guessed default.
- A tweak is applied completely or not at all. Values are read back after every change and every undo.
- `journal.jsonl` lists every change.
- Defender, Windows Security, SmartScreen, the firewall, Credential Guard and memory integrity are blocked in the engine.

## Profiles

Run in PowerShell as administrator. `-DryRun` only shows what would change.

`powershell -ExecutionPolicy Bypass -File C:\AmethystBackup\Tweaks.ps1 -Mode Profile -Name competitive -DryRun`

Names: `default`, `minimal-idle`, `max-performance`, `competitive`.

## Self-test

`C:\AmethystBackup\SelfTest.ps1` (as administrator) reads every tweak and tests writing, undoing and failing on its own registry key. It changes no Windows setting. The result is `Amethyst-SelfTest.txt` on the desktop.

## Left out on purpose

Fixed CPU affinity, core parking changes, timer resolution, network throttling values, emptying the standby cache, turning off memory compression or the page file, turning off network offloads, turning off all notifications. They have no proven benefit, or they make a PC slower, less stable or less safe.
