# Taskbar: what Amethyst sets, and blank icons

## Buttons are always combined, without labels
The playbook always sets **Settings > Personalization > Taskbar > Taskbar behaviors > Combine taskbar buttons and hide labels = Always**, on every screen. There is no checkbox for it.

| Registry value | Set to | Meaning |
|---|---|---|
| `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarGlomLevel` | 0 | main screen: 0 = Always, 1 = When taskbar is full, 2 = Never |
| `...\Advanced\MMTaskbarGlomLevel` | 0 | the taskbars on other screens |
| `HKCU` and `HKLM\...\CurrentVersion\Policies\Explorer\NoTaskGrouping` | deleted | the policy "Prevent grouping of taskbar items" would override the setting |

- **Who gets it:** every account on the PC, and accounts created later.
- **When it shows:** after the restart at the end of the playbook. From the menu: after File Explorer restarts or you sign in again.
- **Does it stay:** it is the normal Windows setting, so it stays after a restart of Explorer or Windows. Nothing runs in the background to enforce it. If you or a feature update change it, "Check this PC" tells you, and applying `taskbar-combine-always` sets it again.
- **Windows versions:** Windows 11 24H2, 25H2, 26H1 and 26H2. Amethyst OS does not run on Windows 10.
- **How it was checked:** on build 26300, `Taskbar.dll` and the Settings app both contain the two names, and with the value 0 every button of the running taskbar is an icon without a label. The other builds were not checked one by one.

Versions up to v1.3.0 wrote 2 (Never, with labels) by mistake.

## Blank icon after installing
**Cause:** Windows keeps a pin in two places: a shortcut file, and an entry in Explorer's own list (`...\Explorer\Taskband`). Up to v1.3.0 the playbook deleted Microsoft Edge and the shortcut file of its pin, but left the entry in the list. Explorer then has a pin without a program or icon to show.

**Now:** after Edge and the other apps are removed, `fix-taskbar-pins` takes pins without a program out of the list, together with their shortcut, and restarts File Explorer once. Your other pins keep their place.

**Already have a blank icon?** Apply the new version, or open `C:\AmethystBackup\Amethyst-Tweaks.cmd` of the new version > Check this PC. Without Amethyst: right-click the icon > Unpin from taskbar.

**Safety:** Microsoft does not document the format of the list. It is only changed when every byte of it is understood; otherwise nothing is touched and the log says so. Undo puts a pin back only when its program is there again.
