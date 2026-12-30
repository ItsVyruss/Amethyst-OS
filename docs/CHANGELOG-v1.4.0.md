# Amethyst OS v1.4.0: Rust shell

Includes everything from [v1.3.1](CHANGELOG-v1.3.1.md), which was not released on its own.

**Measured on one test system:** RAM use went from 2.1 GB to 1.7 GB after the move to the Rust shell, and the whole system felt much snappier. Your result depends on your PC and the options you tick.

## New
- **Rust shell (optional, off by default):** downloads WinRust 0.9.1, checks it and sets up its taskbar, desktop, file manager, search and task manager. If the installation fails, File Explorer stays. Details and risks: [WINRUST.md](WINRUST.md).
- **Win+Tab switch:** keeps File Explorer behind the Rust taskbar, so that Win+Tab and virtual desktops work.
- **Windows search window off:** together with the Rust search, the policy "Fully disable Search UI" switches SearchHost off. Removing the Rust shell brings it back.
- **Network cable only (optional, off by default):** switches the data usage service off, and the airplane mode service on PCs without Wi-Fi and Bluetooth.
- **Helper services on demand:** a tweak in the menu for the crash reporter of Autodesk and the SQL Server VSS writer.
- **Databases:** `Tweaks.ps1 -Mode Database -Path folder` writes every tweak, service and removed app as `.json` and `.csv`, with default, present and original value, drawback, source and undo.
- **Exported configurations** name their Windows versions, downloads, restart and undo, and have a checksum that finds damaged files.
- **Script for virtual machines:** `tools/script_version.py` makes a zip that does the same steps as the playbook in a VM, without AME Wizard. It is not part of the release.
- **List of apps:** the backup saves which Store apps were installed (`Original\apps.csv`).

## Changed
- **3D Viewer and Print 3D** are no longer removed. They still work and may not be available again.

## Fixed
- `Explain` failed for some retired tweaks.
