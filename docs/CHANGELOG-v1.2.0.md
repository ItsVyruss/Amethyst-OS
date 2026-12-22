# Amethyst OS v1.2.0: more tweaks to pick from, safer undo

Status: **tested on a real PC.**

## New
- **47 more single tweaks** for system, Windows Update, games, network, desktop, devices and power. Pick them in `C:\AmethystBackup\Amethyst-Tweaks.cmd`. The playbook does not switch them on by itself, except where it already set the same value before. Full list: [TWEAK-REFERENCE.md](TWEAK-REFERENCE.md).
- **Four profiles** for the command line: Default, Minimal Idle, Maximum Performance and Competitive. How to use them: [ENGINE.md](ENGINE.md).
- **Hardware check:** tweaks look at the PC first (laptop or desktop, CPU type, graphics card, network adapter). What does not fit is skipped with the reason.
- **Self-test:** `C:\AmethystBackup\SelfTest.ps1` checks the tweak engine without changing a Windows setting.

## Changed
- **All or nothing:** if one part of a tweak fails, the parts already changed are put back.
- **Checked twice:** values are read back after they are written and after they are undone.
- **Protected:** the tweak engine refuses to change Microsoft Defender, Windows Security, SmartScreen and the firewall.
- **Backup folder:** only administrators can change `C:\AmethystBackup` now, because its scripts run as administrator.
- **Windowed games:** undoing "Optimizations for windowed games" no longer resets variable refresh rate and Auto HDR.

## Removed
- **Tweak:** "MSRT: do not report infection information". It belongs to a Windows security tool. The playbook undoes it.

## Unchanged on purpose
The options, removed apps, services and scheduled tasks are the same as in v1.1.0. Defender, Firewall, Windows Update, the Store, the page file and memory compression are not touched.

## Compatibility
Windows 11 24H2, 25H2, 26H1 and 26H2. Apply it over any older version.
