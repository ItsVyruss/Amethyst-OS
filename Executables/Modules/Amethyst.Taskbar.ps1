# Amethyst taskbar: finds and removes pins whose program or shortcut no longer exists. Windows shows such a pin
# as a blank icon. This happens when a program is deleted without unpinning it first (Edge by the playbook).
#
# Explorer keeps every pin in two places that have to match:
#   1. the shortcut in  %APPDATA%\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar
#   2. the list in      HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Taskband
#        Favorites         per pin: 0x00, length (4 bytes), item id list; at the end 0xFF
#        FavoritesResolve  per pin: length (4 bytes), shortcut data; same order
# This layout is not documented by Microsoft (checked on build 26300). So the list is only changed when every byte of
# it can be explained. Otherwise nothing is touched. All other pins keep their bytes and their order.

$script:AmTaskband = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Taskband'
$script:AmPinTweak = 'fix-taskbar-pins'

# Name of the file an item id list ends with, from the extension block 0xBEEF0004 of its last file item.
function Get-AmPinNames([byte[]]$Pidl) {
    $q = 0
    while ($true) {
        if ($q + 2 -gt $Pidl.Length) { throw 'an item list has no end' }
        $c = [BitConverter]::ToUInt16($Pidl, $q)
        if ($c -eq 0) { if ($q + 2 -ne $Pidl.Length) { throw 'an item list ends too early' }; return }
        if ($c -lt 3 -or $q + $c -gt $Pidl.Length) { throw 'an item has an impossible length' }
        for ($i = $q + 6; $i -lt $q + $c - 4; $i++) {
            if ($Pidl[$i] -ne 4 -or $Pidl[$i + 1] -ne 0 -or $Pidl[$i + 2] -ne 0xEF -or $Pidl[$i + 3] -ne 0xBE) { continue }
            $v = [BitConverter]::ToUInt16($Pidl, $i - 2)
            $o = $i - 4 + $(if ($v -ge 9) { 46 } elseif ($v -eq 8) { 42 } elseif ($v -eq 7) { 38 } else { 100000 })
            if ($o -lt $q + $c) { [Text.Encoding]::Unicode.GetString($Pidl, $o, ($q + $c - $o) -band -2).Split([char]0)[0] }
            break
        }
        $q += $c
    }
}
# One object per pin. Throws when anything in the two values is not as expected.
function ConvertFrom-AmPinList([byte[]]$Favorites, [byte[]]$Resolve) {
    $fav = @(); $p = 0
    while ($true) {
        if ($p -ge $Favorites.Length) { throw 'the pin list has no end mark' }
        if ($Favorites[$p] -eq 0xFF) { if ($p + 1 -ne $Favorites.Length) { throw 'there is data after the end of the pin list' }; break }
        if ($Favorites[$p] -ne 0 -or $p + 5 -gt $Favorites.Length) { throw 'unknown entry in the pin list' }
        $n = [BitConverter]::ToInt32($Favorites, $p + 1)
        if ($n -lt 2 -or $n -gt $Favorites.Length - $p - 5) { throw 'a pin has an impossible length' }
        $fav += , [byte[]]$Favorites[$p..($p + 4 + $n)]; $p += 5 + $n
    }
    $res = @(); $p = 0
    while ($p -lt $Resolve.Length) {
        if ($p + 8 -gt $Resolve.Length) { throw 'the shortcut list ends too early' }
        $n = [BitConverter]::ToInt32($Resolve, $p)
        if ($n -lt 20 -or $n -gt $Resolve.Length - $p - 4 -or [BitConverter]::ToInt32($Resolve, $p + 4) -ne 0x4C) { throw 'unknown entry in the shortcut list' }
        $res += , [byte[]]$Resolve[$p..($p + 3 + $n)]; $p += 4 + $n
    }
    if ($fav.Count -ne $res.Count) { throw "the two pin lists do not match ($($fav.Count) and $($res.Count) entries)" }
    for ($i = 0; $i -lt $fav.Count; $i++) {
        $pidl = [byte[]]$fav[$i][5..($fav[$i].Length - 1)]; $names = @(Get-AmPinNames $pidl); $lnk = ''; $pkg = ''
        if ($names.Count -ge 2 -and $names[-1] -like '*.lnk' -and $names[-2] -eq 'TaskBar') { $lnk = $names[-1] }
        else { foreach ($a in 0, 1) { if (-not $pkg -and [Text.Encoding]::Unicode.GetString($pidl, $a, ($pidl.Length - $a) -band -2) -match '([A-Za-z0-9.\-]+_[a-z0-9]{13})!\w') { $pkg = $Matches[1] } } }
        [pscustomobject]@{ Shortcut = $lnk; Package = $pkg; Favorite = $fav[$i]; Resolve = $res[$i] }
    }
}
function ConvertTo-AmPinList($Pins) {
    $f = New-Object IO.MemoryStream; $r = New-Object IO.MemoryStream
    foreach ($p in @($Pins)) { $f.Write($p.Favorite, 0, $p.Favorite.Length); $r.Write($p.Resolve, 0, $p.Resolve.Length) }
    $f.WriteByte(0xFF); @{ Favorites = $f.ToArray(); Resolve = $r.ToArray() }
}

function Get-AmShortcutTarget([string]$Path) { try { [string](New-Object -ComObject WScript.Shell).CreateShortcut($Path).TargetPath } catch { '' } }
# Families of the Store apps of the signed-in user; $null when Windows does not say.
function Get-AmPackageFamilies { try { $l = @(Get-AppxPackage -ErrorAction Stop | ForEach-Object { $_.PackageFamilyName }); if ($l.Count -ge 5) { $l } } catch { } }

# Only a program on the Windows drive counts as gone: another drive may just not be connected.
function Test-AmProgramGone([string]$Target) {
    if (-not $Target -or -not $Target.StartsWith("$env:SystemDrive\", [StringComparison]::OrdinalIgnoreCase)) { return $false }
    # A 32-bit shortcut can name the other Program Files folder.
    $other = if ($Target -like '*\Program Files (x86)\*') { $Target -replace '\\Program Files \(x86\)\\', '\Program Files\' } else { $Target -replace '\\Program Files\\', '\Program Files (x86)\' }
    -not (Test-Path -LiteralPath $Target) -and -not (Test-Path -LiteralPath $other)
}
# Every signed-in account, plus the accounts AME Wizard has loaded (AME_UserHive_*).
function Get-AmPinUsers {
    [pscustomobject]@{ User = 'you'; Root = (Get-AmRoot 'HKCU'); Prefix = ''; Current = $true; Folder = (Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar') }
    $hku = Get-AmRoot 'HKU'
    foreach ($s in $hku.GetSubKeyNames()) {
        if ($s -eq $script:AmUserSid -or $s -notmatch '^(S-1-5-21-[\d-]+|S-1-12-1-[\d-]+|AME_UserHive_[^_]+)$') { continue }
        $a = Read-AmRegValue $hku "$s\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders" 'AppData'
        if ($a.Exists -and [string]$a.Value -match '^[A-Za-z]:\\') { [pscustomobject]@{ User = $s; Root = $hku; Prefix = "$s\"; Current = $false; Folder = (Join-Path ([string]$a.Value) 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar') } }
    }
}
# Pins of one account, each with the reason why it is dead ('' = fine).
function Get-AmPins($User) {
    $f = Read-AmRegValue $User.Root "$($User.Prefix)$script:AmTaskband" 'Favorites'; if (-not $f.Exists) { return }
    $r = Read-AmRegValue $User.Root "$($User.Prefix)$script:AmTaskband" 'FavoritesResolve'
    $pins = @(ConvertFrom-AmPinList ([byte[]]$f.Value) ([byte[]]$(if ($r.Exists) { $r.Value } else { @() })))
    $fam = if ($User.Current -and @($pins | Where-Object Package).Count) { @(Get-AmPackageFamilies) } else { @() }
    foreach ($p in $pins) {
        $why = ''
        if ($p.Shortcut) {
            $file = Join-Path $User.Folder $p.Shortcut
            if (-not (Test-Path -LiteralPath $file)) { $why = 'its shortcut is missing' }
            else { $t = Get-AmShortcutTarget $file; if (Test-AmProgramGone $t) { $why = "its program is missing: $t" } }
        } elseif ($p.Package -and $fam.Count -and $fam -notcontains $p.Package) { $why = "the app is not installed: $($p.Package)" }
        $p | Add-Member Why $why -PassThru
    }
}
function Get-AmDeadPins { foreach ($u in @(Get-AmPinUsers)) { foreach ($p in @(Get-AmPins $u | Where-Object Why)) { [pscustomobject]@{ User = $u.User; Pin = $(if ($p.Shortcut) { $p.Shortcut -replace '\.lnk$', '' } else { $p.Package }); Why = $p.Why } } } }

# Explorer reads the list only when it starts. It is stopped and not asked to close, so that it cannot write its
# old list back. Windows starts it again by itself, as the signed-in user.
function Restart-AmExplorer {
    if (Test-AmRustShell) { return }   # WinRust is the shell; File Explorer reads the list when it is one again
    $s = (Get-Process -Id $PID).SessionId; $old = @(Get-Process -Name explorer -ErrorAction SilentlyContinue | Where-Object SessionId -eq $s); if (-not $old.Count) { return }
    $ids = @($old | ForEach-Object Id); $old | Stop-Process -Force -ErrorAction SilentlyContinue
    for ($i = 0; $i -lt 20; $i++) { Start-Sleep -Milliseconds 500; if (@(Get-Process -Name explorer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $s -and $ids -notcontains $_.Id }).Count) { return } }
    Start-Process -FilePath (Join-Path $env:SystemRoot 'explorer.exe')
}
function Write-AmPinValues($User, [byte[]]$Favorites, [byte[]]$Resolve) {
    foreach ($x in @('Favorites', $Favorites), @('FavoritesResolve', $Resolve)) {
        Write-AmRegValue $User.Root "$($User.Prefix)$script:AmTaskband" $x[0] 'Binary' $x[1]
        if (-not (Test-AmRegEqual (Read-AmRegValue $User.Root "$($User.Prefix)$script:AmTaskband" $x[0]) 'Binary' $x[1])) { throw "Windows did not keep the new value of $($x[0])" }
    }
}
# Removes the dead pins of one account. Returns their names. All or nothing.
function Remove-AmDeadPins($User) {
    $pins = @(Get-AmPins $User); $dead = @($pins | Where-Object Why); if (-not $dead.Count) { return }
    $old = ConvertTo-AmPinList $pins; $new = ConvertTo-AmPinList @($pins | Where-Object { -not $_.Why })
    $store = Join-Path (Get-AmStateDir $script:AmPinTweak) 'files'; New-Item -ItemType Directory -Path $store -Force | Out-Null
    $files = @($dead | Where-Object { $_.Shortcut -and (Test-Path -LiteralPath (Join-Path $User.Folder $_.Shortcut)) } | ForEach-Object { [pscustomobject]@{ From = (Join-Path $User.Folder $_.Shortcut); To = (Join-Path $store "$([guid]::NewGuid()).lnk") } })
    # The record is written first: after a power cut the original list is still known.
    $s = Get-AmState $script:AmPinTweak; $list = @(if ($s) { $s.Changes })
    $list += [pscustomobject]@{ User = $User.User; Time = (Get-Date -Format s); Favorites = [Convert]::ToBase64String($old.Favorites); Resolve = [Convert]::ToBase64String($old.Resolve); After = [Convert]::ToBase64String($new.Favorites); Files = $files; Pins = @($dead | ForEach-Object { "$($_.Shortcut)$($_.Package)" }) }
    Save-AmState $script:AmPinTweak @{ Changes = $list }
    try {
        Write-AmPinValues $User $new.Favorites $new.Resolve
        foreach ($f in $files) { Move-Item -LiteralPath $f.From -Destination $f.To -Force -ErrorAction Stop }
    } catch {
        $e = $_.Exception.Message
        foreach ($f in $files) { if (Test-Path -LiteralPath $f.To) { Move-Item -LiteralPath $f.To -Destination $f.From -Force -ErrorAction SilentlyContinue } }
        Write-AmPinValues $User $old.Favorites $old.Resolve; throw "the pins were put back: $e"
    }
    foreach ($d in $dead) { Write-AmLog INFO "  taskbar pin '$($d.Shortcut)$($d.Package)' of $($User.User) removed: $($d.Why)" }
    @($dead | ForEach-Object { "$($_.Shortcut)$($_.Package)" })
}
function Repair-AmTaskbarPins {
    $n = 0; $bad = @()
    foreach ($u in @(Get-AmPinUsers)) {
        try {
            $r = @(Remove-AmDeadPins $u); $n += $r.Count
            if ($r.Count -and $u.Current) {
                Restart-AmExplorer
                # Explorer may have saved its old list in the moment before it was stopped. Then once more.
                if (@(Get-AmPins $u | Where-Object Why).Count) { [void](Remove-AmDeadPins $u); Restart-AmExplorer; if (@(Get-AmPins $u | Where-Object Why).Count) { throw 'Explorer brought the pins back' } }
            }
        } catch { $bad += "$($u.User): $($_.Exception.Message)" }
    }
    if ($bad.Count) { throw "$($bad -join ' | '). Right-click the blank icon on the taskbar and choose Unpin" }
    if ($n) { "$n dead pin(s) removed from the taskbar" } else { 'SKIP: every pin on the taskbar works' }
}
# Puts the pins back, but only where the taskbar was not changed since and the programs exist again. A pin
# without its program would just be blank again.
function Undo-AmTaskbarPins {
    $s = Get-AmState $script:AmPinTweak; if (-not $s -or -not @($s.Changes).Count) { return 'SKIP: no pin was removed' }
    $users = @(Get-AmPinUsers); $keep = @(); $n = 0; $here = $false; $l = @($s.Changes); [array]::Reverse($l)
    foreach ($c in $l) {
        $u = $users | Where-Object User -eq $c.User | Select-Object -First 1
        $ok = $u -and @($c.Files).Count -eq @($c.Pins).Count
        if ($ok) { $now = Read-AmRegValue $u.Root "$($u.Prefix)$script:AmTaskband" 'Favorites'; $ok = $now.Exists -and [Convert]::ToBase64String([byte[]]$now.Value) -eq $c.After }
        if ($ok) { foreach ($f in @($c.Files)) { if (-not (Test-Path -LiteralPath $f.To) -or (Test-AmProgramGone (Get-AmShortcutTarget $f.To))) { $ok = $false } } }
        if (-not $ok) { $keep += $c; continue }
        foreach ($f in @($c.Files)) { Move-Item -LiteralPath $f.To -Destination $f.From -Force -ErrorAction Stop }
        Write-AmPinValues $u ([Convert]::FromBase64String($c.Favorites)) ([Convert]::FromBase64String($c.Resolve)); $n += @($c.Pins).Count; $here = $here -or $u.Current
    }
    [array]::Reverse($keep); if ($keep.Count) { Save-AmState $script:AmPinTweak @{ Changes = $keep } } else { Clear-AmState $script:AmPinTweak }
    if ($here) { Restart-AmExplorer }
    if ($n) { "$n pin(s) put back" } else { 'SKIP: the programs of the removed pins are still missing, or the taskbar was changed since' }
}
