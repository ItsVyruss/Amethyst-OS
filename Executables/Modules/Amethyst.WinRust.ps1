# Amethyst and WinRust: sets up the Rust shell (https://github.com/HuhDept/WinRust) and removes it again.
#
# WinRust is a program of other people. It replaces the taskbar, the desktop, the file manager, search and the task
# manager. Amethyst does not ship it: it downloads one fixed version from the project's GitHub release and runs it only
# when the SHA-256 is the one in Config\winrust.json. WinRust.exe has no code signature, so that checksum is the check.
#
# What changes in Windows is done, recorded and undone by WinRust's own installer. Amethyst records which parts were
# there before, installs only the missing ones, checks the result, and on Undo removes only what it added.
#
# Win+Tab: Windows' Task View lives in File Explorer's shell. It does not work while rust-explorer is the shell. The
# tweak shell-keep-wintab keeps File Explorer as the shell (WinRust's own switch NativeDesktop) and with it Win+Tab.
$script:AmWinRustTweak = 'shell-winrust'
function Get-AmWinRustConfig {
    $c = Read-AmConfig 'winrust.json'
    if ($c.sha256 -notmatch '^[0-9a-f]{64}$' -or $c.version -notmatch '^v\d+\.\d+\.\d+$' -or $c.repo -notmatch '^[\w.-]+/[\w.-]+$') { throw 'Config\winrust.json is damaged' }
    if ($c.url -cne "https://github.com/$($c.repo)/releases/download/$($c.version)/WinRust.exe") { throw 'Config\winrust.json: the address does not belong to the version' }
    foreach ($x in $c.components) { if ($x.name -notmatch '^[a-z0-9-]+$' -or $x.file -notmatch '^[\w-]+\\[\w-]+\.exe$') { throw "Config\winrust.json: component '$($x.name)'" }; if ($x.name -in 'purge', 'debloat') { throw 'purge and debloat are never installed by Amethyst' } }
    foreach ($o in $c.options.PSObject.Properties) { if ($o.Name -notmatch '^topbar-[a-z-]+\.txt$') { throw "Config\winrust.json: option '$($o.Name)'" } }
    $c
}
function Get-AmWinRustHome { Join-Path $env:ProgramFiles 'WinRust\WinRust.exe' }
function Get-AmWinRustParts { foreach ($x in (Get-AmWinRustConfig).components) { if ([IO.File]::Exists((Join-Path $env:ProgramFiles $x.file))) { $x.name } } }
# 'v0.9.1', or '' when WinRust is not installed or does not say.
function Get-AmWinRustVersion {
    $h = Get-AmWinRustHome; if (-not [IO.File]::Exists($h)) { return '' }
    $f = Join-Path (Split-Path $h) 'version.txt'; $v = if ([IO.File]::Exists($f)) { [IO.File]::ReadAllText($f).Trim() } else { 'v' + ([string](Read-AmRegValue (Get-AmRoot 'HKLM') 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\WinRust' 'DisplayVersion').Value).Trim().TrimStart('v') }
    if ($v -match '^v\d+\.\d+\.\d+$') { $v } else { '' }
}
function ConvertTo-AmWinRustNumber([string]$Version) { if ($Version -match '^v(\d+\.\d+\.\d+)$') { [version]$Matches[1] } else { [version]'0.0.0' } }
# Is WinRust the shell instead of File Explorer? Then nobody may start explorer.exe as a second one.
function Test-AmRustShell {
    $r = Get-AmRoot 'HKCU'; $k = 'Software\rs-shell'
    [IO.File]::Exists((Join-Path $env:ProgramFiles 'rust-explorer\rs-shell.exe')) -and (Read-AmRegValue $r $k 'ReplaceExplorer').Value -eq 1 -and (Read-AmRegValue $r $k 'NativeDesktop').Value -ne 1
}
# Runs WinRust.exe and returns its exit code and text. The programs it starts can keep the output open, so the text is
# only waited for a few seconds after the end.
function Invoke-AmWinRust([string]$Exe, [string]$Arguments, [int]$Minutes = 15) {
    $i = New-Object Diagnostics.ProcessStartInfo $Exe, $Arguments; $i.UseShellExecute = $false; $i.CreateNoWindow = $true; $i.RedirectStandardOutput = $true; $i.StandardOutputEncoding = [Text.Encoding]::UTF8
    $p = [Diagnostics.Process]::Start($i); $t = $p.StandardOutput.ReadToEndAsync()
    if (-not $p.WaitForExit($Minutes * 60000)) { & taskkill.exe /PID $p.Id /T /F 2>&1 | Out-Null; throw "WinRust did not finish within $Minutes minutes and was stopped" }
    [pscustomobject]@{ Code = $p.ExitCode; Text = $(if ($t.Wait(5000)) { $t.Result.Trim() } else { '' }) }
}
# The verified download. Install.ps1 does all checks and the retries.
function Get-AmWinRustFile($Config) {
    & (Join-Path $PSHOME 'powershell.exe') -NoProfile -ExecutionPolicy Bypass -File (Join-Path $script:AmRoot 'Install.ps1') -Name WinRust -Url $Config.url -Sha256 $Config.sha256 -DownloadOnly | Out-Null
    $f = Join-Path $script:AmBackupRoot 'Downloads\WinRust.exe'
    if ($LASTEXITCODE -ne 0 -or -not [IO.File]::Exists($f)) { throw 'WinRust could not be downloaded or did not pass the check (details in Amethyst-Apply.log). Is an antivirus program blocking it, or is there no Internet?' }
    $f
}
# Asks WinRust what it would install, before anything changes. It has to be exactly what Amethyst wants.
function Test-AmWinRustPlan([string]$Text, [string[]]$Parts) {
    try { $n = @(($Text | ConvertFrom-Json).components | ForEach-Object { [string]$_.name }) } catch { throw 'WinRust did not answer the check before the installation' }
    $d = @(Compare-Object @($Parts | Sort-Object) @($n | Sort-Object)); if (-not $n.Count -or $d.Count) { throw "WinRust would install something else ($($n -join ', '))" }
}
# Settings of the taskbar: small text files; a missing file is the default. Returns what was there before.
function Set-AmWinRustOptions($Options) {
    $old = [ordered]@{}
    foreach ($o in @($Options.PSObject.Properties)) {
        $f = Join-Path $env:APPDATA $o.Name; $old[$o.Name] = if ([IO.File]::Exists($f)) { [IO.File]::ReadAllText($f) } else { $null }
        if ($null -eq $o.Value) { if ([IO.File]::Exists($f)) { [IO.File]::Delete($f) } } else { [IO.File]::WriteAllText($f, [string]$o.Value) }
    }
    [pscustomobject]$old
}
# Removes the given parts, the desktop before the taskbar. Returns what is still there.
function Remove-AmWinRustParts([string]$Exe, [string[]]$Parts, [bool]$Everything) {
    if ($Everything) { [void](Invoke-AmWinRust $Exe 'rollback --yes') }
    else { $l = @($Parts); [array]::Reverse($l); foreach ($n in $l) { [void](Invoke-AmWinRust $Exe "uninstall $n") } }
    $now = @(Get-AmWinRustParts); @($Parts | Where-Object { $now -contains $_ })
}
function Install-AmWinRust {
    $c = Get-AmWinRustConfig
    if ($env:PROCESSOR_ARCHITECTURE -ne $c.architecture) { return "SKIP: WinRust has no release for this kind of processor ($env:PROCESSOR_ARCHITECTURE)" }
    $had = @(Get-AmWinRustParts); $need = @($c.components | ForEach-Object { $_.name } | Where-Object { $had -notcontains $_ })
    if ($had -contains 'rust-explorer-app') { throw 'remove "WinRust Explorer" in WinRust first: it cannot be installed together with the Rust shell' }
    $s = Get-AmState $script:AmWinRustTweak
    # An earlier try that was interrupted: what it added still counts as added by Amethyst.
    $mine = @(if ($s) { @($s.Added) }) ; $fresh = if ($s) { [bool]$s.Fresh } else { -not $had.Count -and -not [IO.File]::Exists((Get-AmWinRustHome)) }
    $ver = Get-AmWinRustVersion; $exe = Get-AmWinRustHome; $dl = $null
    if ($need.Count -or (ConvertTo-AmWinRustNumber $ver) -lt (ConvertTo-AmWinRustNumber $c.version)) { if (-not $ver -or (ConvertTo-AmWinRustNumber $ver) -lt (ConvertTo-AmWinRustNumber $c.version)) { $dl = Get-AmWinRustFile $c; $exe = $dl } }
    try {
        if ($need.Count) { Test-AmWinRustPlan (Invoke-AmWinRust $exe "install $($need -join ' ') --dry-run --json" 2).Text $need }
        $opt = if ($s -and $s.Options) { [void](Set-AmWinRustOptions $c.options); $s.Options } else { Set-AmWinRustOptions $c.options }
        $rec = @{ Version = $c.version; Fresh = $fresh; Had = $(if ($s) { @($s.Had) } else { $had }); Added = @($mine + $need | Select-Object -Unique); Options = $opt; Colors = [bool]($s -and $s.Colors) }
        Save-AmState $script:AmWinRustTweak $rec   # before the first change, so that Undo knows even after a power cut
        $text = ''
        if ($need.Count) { try { $text = (Invoke-AmWinRust $exe "install $($need -join ' ') --yes").Text } catch { $text = $_.Exception.Message } }   # what counts is what is there afterwards
        if ($dl -and $had.Count) { [void](Invoke-AmWinRust $exe 'update all') }
        $now = @(Get-AmWinRustParts); $lost = @($need | Where-Object { $now -notcontains $_ }); $broken = @($c.components | Where-Object { $_.shell -and $now -notcontains $_.name })
        if ($broken.Count) {
            # A desktop without a taskbar, or the other way round, is worse than none: take everything back.
            $rest = @(Remove-AmWinRustParts $exe $need $fresh); [void](Set-AmWinRustOptions $opt)
            if (-not $rest.Count) { if ($s) { Save-AmState $script:AmWinRustTweak $s } else { Clear-AmState $script:AmWinRustTweak } }
            $tail = ($text -split '\r?\n' | Select-Object -Last 3) -join ' '
            throw "WinRust could not install $(@($broken | ForEach-Object { $_.name }) -join ' and '). $(if ($rest.Count) { "Still there: $($rest -join ', '). Undo this tweak." } else { 'Everything it added was removed again.' }) $tail"
        }
        $rec.Added = @($rec.Added | Where-Object { $now -contains $_ })
        if ($fresh) {
            if (-not $c.autoUpdate) { [void](Invoke-AmWinRust (Get-AmWinRustHome) 'autoupdate off' 2) }
            $d = Join-Path $env:ProgramData 'WinRust'; $f = Join-Path $d 'colors.txt'
            if ([IO.Directory]::Exists($d) -and -not [IO.File]::Exists($f)) { [IO.File]::WriteAllText($f, ($c.colors -replace ';', "`n")); $rec.Colors = $true }
        }
        Save-AmState $script:AmWinRustTweak $rec
        "WinRust $($c.version): $($now.Count) of $(@($c.components).Count) parts are installed$(if ($lost.Count) { "; not installed: $($lost -join ', ') (blocked by an antivirus program?)" })"
    } finally { if ($dl) { [IO.File]::Delete($dl) } }
}
function Uninstall-AmWinRust {
    $s = Get-AmState $script:AmWinRustTweak; if (-not $s) { return 'SKIP: WinRust was not installed by Amethyst' }
    $now = @(Get-AmWinRustParts); $mine = @($s.Added | Where-Object { $now -contains $_ }); $dl = $null
    if ($mine.Count) {
        $exe = Get-AmWinRustHome; if (-not [IO.File]::Exists($exe)) { $dl = Get-AmWinRustFile (Get-AmWinRustConfig); $exe = $dl }   # taken by an antivirus program
        # Parts you installed yourself later stay.
        try { $rest = @(Remove-AmWinRustParts $exe $mine ([bool]$s.Fresh -and -not @($now | Where-Object { $mine -notcontains $_ }).Count)) } finally { if ($dl) { [IO.File]::Delete($dl) } }
        if ($rest.Count) { throw "WinRust did not remove $($rest -join ', '). Open Settings > Apps > WinRust > Uninstall. If the screen stays empty: Ctrl+Alt+Del > Task Manager > Run new task > explorer.exe" }
    }
    if ($s.Options) { [void](Set-AmWinRustOptions $s.Options) }
    $f = Join-Path $env:ProgramData 'WinRust\colors.txt'; if ($s.Colors -and [IO.File]::Exists($f)) { [IO.File]::Delete($f) }
    # Without the search of WinRust, the one of Windows has to come back.
    if (@(Get-AmWinRustParts) -notcontains 'rust-search' -and @($script:AmOrig.Values | Where-Object { $_.Tweak -eq 'search-host-off' }).Count) { Invoke-AmTweakUndo (Get-AmTweak 'search-host-off') }
    Clear-AmState $script:AmWinRustTweak
    "$($mine.Count) part(s) of WinRust removed. Sign out and in again to finish."
}
# The newest release, from the address GitHub forwards to. Reads one header, sends nothing about the PC.
function Get-AmWinRustLatest {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $q = [Net.HttpWebRequest]::Create("https://github.com/$((Get-AmWinRustConfig).repo)/releases/latest"); $q.Method = 'HEAD'; $q.AllowAutoRedirect = $false; $q.UserAgent = 'AmethystPlaybook'; $q.Timeout = 20000
    $a = $q.GetResponse(); try { $l = [string]$a.Headers['Location'] } finally { $a.Close() }
    if ($l -match '/releases/tag/(v\d+\.\d+\.\d+)$') { $Matches[1] } else { throw 'GitHub did not name the newest version of WinRust' }
}
function Write-AmWinRustStatus {
    $c = Get-AmWinRustConfig; $now = @(Get-AmWinRustParts); $v = Get-AmWinRustVersion
    Write-Host "  Installed: $(if ($v) { $v } else { 'no' })   tested by Amethyst with: $($c.version)"
    foreach ($x in $c.components) { Write-Host ('  {0} {1,-16} {2}' -f $(if ($now -contains $x.name) { '[x]' } else { '[ ]' }), $x.name, $x.what) }
    Write-Host "  The shell is: $(if (Test-AmRustShell) { 'WinRust (Win+Tab does not work; tweak shell-keep-wintab brings it back)' } else { 'File Explorer (Win+Tab works)' })"
}
# One update, only when you ask for it. WinRust downloads it and checks the signature of its project before using it.
function Update-AmWinRust {
    $v = Get-AmWinRustVersion; if (-not $v) { return 'SKIP: WinRust is not installed' }
    $new = Get-AmWinRustLatest; if ((ConvertTo-AmWinRustNumber $new) -le (ConvertTo-AmWinRustNumber $v)) { return "SKIP: WinRust $v is the newest version" }
    $r = Invoke-AmWinRust (Get-AmWinRustHome) "autoupdate approved $new"; $now = Get-AmWinRustVersion
    if ($r.Code -ne 0 -or $now -ne $new) { throw "WinRust stayed at $now. $(($r.Text -split '\r?\n' | Select-Object -Last 2) -join ' ')" }
    "WinRust updated from $v to $new. The programs change after the next sign-in."
}
