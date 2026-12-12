# Amethyst-OS
Amethyst OS focuses on reliability, speed, and stability, all without the need for a fresh OS reinstall.
This was mostly made as I was tired of seeing people on X sell custom windows installations, that not only sacrifice system security, but end up just being broken and wasting your time.

Amethyst OS Does NOT Require a Windows reinstall, it applies our tweaks to your current installation of Windows 11.

# Installation Guide
- Download the latest Amethyst.OS.apbx here: https://github.com/ItsVyruss/Amethyst-OS/releases/latest
- Download and open AME Wizard from https://amelabs.net/
- Drag Amethyst.OS.apbx into AME Wizard and follow the prompts.
- Choose Brave Browser (More options soon!)
- Restart when it's done.

# Measure it yourself
[tools/Measure-Amethyst.ps1](tools/Measure-Amethyst.ps1) records idle RAM, process count, services, startup entries, idle CPU and boot time. Run it before and after applying Amethyst OS (same PC, same wait): `-Label before`, `-Label after`, then `-Compare before.json,after.json`.

# Power plan only
Want just the Amethyst power plan without the full playbook? Amethyst OS already includes it, so this is only for PCs where you do not apply the playbook.
- Download [tools/Apply-AmethystPowerPlan.ps1](tools/Apply-AmethystPowerPlan.ps1).
- Open PowerShell as Administrator in the download folder and run: `powershell -ExecutionPolicy Bypass -File .\Apply-AmethystPowerPlan.ps1`
- Plugged-in settings only (highest CPU clocks, no core parking, no USB/PCIe power saving, no sleep). Battery settings and the built-in plans are left alone.
- Undo: `powercfg /setactive SCHEME_BALANCED`, then `powercfg /delete 11111111-1111-1111-1111-111111111111`.
