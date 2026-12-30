# The Rust shell (WinRust)

Amethyst can replace the Windows taskbar, Start menu, desktop, file manager, search and task manager with [WinRust](https://github.com/HuhDept/WinRust), a program by HuhDept (MIT or Apache-2.0). The option is off by default. WinRust is not a tweak tool; the Windows settings are changed by Amethyst itself.

## Know this first
- **It is young and not code-signed.** Some antivirus programs block it. Its authors ask you to try it on a spare PC or a virtual machine first. We know of no independent security review.
- **Its taskbar runs with administrator rights.**
- **Win+Tab does not work with the full Rust shell.** Windows' Task View is part of File Explorer. See below.
- **Windows Search is switched off** while the search of WinRust is installed, also its window (SearchHost). It comes back when you remove the Rust shell.
- It needs an Intel or AMD processor (x64). On ARM the option is skipped.
- The project measured 46 MB for its shell and 366 MB for File Explorer on its own PC. Amethyst has not measured it.

## Win+Tab and virtual desktops
Tick **Keep Win+Tab** in the wizard, or turn the tweak on later. File Explorer then stays the shell and draws the desktop, and the Rust taskbar, search and task manager keep working. It uses more memory.

```powershell
C:\AmethystBackup\Tweaks.ps1 -Mode Apply -Id shell-keep-wintab   # Win+Tab on
C:\AmethystBackup\Tweaks.ps1 -Mode Undo  -Id shell-keep-wintab   # full Rust shell
```

Sign out and in again after either one. The menu `C:\AmethystBackup\Amethyst-Tweaks.cmd` has the same under **12 Rust shell**.

## What Amethyst does
1. Checks the processor and which parts of WinRust are already there.
2. Downloads version 0.9.1 from the GitHub release and compares the SHA-256 with `Config\winrust.json`. Any difference stops it. The program is not part of the playbook.
3. Asks WinRust what it would install. If that is not exactly the list below, it stops.
4. Records what was there, installs the missing parts, and checks each one.
5. If the taskbar or desktop is missing afterwards, it removes everything it added, and File Explorer stays.
6. Sets combined taskbar buttons without labels. On a new installation it also sets black and purple colours and switches automatic updates off. Your own colours stay.
7. Deletes the download.

| Part | What it is |
|---|---|
| `topbar` | taskbar and Start menu |
| `rust-explorer` | desktop and file manager |
| `rust-search` | file search |
| `rtaskmgr-win32` | task manager |
| `rust-settings`, `rust-shortcuts` | settings and keyboard shortcuts |
| `wiztree`, `photoview` | disk map and photo viewer |

Left out: `purge` (cannot be undone), `debloat` (Amethyst does this with its own undo) and `wintools` (replaces repair tools such as Registry Editor).

While the desktop part is installed, WinRust also changes a few Windows services, such as Delivery Optimization. Its installer puts them back when it is removed.

## Update and remove
```powershell
C:\AmethystBackup\Tweaks.ps1 -Mode WinRust                  # what is installed
C:\AmethystBackup\Tweaks.ps1 -Mode WinRust -Name update     # one update; WinRust checks the signature of its project
C:\AmethystBackup\Tweaks.ps1 -Mode Undo -Id shell-winrust   # remove what Amethyst added
```

Updates go past the version tested with Amethyst. `Restore.ps1` removes the Rust shell first, then restores the rest.

**The screen stays empty?** Press Ctrl+Alt+Del, open Task Manager, choose **Run new task**, and type `explorer.exe`. Then run the Undo line above.
