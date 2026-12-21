# Amethyst OS v1.1.0: audit

Every registry value, policy, service, scheduled task, command and download in v1.0.8 was reviewed. The complete list with a class for each entry is in [TWEAK-REFERENCE.md](TWEAK-REFERENCE.md).

## How it was checked
- **Read, not run.** No playbook script was executed for this audit.
- **Registry:** each value name was looked up in the Windows policy templates (ADMX) and in the system binaries of Windows 11 build 26300. A name that appears in neither has no effect that could be verified (class 7).
- **Services:** the default start types come from Microsoft's component manifests of the same build, not from a tweaked PC.
- **Downloads:** every address was opened, and the published checksums were compared with what the installer script expects.

**Not checked:** no benchmarks were made. This version makes no FPS, latency or RAM claims.

## Bugs and risks fixed

| Problem in v1.0.8 | Fix |
|---|---|
| The power plan turned off "require a password on wake": anyone could use the PC after sleep | The plan is replaced on every PC that has it |
| The power plan turned off core parking. Ryzen CPUs with 3D V-Cache on one of two chiplets need it to run games on the right cores | Windows' own plan is the default; the optional plan is skipped on those CPUs |
| Every PC was renamed to "Amethyst-PC", so two of them on one network collided. The C: label and owner name were overwritten too | Removed |
| Removing Sticky Notes, Journal and WhatsApp deleted the user's notes and chats | These apps are kept |
| Interrupt moderation and flow control were turned off on wired adapters. This costs CPU time and can lose packets under load | Removed, original driver values restored |
| Folders of Internet Explorer and Windows Mail were deleted. They are protected files, so `sfc /scannow` reported corruption | Removed; `sfc /scannow` repairs older installs |
| UCPD, Program Compatibility Assistant, Previous Versions, Windows Backup and disk health tasks were off | On again |
| Brave's installer ran without checking who signed it | Signature by Brave Software is required |
| Interrupted or wrong downloads were only noticed when the installer failed | See "Downloads" |
| The final status report ran before the last options and listed them as "not applied" | It now runs last |

## Decisions
- **Power:** Balanced is the default. It boosts to the same maximum clocks and lets idle cores rest, which leaves more headroom for the busy ones.
- **Network:** no TCP, offload, buffer or IPv6 values. "Prefer IPv4" was removed as well. NetBIOS name lookup is off on public networks only (it was off everywhere).
- **Services:** a service that only starts on demand uses nothing while idle, so disabling it gains nothing. Only services that start by themselves, or that are a security risk, stay disabled.
- **Printing and search indexing** are no longer turned off by default. Both options still exist.
- **GPU scheduling (HAGS) and windowed-game optimizations** stay a ticked, reversible option. Windows ignores HAGS where the GPU or driver does not support it.
- **Pagefile, memory compression, TRIM, timers, CPU scheduler:** not touched.

## Downloads
`Install.ps1` accepts only HTTPS, status 200, a complete file that is a Windows program, and one of these proofs:

| Software | Proof |
|---|---|
| Visual C++ x64 / x86 (`aka.ms/vc14`) | Valid signature by Microsoft Corporation |
| 7-Zip, Helium | SHA-256 that GitHub publishes for the release file |
| LibreWolf | SHA-256 file that the project publishes next to the installer |
| Brave | Valid signature by Brave Software |

It retries up to 5 times, never runs a partial file, stops an installer that hangs, and writes the reason for a failure to `Amethyst-Apply.log`. No tokens or accounts are used.

## Known limitations
- **Diagnostic data on Home and Pro:** Windows treats "off" (`AllowTelemetry = 0`) as "required data only". Only Enterprise and Education can turn it off completely. The telemetry service and tasks are disabled separately.
- **Feature updates** can bring back removed apps and some services. Run the playbook again after one.
- **Unticking an option does not undo it** on a PC where it was applied before. Use `Amethyst-Tweaks.cmd` or `Restore.ps1`.
- **Options removed in this version** are undone automatically, but only where the original value is known (from `C:\AmethystBackup`) or where Windows has a fixed default.
- **PCs that were already renamed** keep the name "Amethyst-PC". The old name is in `AmethystBackup\Original\values.json`.
- **Policy defaults for Widgets and Wi-Fi Sense** (`PolicyManager\default`) are set back to 1. This is the documented default; it could not be confirmed from the component manifests.

## Sources
- [Service recommendations](https://learn.microsoft.com/windows/iot/iot-enterprise/optimize/services) (Microsoft)
- [Network adapter tuning](https://learn.microsoft.com/en-us/windows-server/networking/technologies/network-subsystem/net-sub-performance-tuning-nics) (Microsoft): turning interrupt moderation off costs CPU time
- [Ryzen 9 9950X review](https://gamersnexus.net/cpus/amd-ryzen-9-9950x-cpu-review-benchmarks-vs-7950x-9700x-14900k-more) (Gamers Nexus) and [Balanced plan on dual-CCD X3D](https://windowsforum.com/news/amd-ryzen-dual-ccd-x3d-gaming-why-windows-balanced-power-plan-matters.449796/?amp=1) (Windows Forum): core parking
