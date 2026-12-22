# Amethyst OS v1.3.0: check your PC, undo other tweak tools, 70 more tweaks

## New
- **Check this PC:** looks for things that really cost speed or stability, such as memory below its rated speed, a screen below its highest refresh rate, a full or failing drive, a slow network cable, hardware errors, or leftovers of other tweak tools. It says what it could not check, and gives no invented score.
- **Undo other tweak tools:** 18 repairs put Windows defaults back for boot timers, scheduler, network, graphics, memory and maintenance. A PC that already has the defaults stays as it is.
- **52 more single tweaks and tools:** laptops and power, NVMe and hard disks, USB, updates, privacy, services, scheduled tasks, Windows features (WSL 2, Sandbox, DirectPlay, .NET 3.5, SMB 1.0) and maintenance. Full list: [TWEAK-REFERENCE.md](TWEAK-REFERENCE.md).
- **New menu** in `C:\AmethystBackup\Amethyst-Tweaks.cmd`: check, categories, search, profiles, startup programs, undo, snapshots, export, report. Before every change you see the present and the new value.
- **Undo by run:** take back everything one run changed, one category, or a single tweak.
- **Snapshots:** save all settings, compare them later, and return the tweaks to that state.
- **Export and import** your tweaks as `.json` or `.apbx`. An import only reads the list of tweaks and never runs anything from the file.
- **Report:** the check, hardware and state of all tweaks in one HTML file, without names or serial numbers.
- **Every tweak explained:** what it changes, what to expect, drawback, risk, Windows default, source and undo.
- **What we left out, and why:** 26 popular tweaks that do nothing or do harm: [LEFT-OUT.md](LEFT-OUT.md).
- **Five more profiles:** repair, privacy, laptop, updates and workstation.
- **One more wizard page** with four ready-made sets. All four are unticked.

## Changed
- **Measuring:** `Measure.ps1` compares groups of runs and says "within noise" when a difference means nothing. It also compares frame times from PresentMon, CapFrameX or FrameView.
- **Conflicts:** tweaks that exclude each other are no longer applied together, and a profile applies its tweaks in the right order.

## Fixed
- Undoing "High performance" after "Balanced" now returns to the power plan you had at first.
- Values made of bytes or lists are written with the right type. Before, tweaks that use them could fail and were put back.
- A setting that refused a change is no longer reported as "could not be put back".

## Unchanged on purpose
Everything ticked in the wizard, the removed apps, services and scheduled tasks are the same as in v1.2.0. Defender, Firewall and Windows Update stay on. Three new experimental tweaks are never applied by a profile and need an extra confirmation.

## Compatibility
Windows 11 24H2, 25H2, 26H1 and 26H2. Apply it over any older version.
