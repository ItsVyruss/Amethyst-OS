# Amethyst OS
A cleaner, better configured Windows 11, applied to the Windows you already have. No reinstall and no custom ISO.

Amethyst OS removes preinstalled apps and ads, reduces data collection and background tasks, and sets sensible defaults for games. Security, updates, the Store, Xbox and Game Pass keep working. Everything it changes is written down in the [full reference](docs/TWEAK-REFERENCE.md).

## Requirements
- Windows 11 24H2, 25H2, 26H1 or 26H2 (builds 26100, 26200, 28000, 26300)
- An Internet connection
- A backup of your files. A restore point and a settings backup are made for you, but they do not cover your documents.

## Install
1. Download [Amethyst.OS.apbx](https://github.com/ItsVyruss/Amethyst-OS/releases/latest).
2. Download AME Wizard from https://amelabs.net/ and open it.
3. Drag `Amethyst.OS.apbx` into AME Wizard and follow the steps. Ticked options are recommended; unticked ones say what they switch off.
4. Restart when it is done.

**Update:** apply the newest `Amethyst.OS.apbx` the same way. After a Windows feature update, apply it again.

## What it changes
| Area | Change |
|---|---|
| Apps | Removes Edge, OneDrive, Teams, Copilot, Widgets, Bing apps, Office hub and similar ([list](docs/TWEAK-REFERENCE.md#removed-apps)). Installs Brave, Helium or LibreWolf, 7-Zip and the Visual C++ runtimes. |
| Privacy | Turns off telemetry services and tasks, advertising ID, activity history, web results in Start, Recall and other AI features. |
| Services | Disables telemetry and a few unused services. Nothing needed for updates, security, network, audio, Bluetooth, USB or the Store. |
| Interface | Dark theme, clean Start menu, simpler File Explorer, fewer animations. |
| Games | Game Mode, GPU scheduling, windowed-game optimizations, no mouse acceleration, no background recording. |

It does **not** touch Defender, Firewall, Windows Update, the pagefile, memory compression, TRIM, timers or TCP settings, and it makes no FPS promises.

## More tweaks
The playbook adds more single tweaks that stay off until you pick them. Open `C:\AmethystBackup\Amethyst-Tweaks.cmd` to apply or undo them one by one. There are also [four profiles](docs/ENGINE.md#profiles) for the command line.

## Undo
- **One tweak:** `C:\AmethystBackup\Amethyst-Tweaks.cmd`
- **Everything that can be restored:** open PowerShell as administrator and run
  `powershell -ExecutionPolicy Bypass -File C:\AmethystBackup\Restore.ps1`
- **Windows does not start:** run `C:\AmethystBackup\Restore-Offline.cmd` from the recovery environment, or use the restore point "Amethyst before playbook".
- **Removed apps** have to be installed again from the Microsoft Store.

If something fails, the reason is in `C:\AmethystBackup\Amethyst-Apply.log`.

## Known limitations
- On Home and Pro, Windows always sends "required" diagnostic data. Only Enterprise and Education can turn it off completely.
- Windows feature updates can bring back removed apps and settings.
- More: [audit and limitations](docs/AUDIT-v1.1.0.md#known-limitations).

## Tools
- [Measure-Amethyst.ps1](tools/Measure-Amethyst.ps1) records idle RAM, processes, services, idle CPU and boot time. Run it with `-Label before` and `-Label after`, then `-Compare before.json,after.json`.
- [Apply-AmethystPowerPlan.ps1](tools/Apply-AmethystPowerPlan.ps1) adds only the optional "Maximum clocks while plugged in" power plan. Undo: `powercfg /setactive SCHEME_BALANCED`, then `powercfg /delete 11111111-1111-1111-1111-111111111111`.
