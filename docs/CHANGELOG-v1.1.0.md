# Amethyst OS v1.1.0: cleaned up and safer

Status: **tested in a VM.**

Every tweak was reviewed. What did nothing, was outdated or caused problems is gone, and installing this version over an older one undoes it. Details: [AUDIT-v1.1.0.md](AUDIT-v1.1.0.md), full list: [TWEAK-REFERENCE.md](TWEAK-REFERENCE.md).

## Fixed
- **Password after sleep:** the Amethyst power plan turned off the password prompt on wake. The plan is now replaced.
- **Your PC keeps its name.** Earlier versions renamed every PC to "Amethyst-PC" and changed the C: label and owner name.
- **Your notes and chats stay.** Sticky Notes, Journal and WhatsApp are no longer removed.
- **Network:** the adapter tuning that turned off interrupt moderation, flow control, Wake-on-LAN and file sharing is removed and undone.
- **Windows repair:** no more deleted system folders that made `sfc /scannow` report corruption.
- The status report at the end now includes every option.

## Changed
- **Power:** Windows' own power plan is the default. "Maximum clocks while plugged in" is an option, and is skipped on Ryzen X3D CPUs with two chiplets.
- **Printing and search indexing stay on** unless you tick the options that turn them off.
- **More built-in apps stay:** Paint, Camera, Clock, Sound Recorder, Media Player, Get Help, Quick Assist, Spotify.
- **About 40 services** that earlier versions disabled are back at their Windows default, along with maintenance, backup and health-check tasks.
- **Downloads** are retried and checked (checksum or publisher signature) before anything runs.
- The option pages are sorted into *Recommended* (ticked) and *Optional* (not ticked).

## Removed
- **Options:** low-level drivers off, Themes/BitLocker/Cloud Identity off, SysMain off, device power saving off, network adapter tuning, and both experimental options.
- **Tweaks:** last-access timestamps, 8.3 names, power throttling, multimedia scheduler, global timer resolution, hiding "Recommended" through Education mode, hiding "Restore previous versions".
- About 40 registry values that had no effect or broke something.

## What to expect
Because services were restored and indexing stays on by default, idle RAM use and the process count can be **higher than in v1.0.8**. Tick the options on the *Optional* pages to get closer to the old numbers. Nothing was benchmarked for this version.

## Unchanged on purpose
Defender, Firewall, Windows Update, Store, Xbox services and Game Pass (unless you tick the Xbox option), Bluetooth, audio, USB, Wi-Fi, pagefile, memory compression, TRIM.

## Updating
Apply the new `Amethyst.OS.apbx` over the old version and restart. Your backup in `C:\AmethystBackup\Original` is kept.
