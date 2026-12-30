# Offline tests

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1
```

The tests change nothing on the PC and need no administrator rights. `Fakes.ps1` replaces the registry with one in
memory and every command that changes Windows (`sc.exe`, `powercfg.exe`, `Set-Net...`, `Stop-Process` and so on) with a
stand-in. A command without a stand-in stops the test. Files are only written to a temporary folder.

| Suite | What it checks |
|---|---|
| Static | syntax, unknown commands, complete descriptions, protected areas, profiles, sources |
| Engine | apply, undo, rollback after an error, conflicts, order, ownership, undo of one run |
| RoundTrip | every tweak without a script: apply, check, undo, and the PC is exactly as before (2 PCs, 2 starting states) |
| Features | diagnosis rules, snapshots, export and import, report, search, menu |
| Measure | verdicts and frame time figures |
| Taskbar | pin lists: Edge removed, old leftovers, Store apps, damaged lists, refused writes, other accounts, undo; combined buttons |
| WinRust | Rust shell with a pretend installer: failed download, blocked parts, crash, power cut, undo, update; packages; databases |
| Safety | damaged records, power cut in the middle of a tweak, prepared files, publisher and browser checks |

They cannot show whether Windows itself accepts a value or how it behaves afterwards. For that, use a virtual machine
and `Executables\SelfTest.ps1`.
