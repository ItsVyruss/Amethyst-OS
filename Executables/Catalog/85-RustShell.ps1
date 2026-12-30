# Amethyst tweaks: the Rust shell. Both are applied only when you choose them.

@{ Id = 'shell-keep-wintab'; Name = 'Rust shell: keep Win+Tab and virtual desktops'; Category = 'Rust shell'; Tier = 'Advanced'; Option = 'rust-shell-wintab'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'Sets NativeDesktop = 1 for WinRust. File Explorer stays the shell and draws the desktop; the taskbar, file manager, search and task manager of WinRust keep working. Without WinRust it changes nothing.'
   Benefit = 'Win+Tab (Task View) and the shortcuts for virtual desktops work together with the Rust taskbar.'
   Drawback = 'File Explorer keeps running, so the memory that the full Rust shell saves is not saved. The Rust desktop is not shown.'
   Compat = 'WinRust 0.9.1. Undo it to use the full Rust shell. Both ways need a new sign-in.'
   Default = 'Not set.'; Source = 'https://github.com/HuhDept/WinRust/blob/main/docs/native-desktop.md'
   Reg = @( (New-AmReg 'HKCU\Software\rs-shell' 'NativeDesktop' 1) ) }

@{ Id = 'shell-winrust'; Name = 'Rust shell (WinRust)'; Category = 'Rust shell'; Tier = 'Advanced'; Risk = 'High'; Option = 'rust-shell'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'Downloads WinRust 0.9.1 from its GitHub release, checks it (SHA-256) and installs the full shell: taskbar and Start, desktop and file manager, search, task manager, settings, photo viewer and disk map. Taskbar buttons stay combined without labels. Parts you already have are kept.'
   Benefit = 'One lightweight program family replaces File Explorer as the shell. The project measured 46 MB instead of 366 MB for the shell on its own PC; Amethyst has not measured it.'
   Drawback = 'Young software by a small project, without a code signature; some antivirus programs block it. Its taskbar runs with administrator rights. Win+Tab does not work (see shell-keep-wintab), Windows Search is switched off, and some tools that extend the Windows desktop do not work.'
   Compat = 'Windows 10 and 11 on Intel and AMD processors (x64). Automatic updates of WinRust are switched off; update it with Tweaks.ps1 -Mode WinRust -Name update.'
   Default = 'Windows uses File Explorer as the shell.'; Source = 'https://github.com/HuhDept/WinRust'
   Test = { $n = @(Get-AmWinRustParts); -not @((Get-AmWinRustConfig).components | Where-Object { $_.shell -and $n -notcontains $_.name }).Count }
   Apply = { Install-AmWinRust }
   Undo = { Uninstall-AmWinRust } }

@{ Id = 'search-host-off'; Name = 'Windows search window off (SearchHost)'; Category = 'Rust shell'; Tier = 'Advanced'; Option = 'search-host-off'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'Windows policy "Fully disable Search UI" (DisableSearch = 1). No file of Windows is changed or removed.'
   Benefit = 'Win+S, the search button and typing in Start no longer open the Windows search. Its program SearchHost.exe used 89 MB on the PC it was checked on; whether it stays closed after a sign-in depends on the Windows version.'
   Drawback = 'No search from Start or with Win+S. Use the search of WinRust (Alt+Space). File Explorer keeps its own search box. Whether the search inside Settings is affected was not tested.'
   Compat = 'Only together with the search of WinRust, so that you are never without a search.'
   Default = 'Not configured (search on).'; Source = 'Windows policy file Search.admx: "Fully disable Search UI".'
   Requires = { if (@(Get-AmWinRustParts) -notcontains 'rust-search') { 'the search of WinRust is not installed; without it there would be no search at all' } }
   Reg = @( (New-AmReg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'DisableSearch' 1) ) }
