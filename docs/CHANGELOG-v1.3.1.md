# Amethyst OS v1.3.1: taskbar fixed, safer undo

## Fixed
- **Blank icon on the taskbar after installing:** Edge was removed, but its taskbar pin was not. Pins of removed programs are now taken out properly, also on PCs that already have the blank icon. Details: [TASKBAR.md](TASKBAR.md).
- **Taskbar labels:** older versions switched labels on. Buttons are now always combined, without labels, on every screen and for every account.
- **Browser check:** VMware Tools counted as a browser, so Edge could be removed from a virtual machine that had no other one.
- **Restore.ps1** no longer puts back an old Windows version name after a feature update, or a drive or owner name you changed yourself.
- **Lock screen picture:** the playbook could wait forever when Windows did not answer. It now stops waiting after 60 seconds.

## Safer
- **Interrupted changes:** if the PC goes off in the middle of a tweak, the next change you make first puts a half-applied tweak back.
- **Damaged records:** if the list of original values is damaged, the copy from the change before is used, and the damaged file is kept.
- **Undo tools** are compared after copying. If one is missing, the playbook stops before it changes anything.
- **Downloads** are stored where only administrators can write, and the publisher of a signed file is checked more strictly.
- **Imported configurations** have a size limit, also when unpacked.
- **Edge bookmarks** are copied to `C:\AmethystBackup\EdgeBookmarks` before Edge is removed. Most browsers can import the files.

## New
- **Check this PC** also finds blank taskbar icons and network adapters with many damaged packets.
- **NVIDIA profiles:** `Tweaks.ps1 -Mode NvidiaProfile -Path my.nip` shows what a file of NVIDIA Profile Inspector would change. It only reads; importing stays with Profile Inspector.
- **Snapshots** say which tweaks they cannot return by themselves, because they were only partly set.

## Compatibility
Windows 11 24H2, 25H2, 26H1 and 26H2. Apply it over any older version. The wizard has the same options and defaults.
