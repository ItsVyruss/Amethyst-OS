# Amethyst engine: reads, applies, checks and undoes tweaks. Used by Tweaks.ps1 (playbook and command
# line) and SelfTest.ps1. Loaded by Amethyst.Load.ps1; do not run it on its own.
#
# Records, all in C:\AmethystBackup\Tweaks:
#   registry-originals.json   original registry values (first original wins, removed after a successful undo)
#   settings-originals.json   original values of everything that is not a plain registry value (providers)
#   journal.jsonl             every change: time, user, component, intention, before, after, result
#   history.csv               short list of the same actions, kept for older versions

$script:AmTweakDir = Join-Path $script:AmBackupRoot 'Tweaks'
$script:AmOrigFile = Join-Path $script:AmTweakDir 'registry-originals.json'
$script:AmHistFile = Join-Path $script:AmTweakDir 'history.csv'
New-Item -ItemType Directory -Path (Join-Path $script:AmTweakDir 'state') -Force | Out-Null
$script:AmUserSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$script:AmDefaultHiveLoaded = $false
$script:AmDefaultHiveName = 'AME_DEFAULT_PROFILE'

# ------------------------------------------------------------------ protected areas --------------
# Nothing in Amethyst may change Microsoft Defender, Windows Security, SmartScreen, the firewall or the
# virtualization-based protections. Every registry write, service change and task change passes this check.
$script:AmBlockedPath = '\\Windows Defender|\\Microsoft Antimalware|\\Windows Security Health|\\SecurityHealthService|SmartScreen|\\WindowsFirewall(\\|$)|\\SharedAccess\\Parameters\\FirewallPolicy|\\DeviceGuard(\\|$)|\\CredentialGuard|\\Control\\Lsa(\\|$)|\\Control\\CI(\\|$)|\\WTDS(\\|$)'
$script:AmBlockedName = 'SmartScreen|^DisableAntiSpyware$|^DisableAntiVirus$|TamperProtection|^EnableWebContentEvaluation$'
$script:AmBlockedService = '^(WinDefend|WdNisSvc|WdNisDrv|WdFilter|WdBoot|Sense|MDCoreSvc|SecurityHealthService|wscsvc|mpssvc|mpsdrv|BFE|webthreatdefsvc|webthreatdefusersvc(_.*)?|SgrmBroker|SgrmAgent|MsSecFlt|MsSecCore|MsSecWfp|AppIDSvc|wuauserv|UsoSvc|WaaSMedicSvc|TrustedInstaller|EventLog|Schedule|CryptSvc|RpcSs|DcomLaunch|LSM|SamSs)$'
function Assert-AmAllowed([string]$Path, [string]$Name) {
    if ($Path -match $script:AmBlockedPath -or $Name -match $script:AmBlockedName) { throw "blocked: '$Path' belongs to Windows Security, which Amethyst never changes" }
    if ($Path -match '\\Services\\([^\\]+)$' -and $Matches[1] -match $script:AmBlockedService) { throw "blocked: the service '$($Matches[1])' is protected" }
}

# Write to a temporary file, then swap: a crash or full disk never leaves a damaged record behind.
function Write-AmFileSafe([string]$Path, [string]$Text) {
    $tmp = "$Path.new"
    [IO.File]::WriteAllText($tmp, $Text, (New-Object Text.UTF8Encoding($true)))
    if (Test-Path -LiteralPath $Path) { [IO.File]::Replace($tmp, $Path, "$Path.bak") } else { [IO.File]::Move($tmp, $Path) }
}

$script:AmJournalFile = Join-Path $script:AmTweakDir 'journal.jsonl'
$script:AmRun = '{0}-{1}' -f (Get-Date -Format 'yyyyMMdd-HHmmss'), $PID   # one id per program start: "undo the last run"
# Keep the journal small: above 4 MB it is moved aside once (journal.old.jsonl) and started again.
if ((Test-Path -LiteralPath $script:AmJournalFile) -and (Get-Item -LiteralPath $script:AmJournalFile).Length -gt 4MB) { Move-Item -LiteralPath $script:AmJournalFile -Destination (Join-Path $script:AmTweakDir 'journal.old.jsonl') -Force -ErrorAction SilentlyContinue }
function Add-AmJournal {
    param([string]$Action, [string]$Id, [string]$Component, [string]$Stage, [string]$Intended, $Before, $After, [string]$Result, [string]$Detail)
    $row = [ordered]@{ Time = (Get-Date).ToString('o'); Run = $script:AmRun; User = "$env:USERDOMAIN\$env:USERNAME"; Action = $Action; Id = $Id; Component = $Component; Stage = $Stage
                       Intended = $Intended; Before = $Before; After = $After; Result = $Result; Detail = $Detail }
    $line = ([pscustomobject]$row | ConvertTo-Json -Compress -Depth 4) + "`r`n"
    for ($try = 1; ; $try++) {   # a repair in the background may be writing at the same moment
        try { [IO.File]::AppendAllText($script:AmJournalFile, $line, (New-Object Text.UTF8Encoding($false))); return } catch { if ($try -ge 5) { throw }; Start-Sleep -Milliseconds 100 }
    }
}
function Get-AmJournal([int]$Last = 500) {
    if (-not (Test-Path $script:AmJournalFile)) { return }
    foreach ($l in (Get-Content $script:AmJournalFile -Tail $Last -Encoding UTF8)) { try { $l | ConvertFrom-Json } catch { } }
}

function Get-AmRisk($t) {
    if ($t.Risk) { return $t.Risk }
    switch ($t.Tier) { 'Safe' { 'Low' } 'Recommended' { 'Low' } 'Advanced' { 'Medium' } 'Experimental' { 'High' } default { 'Undo only' } }
}
# Reg = fixed list. RegFrom = scriptblock for values whose keys depend on the PC (one per network interface...).
function Get-AmTweakReg($t) {
    @($t.Reg | Where-Object { $_ })
    if ($t.RegFrom) { @(& $t.RegFrom | Where-Object { $_ }) }
}
function Get-AmSubKeyNames([string]$Key) {
    $tg = @(Resolve-AmRegTargets $Key -CurrentOnly)[0]
    try { $k = $tg.Root.OpenSubKey($tg.Sub, $false) } catch [Security.SecurityException] { return }   # a key only Windows itself may read
    if (-not $k) { return }
    try { $k.GetSubKeyNames() } finally { $k.Close() }
}
function Get-AmTweakSettings($t) {
    if ($t.Settings) { @($t.Settings) }
    if ($t.SettingsFrom) { try { @(& $t.SettingsFrom) } catch { } }
}

# ------------------------------------------------------------------ environment detection ------
function Get-AmEnvironment {
    $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $battery = @(Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue).Count -gt 0
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction SilentlyContinue
    [pscustomobject]@{
        Build          = [int]$cv.CurrentBuildNumber
        UBR            = [int]$cv.UBR
        DisplayVersion = [string]$cv.DisplayVersion
        Edition        = [string]$cv.EditionID
        ProductName    = [string]$cv.ProductName
        IsPortable     = $battery
        IsVM           = [bool]($cs -and ("$($cs.Manufacturer) $($cs.Model)" -match 'Virtual|VMware|KVM|QEMU|VirtualBox|Hyper-V|Xen|Parallels'))
        User           = "$env:USERDOMAIN\$env:USERNAME"
    }
}
$script:AmEnv = Get-AmEnvironment

# ------------------------------------------------------------------ registry helpers (.NET) ----
# The only place that opens a registry hive. The offline tests replace this function with an in-memory registry.
function Get-AmRoot([string]$Hive) {
    switch ($Hive) {
        'HKLM' { return [Microsoft.Win32.Registry]::LocalMachine }
        'HKCU' { return [Microsoft.Win32.Registry]::CurrentUser }
        'HKU'  { return [Microsoft.Win32.Registry]::Users }
        default { throw "unknown registry hive '$Hive'" }
    }
}

function ConvertTo-AmRegData([string]$Type, $Value) {
    switch ($Type) {
        'DWord'       { if ($Value -is [int]) { return [int]$Value }; return [BitConverter]::ToInt32([BitConverter]::GetBytes([uint32]$Value), 0) }
        'QWord'       { return [int64]$Value }
        'Binary'      { return , [byte[]]$Value }   # the comma keeps the array type: SetValue refuses object[]
        'MultiString' { return , [string[]]@($Value) }
        default       { return [string]$Value }
    }
}

function Read-AmRegValue($Root, [string]$Sub, [string]$Name) {
    $k = $Root.OpenSubKey($Sub, $false)
    if (-not $k) { return @{ Exists = $false; KeyExists = $false } }
    try {
        $v = $k.GetValue($Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        if ($null -eq $v) { return @{ Exists = $false; KeyExists = $true } }
        return @{ Exists = $true; KeyExists = $true; Kind = [string]$k.GetValueKind($Name); Value = $v }
    } finally { $k.Close() }
}

function Write-AmRegValue($Root, [string]$Sub, [string]$Name, [string]$Type, $Value) {
    Assert-AmAllowed "$($Root.Name)\$Sub" $Name
    $k = $Root.CreateSubKey($Sub)
    if (-not $k) { throw "cannot open or create key $Sub" }
    try { $k.SetValue($Name, (ConvertTo-AmRegData $Type $Value), [Microsoft.Win32.RegistryValueKind]$Type) } finally { $k.Close() }
}

function Remove-AmRegValue($Root, [string]$Sub, [string]$Name) {
    Assert-AmAllowed "$($Root.Name)\$Sub" $Name
    $k = $Root.OpenSubKey($Sub, $true)
    if (-not $k) { return }
    try { $k.DeleteValue($Name, $false) } finally { $k.Close() }
}

function Test-AmRegEqual($Current, [string]$Type, $Value) {
    if (-not $Current.Exists) { return $false }
    $want = ConvertTo-AmRegData $Type $Value
    switch ($Type) {
        'Binary'      { return ((@($Current.Value) -join ',') -eq (@($want) -join ',')) }
        'MultiString' { return ((@($Current.Value) -join "`n") -eq (@($want) -join "`n")) }
        'DWord'       { return ($Current.Kind -eq 'DWord' -and [int]$Current.Value -eq $want) }
        'QWord'       { return ($Current.Kind -eq 'QWord' -and [int64]$Current.Value -eq $want) }
        default       { return ($Current.Kind -in 'String', 'ExpandString' -and [string]$Current.Value -ceq $want) }
    }
}

# Is the value already as the tweak wants it?
function Test-AmRegDone($Current, $r) {
    if (-not $Current.Exists) { return [bool]($r.Delete -or $r.SameMissing) }
    if (@($r.Same).Count -and @($r.Same) -contains $Current.Value) { return $true }
    if ($r.Delete) { return $false }
    return (Test-AmRegEqual $Current $r.Type $r.Value)
}

# A catalog key "HKLM\..." / "HKCU\..." maps to one or more concrete targets. During the playbook
# HKCU also targets the Default profile (new users) when -IncludeDefaultProfile loaded it.
function Resolve-AmRegTargets([string]$Key, [switch]$CurrentOnly) {
    if ($Key -match '^(HKLM|HKEY_LOCAL_MACHINE)\\(.+)$') {
        return @(@{ Tag = 'HKLM'; Root = (Get-AmRoot 'HKLM'); Sub = $Matches[2] })
    }
    if ($Key -match '^(HKCU|HKEY_CURRENT_USER)\\(.+)$') {
        $sub = $Matches[2]
        $t = @(@{ Tag = "HKCU[$script:AmUserSid]"; Root = (Get-AmRoot 'HKCU'); Sub = $sub })
        if ($script:AmDefaultHiveLoaded -and -not $CurrentOnly) {
            $t += @{ Tag = 'HKCU[DEFAULT]'; Root = (Get-AmRoot 'HKU'); Sub = "$script:AmDefaultHiveName\$sub" }
        }
        return $t
    }
    throw "unsupported registry hive in '$Key' (use HKLM\ or HKCU\)"
}

function Mount-AmDefaultHive {
    $dir = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList' -ErrorAction SilentlyContinue).Default
    if (-not $dir) { $dir = Join-Path $env:SystemDrive 'Users\Default' }
    $dat = Join-Path ([Environment]::ExpandEnvironmentVariables($dir)) 'NTUSER.DAT'
    if (-not (Test-Path -LiteralPath $dat)) { Write-AmLog WARN "Default profile hive not found ($dat): HKCU tweaks apply to the current user only"; return }
    $out = & reg.exe load "HKU\$script:AmDefaultHiveName" "$dat" 2>&1
    if ($LASTEXITCODE -eq 0) { $script:AmDefaultHiveLoaded = $true; Write-AmLog INFO "Default profile hive loaded: HKCU tweaks also apply to new user accounts" }
    else { Write-AmLog WARN "Could not load the Default profile hive ($out): HKCU tweaks apply to the current user only" }
}

function Dismount-AmDefaultHive {
    if (-not $script:AmDefaultHiveLoaded) { return }
    for ($i = 0; $i -lt 5; $i++) {
        [GC]::Collect(); [GC]::WaitForPendingFinalizers()
        & reg.exe unload "HKU\$script:AmDefaultHiveName" 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { $script:AmDefaultHiveLoaded = $false; return }
        Start-Sleep -Milliseconds 500
    }
    Write-AmLog WARN "Default profile hive could not be unloaded; it is released at the next restart"
}

# ------------------------------------------------------------------ originals + state store -----
# Reads a record file. If it is damaged, the copy from the write before (.bak) is used, and the damaged file is kept
# under another name: starting with an empty record would lose the only way back.
function Read-AmRecords([string]$Path) {
    $h = @{}; if (-not (Test-Path -LiteralPath $Path)) { return $h }
    foreach ($f in $Path, "$Path.bak") {
        if (-not (Test-Path -LiteralPath $f)) { continue }
        try {
            $o = Get-Content -LiteralPath $f -Raw -Encoding UTF8 | ConvertFrom-Json; if ($o -isnot [Management.Automation.PSCustomObject]) { throw 'the file is empty or cut off' }
            foreach ($p in $o.PSObject.Properties) { $h[$p.Name] = $p.Value }
            if ($f -ne $Path) { Copy-Item -LiteralPath $Path -Destination "$Path.damaged-$(Get-Date -Format yyyyMMdd-HHmmss)"; Copy-Item -LiteralPath $f -Destination $Path -Force; Write-AmLog WARN "$(Split-Path -Leaf $Path) was damaged; the copy from the change before is used" }
            return $h
        } catch { Write-AmLog WARN "$(Split-Path -Leaf $f) cannot be read: $($_.Exception.Message)"; $h = @{} }
    }
    Copy-Item -LiteralPath $Path -Destination "$Path.damaged-$(Get-Date -Format yyyyMMdd-HHmmss)" -ErrorAction SilentlyContinue
    Write-AmLog FAILED "$(Split-Path -Leaf $Path) and its copy are damaged. Tweaks applied earlier can only be undone with Restore.ps1 or a restore point. The damaged file was kept."
    return $h
}
$script:AmOrig = Read-AmRecords $script:AmOrigFile
function Save-AmOriginals {
    $o = [ordered]@{}; foreach ($k in ($script:AmOrig.Keys | Sort-Object)) { $o[$k] = $script:AmOrig[$k] }
    Write-AmFileSafe $script:AmOrigFile ([pscustomobject]$o | ConvertTo-Json -Depth 5)
}
function Get-AmOrigKey($Target, [string]$Name) { "$($Target.Tag)\$($Target.Sub -replace "^$script:AmDefaultHiveName\\", '')|$Name" }

function Save-AmOriginalValue($Target, [string]$Name, [string]$TweakId) {
    Assert-AmAllowed "$($Target.Root.Name)\$($Target.Sub)" $Name
    $key = Get-AmOrigKey $Target $Name
    if ($script:AmOrig.ContainsKey($key)) { return $false }   # first original wins
    $c = Read-AmRegValue $Target.Root $Target.Sub $Name
    $data = $null
    if ($c.Exists) {
        switch ($c.Kind) {
            'Binary'      { $data = [Convert]::ToBase64String([byte[]]$c.Value) }
            'MultiString' { $data = @($c.Value) }
            'QWord'       { $data = [string]$c.Value }
            default       { $data = $c.Value }
        }
    }
    $script:AmOrig[$key] = [pscustomobject]@{ Existed = [bool]$c.Exists; Kind = $c.Kind; Data = $data; Tweak = $TweakId; Saved = (Get-Date -Format s) }
    # Persist BEFORE the caller writes the new value: if the run is interrupted (AME cancelled,
    # power loss) every changed value still has its original on disk for Undo / Restore.ps1.
    Save-AmOriginals
    return $true
}

function Get-AmStateDir([string]$TweakId) {
    $d = Join-Path $script:AmTweakDir "state\$TweakId"
    if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
    return $d
}
function Save-AmState([string]$TweakId, $Object) { ($Object | ConvertTo-Json -Depth 6) | Set-Content -Path (Join-Path (Get-AmStateDir $TweakId) 'state.json') -Encoding UTF8 }
function Get-AmState([string]$TweakId) {
    $f = Join-Path $script:AmTweakDir "state\$TweakId\state.json"
    if (Test-Path $f) { return (Get-Content $f -Raw | ConvertFrom-Json) } else { return $null }
}
function Clear-AmState([string]$TweakId) { Remove-Item (Join-Path $script:AmTweakDir "state\$TweakId\state.json") -Force -ErrorAction SilentlyContinue }

function Add-AmHistory([string]$Action, [string]$TweakId, [string]$Result, [string]$Detail) {
    $row = [pscustomobject]@{ Time = (Get-Date -Format s); User = $script:AmEnv.User; Build = "$($script:AmEnv.Build).$($script:AmEnv.UBR)"; Action = $Action; Id = $TweakId; Result = $Result; Detail = $Detail }
    try { $row | Export-Csv -Path $script:AmHistFile -Append -NoTypeInformation -Encoding UTF8 } catch { }
}

# ------------------------------------------------------------------ helpers used by catalog ----
# Shortcuts are MOVED to the backup folder (never deleted) and moved back by Restore-AmShortcuts.
function Move-AmShortcuts([string]$Id, [scriptblock]$Filter) {
    $roots = @((Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'), (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs'))
    $ws = New-Object -ComObject WScript.Shell
    $store = Join-Path (Get-AmStateDir $Id) 'files'
    New-Item -ItemType Directory -Path $store -Force | Out-Null
    $moved = @(); $prev = Get-AmState $Id; if ($prev) { $moved = @($prev.Moved) }
    foreach ($root in $roots) {
        if (-not (Test-Path -LiteralPath $root)) { continue }
        foreach ($f in Get-ChildItem -LiteralPath $root -Filter '*.lnk' -Recurse -File -Force -ErrorAction SilentlyContinue) {
            $target = $null
            try { $target = $ws.CreateShortcut($f.FullName).TargetPath } catch { }
            $reason = & $Filter $f $target
            if (-not $reason) { continue }
            $dest = Join-Path $store ([guid]::NewGuid().ToString() + '.lnk')
            try {
                Move-Item -LiteralPath $f.FullName -Destination $dest -Force -ErrorAction Stop
                $moved += [pscustomobject]@{ From = $f.FullName; To = $dest; Reason = $reason }
                Write-AmLog INFO "  moved '$($f.FullName)' ($reason)"
            } catch { Write-AmLog WARN "  could not move '$($f.FullName)': $($_.Exception.Message)" }
        }
    }
    Save-AmState $Id @{ Moved = $moved }
    "$(@($moved).Count) shortcut(s) moved to $store"
}
function Restore-AmShortcuts([string]$Id) {
    $s = Get-AmState $Id
    if (-not $s -or -not $s.Moved) { return 'SKIP: nothing was moved' }
    $n = 0; $left = @()
    foreach ($m in @($s.Moved)) {
        if (-not (Test-Path -LiteralPath $m.To)) { continue }
        try {
            $dir = Split-Path -Parent $m.From
            if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
            Move-Item -LiteralPath $m.To -Destination $m.From -Force -ErrorAction Stop; $n++
            & icacls.exe $m.From /reset /Q 2>&1 | Out-Null   # permissions of the Start menu folder, not of the backup folder
        } catch { $left += $m }
    }
    Save-AmState $Id @{ Moved = $left }
    if ($left.Count) { throw "$n restored, $($left.Count) could not be moved back" }
    "$n shortcut(s) restored"
}

# Startup entries: disabled through StartupApproved (exactly what Task Manager does). The original
# StartupApproved data (or its absence) is recorded and put back by Restore-AmStartupApproved.
function Read-AmRunEntries([string]$Hive) {
    $root = Get-AmRoot $Hive
    $k = $root.OpenSubKey('Software\Microsoft\Windows\CurrentVersion\Run', $false)
    if (-not $k) { return @() }
    try { return @($k.GetValueNames()) } finally { $k.Close() }
}
function Set-AmStartupApproved([string]$Hive, [string]$Name, [bool]$Enabled, [string]$Id) {
    $root = Get-AmRoot $Hive
    $sub = 'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
    $c = Read-AmRegValue $root $sub $Name
    if ($c.Exists -and ([byte[]]$c.Value)[0] -eq 3) { return $false }   # already disabled
    $s = Get-AmState $Id; $list = @(); if ($s) { $list = @($s.Entries) }
    if (-not ($list | Where-Object { $_.Hive -eq $Hive -and $_.Name -eq $Name })) {
        $list += [pscustomobject]@{ Hive = $Hive; Name = $Name; Existed = [bool]$c.Exists; Data = $(if ($c.Exists) { [Convert]::ToBase64String([byte[]]$c.Value) } else { $null }) }
        Save-AmState $Id @{ Entries = $list }
    }
    $data = [byte[]](0x03, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
    [BitConverter]::GetBytes((Get-Date).ToFileTimeUtc()).CopyTo($data, 4)
    Write-AmRegValue $root $sub $Name 'Binary' $data
    Write-AmLog INFO "  startup entry disabled: $Hive\Run\$Name"
    return $true
}
function Restore-AmStartupApproved([string]$Id) {
    $s = Get-AmState $Id
    if (-not $s -or -not $s.Entries) { return 'SKIP: nothing was disabled' }
    $sub = 'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
    foreach ($e in @($s.Entries)) {
        $root = Get-AmRoot $e.Hive
        if ($e.Existed) { Write-AmRegValue $root $sub $e.Name 'Binary' ([Convert]::FromBase64String($e.Data)) } else { Remove-AmRegValue $root $sub $e.Name }
    }
    Clear-AmState $Id
    "$(@($s.Entries).Count) startup entr(y/ies) restored"
}

function Get-AmSupport($t) {
    if ($t.MinBuild -and $script:AmEnv.Build -lt $t.MinBuild) { return "needs build $($t.MinBuild)+ (this PC: $($script:AmEnv.Build))" }
    if ($t.MaxBuild -and $script:AmEnv.Build -gt $t.MaxBuild) { return "only for builds up to $($t.MaxBuild) (this PC: $($script:AmEnv.Build))" }
    if ($t.DesktopOnly -and $script:AmEnv.IsPortable) { return 'desktop-only tweak: a battery was detected (laptop/tablet)' }
    foreach ($r in @(Get-AmTweakReg $t)) {
        if (-not $r.RequireKey) { continue }
        foreach ($tg in @(Resolve-AmRegTargets $r.Key -CurrentOnly)) {
            $c = Read-AmRegValue $tg.Root $tg.Sub $r.Name
            if (-not $c.KeyExists) { return "registry key not present on this build: $($r.Key)" }
        }
    }
    foreach ($c in @($t.When | Where-Object { $_ })) { if (-not (Test-AmCondition $c)) { return "not for this PC: $(Get-AmConditionText $c)" } }
    if ($t.Requires) { $why = & $t.Requires; if ($why) { return [string]$why } }
    if ($t.SettingsFrom -and -not @(Get-AmTweakSettings $t).Count) { return 'no device on this PC has this setting' }
    if ($t.RegFrom -and -not @(Get-AmTweakReg $t).Count) { return 'nothing on this PC to change' }
    return $null
}

# Applied | Partial | NotApplied | Unknown (scripted tweak without a readable state) | One-time
function Get-AmTweakState($t) {
    $total = 0; $match = 0; $unread = 0
    foreach ($r in @(Get-AmTweakReg $t)) {
        if (-not $r) { continue }
        foreach ($tg in @(Resolve-AmRegTargets $r.Key -CurrentOnly)) {
            $total++
            $c = Read-AmRegValue $tg.Root $tg.Sub $r.Name
            if (Test-AmRegDone $c $r) { $match++ }
        }
    }
    foreach ($s in @(Get-AmTweakSettings $t)) {
        $total++
        try { $cur = Get-AmProviderValue $s.Kind $s.Target; if ($null -eq $cur) { $unread++ } elseif (Test-AmSettingEqual $s.Kind $cur $s.Value) { $match++ } } catch { $unread++ }
    }
    $test = $null
    if ($t.Test) { try { $test = & $t.Test } catch { $test = $null } }
    if ($total -eq 0) {
        if ($t.Reversible -eq 'No') { return 'One-time' }
        if ($null -eq $test) { return 'Unknown' }
        if ($test) { return 'Applied' } else { return 'NotApplied' }
    }
    if ($null -ne $test) { $total++; if ($test) { $match++ } }
    if ($match -eq $total) { return 'Applied' }
    if ($unread -and $match + $unread -eq $total) { return 'Unknown' }   # could not be read (for example: not started as administrator)
    if ($match -eq 0) { return 'NotApplied' }
    return 'Partial'
}

# ------------------------------------------------------------------ conflicts and order ----------
# Two tweaks conflict when a tweak names the other one (Conflicts = @('id')), or when both write a different
# value to the same place. Returns the ids of the tweaks that conflict with this one.
function Get-AmConflicts($t) {
    if (-not $script:AmWriters) {
        $script:AmWriters = @{}
        foreach ($x in $AmTweaks | Where-Object Tier -ne 'Retired') {
            foreach ($r in @($x.Reg | Where-Object { $_ })) { $k = "$($r.Key)|$($r.Name)".ToLower(); if (-not $script:AmWriters[$k]) { $script:AmWriters[$k] = @() }; $script:AmWriters[$k] += , @($x.Id, $(if ($r.Delete) { '(deleted)' } else { [string]($r.Value -join ',') })) }
            foreach ($s in @($x.Settings | Where-Object { $_ })) { $k = "$($s.Kind)|$($s.Target)".ToLower(); if (-not $script:AmWriters[$k]) { $script:AmWriters[$k] = @() }; $script:AmWriters[$k] += , @($x.Id, [string]$s.Value) }
        }
    }
    $ids = @($t.Conflicts | Where-Object { $_ }) + @($AmTweaks | Where-Object { $_.Conflicts -contains $t.Id } | ForEach-Object { $_.Id })
    foreach ($k in @(@($t.Reg | Where-Object { $_ } | ForEach-Object { "$($_.Key)|$($_.Name)" }) + @($t.Settings | Where-Object { $_ } | ForEach-Object { "$($_.Kind)|$($_.Target)" }))) {
        $w = @($script:AmWriters[$k.ToLower()] | Where-Object { $_ }); $mine = @($w | Where-Object { $_[0] -eq $t.Id })
        if ($mine.Count) { $ids += @($w | Where-Object { $_[0] -ne $t.Id -and $_[1] -ne $mine[0][1] } | ForEach-Object { $_[0] }) }
    }
    @($ids | Select-Object -Unique)
}

# Dependencies first (Needs), then the order in which Windows needs the changes: repairs, the power plan, and
# only then settings that are stored inside the active plan. Of two conflicting tweaks the later one is left out.
function Resolve-AmSelection($Tweaks) {
    $list = New-Object System.Collections.Generic.List[object]
    $add = { param($x) if (-not $x -or $list.Contains($x)) { return }; foreach ($n in @($x.Needs | Where-Object { $_ })) { & $add ($AmTweaks | Where-Object { $_.Id -eq $n } | Select-Object -First 1) }; if (-not $list.Contains($x)) { $list.Add($x) } }
    foreach ($t in @($Tweaks)) { & $add $t }
    $rank = { param($x) if ($x.Id -like 'fix-*') { 0 } elseif ($x.Id -like 'power-plan-*') { 1 } elseif ($x.Reversible -eq 'No') { 3 } else { 2 } }
    $keep = @(); $drop = @()
    foreach ($r in 0..3) { foreach ($t in $list) { if ((& $rank $t) -ne $r) { continue }
        $c = @(Get-AmConflicts $t); $hit = @($keep | Where-Object { $c -contains $_.Id })
        if ($hit.Count) { $drop += [pscustomobject]@{ Tweak = $t; With = $hit[0].Id } } else { $keep += $t } } }
    [pscustomobject]@{ Apply = $keep; Dropped = $drop }
}

# What a tweak would change on this PC right now, one row per value. Reads only.
function Get-AmTweakChanges($t) {
    foreach ($r in @(Get-AmTweakReg $t)) {
        foreach ($tg in @(Resolve-AmRegTargets $r.Key -CurrentOnly)) {
            $c = Read-AmRegValue $tg.Root $tg.Sub $r.Name
            $same = Test-AmRegDone $c $r
            [pscustomobject]@{ Id = $t.Id; Where = "$($r.Key)\$(if ($r.Name) { $r.Name } else { '(default)' })"; Now = $(if ($c.Exists) { [string](@($c.Value) -join ',') } else { '(not set)' }); New = $(if ($r.Delete) { '(not set)' } else { [string](@($r.Value) -join ',') }); Changes = -not $same }
        }
    }
    foreach ($s in @(Get-AmTweakSettings $t)) {
        $c = try { Get-AmProviderValue $s.Kind $s.Target } catch { $null }
        [pscustomobject]@{ Id = $t.Id; Where = "$((Get-AmProvider $s.Kind).Component): $($s.Target)"; Now = $(if ($null -eq $c) { '(cannot be read)' } else { [string]$c }); New = [string]$s.Value; Changes = ($null -eq $c -or -not (Test-AmSettingEqual $s.Kind $c $s.Value)) }
    }
    if ($t.Apply) { [pscustomobject]@{ Id = $t.Id; Where = 'action'; Now = ''; New = $t.Description; Changes = ((Get-AmTweakState $t) -ne 'Applied') } }
}

# Applies one tweak. All or nothing: when any part fails, everything this call changed is put back, so a
# failure never leaves a half-applied tweak behind.
function Invoke-AmTweakApply($t) {
    if ($t.Tier -eq 'Retired') { Write-AmLog SKIPPED "$($t.Id) - retired, can only be undone: $($t.RetiredReason)"; Add-AmHistory Apply $t.Id SKIPPED 'retired'; return }
    $why = Get-AmSupport $t
    if ($why) { Write-AmLog SKIPPED "$($t.Id) - $why"; Add-AmHistory Apply $t.Id SKIPPED $why; return }
    $state = Get-AmTweakState $t
    if ($state -eq 'Applied') { Write-AmLog ALREADY "$($t.Id) - already applied"; Add-AmHistory Apply $t.Id ALREADY ''; return }
    $con = @(Get-AmConflicts $t); $replaces = @()
    foreach ($o in $AmTweaks | Where-Object { $con -contains $_.Id }) {
        if ((Get-AmSupport $o) -or (Get-AmTweakState $o) -ne 'Applied') { continue }
        # Only what Amethyst applied can be undone first. A state the PC had before is simply replaced.
        $ours = @($script:AmOrig.Values | Where-Object Tweak -eq $o.Id).Count + @($script:AmSetOrig.Values | Where-Object Owner -eq $o.Id).Count
        if ($ours -and (@($t.Conflicts) -contains $o.Id -or @($o.Conflicts) -contains $t.Id)) { Write-AmLog SKIPPED "$($t.Id) - conflicts with '$($o.Id)' ($($o.Name)), which is applied. Undo that one first."; Add-AmHistory Apply $t.Id SKIPPED "conflicts with $($o.Id)"; return }
        $replaces += $o.Id   # same switch, other value (Balanced / High performance): this one simply takes its place
    }
    if ($DryRun) { Write-AmLog INFO "$($t.Id) - [dry run] would apply (state: $state)$(if ($replaces) { ", replaces $($replaces -join ', ')" })"; return }

    # The change record must exist before anything is changed. If it cannot be written, nothing is changed.
    try { Add-AmJournal -Action Apply -Id $t.Id -Component $t.Category -Stage Intent -Intended $t.Name -Before $state }
    catch { Write-AmLog FAILED "$($t.Id) - not applied, the change record could not be written: $($_.Exception.Message)"; return }

    $done = New-Object System.Collections.Generic.List[object]; $errs = @(); $notes = @(); $msg = ''; $scripted = $false
    foreach ($r in @(Get-AmTweakReg $t)) {
        foreach ($tg in @(Resolve-AmRegTargets $r.Key)) {
            try {
                $before = Read-AmRegValue $tg.Root $tg.Sub $r.Name
                if (Test-AmRegDone $before $r) { continue }
                if ($r.Delete) {
                    $isNew = Save-AmOriginalValue $tg $r.Name $t.Id
                    $done.Add(@{ Reg = $true; Target = $tg; Name = $r.Name; Before = $before; NewOriginal = $isNew })
                    Remove-AmRegValue $tg.Root $tg.Sub $r.Name
                } else {
                    $isNew = Save-AmOriginalValue $tg $r.Name $t.Id
                    $done.Add(@{ Reg = $true; Target = $tg; Name = $r.Name; Before = $before; NewOriginal = $isNew })
                    Write-AmRegValue $tg.Root $tg.Sub $r.Name $r.Type $r.Value
                    $after = Read-AmRegValue $tg.Root $tg.Sub $r.Name
                    if (-not (Test-AmRegEqual $after $r.Type $r.Value)) { throw 'value did not stick after writing (protected key or policy refresh)' }
                    if ($before.Exists) { $notes += "$($r.Name): '$($before.Value)' -> '$($r.Value)'" }
                }
            } catch { $errs += "$($tg.Tag)\$($tg.Sub)\$($r.Name): $($_.Exception.Message)" }
        }
        if ($errs.Count) { break }
    }
    if (-not $errs.Count) {
        foreach ($s in @(Get-AmTweakSettings $t)) {
            try {
                $res = Set-AmSetting -Kind $s.Kind -Target $s.Target -Value $s.Value -Owner $t.Id
                if ($res.Changed) { $done.Add(@{ Reg = $false; Kind = $s.Kind; Target = $s.Target; Before = $res.Before; NewOriginal = $res.NewOriginal; PrevOwner = $res.PrevOwner }); $notes += "$($s.Kind) $($s.Target): '$($res.Before)' -> '$($s.Value)'" }
            } catch { $errs += "$($s.Kind) $($s.Target): $($_.Exception.Message)"; break }
        }
    }
    if (-not $errs.Count -and $t.Apply) {
        try {
            $scripted = $true
            $msg = [string](& $t.Apply | Select-Object -Last 1)
            if ($msg -like 'SKIP:*') {
                if ($done.Count -eq 0) { Write-AmLog SKIPPED "$($t.Id) - $($msg.Substring(5).Trim())"; Add-AmHistory Apply $t.Id SKIPPED $msg; Add-AmJournal -Action Apply -Id $t.Id -Component $t.Category -Stage Result -Result SKIPPED -Detail $msg; return }
                $notes += $msg
            }
        } catch { $errs += $_.Exception.Message }
    }

    if ($replaces) { $notes += "replaces $($replaces -join ', ')" }
    $detail = (@($msg) + $notes | Where-Object { $_ }) -join '; '
    if ($errs.Count -eq 0) {
        $now = Get-AmTweakState $t
        if ($now -in 'NotApplied', 'Partial') { Write-AmLog WARN "$($t.Id) - applied without an error, but Windows reports the state '$now' (it may need a restart)" }
        Write-AmLog APPLIED "$($t.Id) - $($t.Name)$(if ($detail) { " ($detail)" })"
        Add-AmHistory Apply $t.Id APPLIED $detail
        Add-AmJournal -Action Apply -Id $t.Id -Component $t.Category -Stage Result -Result APPLIED -Before $state -After $now -Detail $detail
        return
    }

    # ---- failed: put back what this call changed, last change first ----
    $left = @()
    if ($scripted -and $t.Undo) { try { [void](& $t.Undo) } catch { $left += "script: $($_.Exception.Message)" } }
    for ($n = $done.Count - 1; $n -ge 0; $n--) {
        $d = $done[$n]
        try {
            if ($d.Reg) {
                if ($d.Before.Exists) { Write-AmRegValue $d.Target.Root $d.Target.Sub $d.Name $d.Before.Kind $d.Before.Value } else { Remove-AmRegValue $d.Target.Root $d.Target.Sub $d.Name }
                if ($d.NewOriginal) { $script:AmOrig.Remove((Get-AmOrigKey $d.Target $d.Name)) }
            } else {
                Reset-AmProviderValue $d.Kind $d.Target $d.Before
                $sk = "$($d.Kind)|$($d.Target)"
                if ($d.NewOriginal) { $script:AmSetOrig.Remove($sk); Save-AmSettingOriginals } elseif ($d.PrevOwner) { $script:AmSetOrig[$sk].Owner = $d.PrevOwner; Save-AmSettingOriginals }
            }
        } catch { $left += "$($d.Name)$($d.Kind) $($_.Exception.Message)" }
    }
    Save-AmOriginals
    $end = if ($left.Count) { "could not be put back completely: $($left -join ' | ')" } else { 'every change of this tweak was put back' }
    Write-AmLog FAILED "$($t.Id) - $($errs -join ' | ') - $end"
    Add-AmHistory Apply $t.Id FAILED "$($errs -join ' | ') - $end"
    Add-AmJournal -Action Apply -Id $t.Id -Component $t.Category -Stage Result -Result FAILED -Before $state -After (Get-AmTweakState $t) -Detail "$($errs -join ' | ') - $end"
}

# Puts back the recorded originals and checks every value afterwards.
function Invoke-AmTweakUndo($t) {
    $restored = 0; $missing = 0; $errs = @(); $work = @(); $seen = @{}
    foreach ($r in @(Get-AmTweakReg $t)) { foreach ($tg in @(Resolve-AmRegTargets $r.Key)) { $k = Get-AmOrigKey $tg $r.Name; if (-not $seen[$k]) { $seen[$k] = 1; $work += @{ Key = $k; Target = $tg; Name = $r.Name; UndoDeleteKey = $r.UndoDeleteKey } } } }
    # Values under a device or interface that is gone from the list are found by the tweak id in their record.
    if ($t.RegFrom) {
        foreach ($k in @($script:AmOrig.Keys | Where-Object { $script:AmOrig[$_].Tweak -eq $t.Id -and -not $seen[$_] })) {
            $path, $n = $k -split '\|', 2
            if ($path -notmatch '^(HKLM|HKCU)(\[(.+?)\])?\\(.+)$') { continue }
            if ($Matches[3] -and $Matches[3] -ne $script:AmUserSid) { continue }
            $work += @{ Key = $k; Target = @(Resolve-AmRegTargets "$($Matches[1])\$($Matches[4])" -CurrentOnly)[0]; Name = $n }
        }
    }
    foreach ($w in $work) {
        $tg = $w.Target; $key = $w.Key
        if (-not $script:AmOrig.ContainsKey($key)) { $missing++; continue }
        $o = $script:AmOrig[$key]
        try {
            Assert-AmAllowed "$($tg.Root.Name)\$($tg.Sub)" $w.Name
            if ($o.Existed) {
                $data = switch ($o.Kind) { 'Binary' { , [Convert]::FromBase64String($o.Data) } 'MultiString' { , [string[]]@($o.Data) } default { $o.Data } }
                $k = $tg.Root.CreateSubKey($tg.Sub)
                try { $k.SetValue($w.Name, $(if ($o.Kind -eq 'DWord') { [int]$data } elseif ($o.Kind -eq 'QWord') { [int64]$data } else { , $data }), [Microsoft.Win32.RegistryValueKind]$o.Kind) } finally { $k.Close() }
                $now = Read-AmRegValue $tg.Root $tg.Sub $w.Name
                if (-not $now.Exists) { throw 'the original value is missing after restoring it' }
                if ($o.Kind -in 'DWord', 'QWord', 'String', 'ExpandString', 'Binary', 'MultiString' -and -not (Test-AmRegEqual $now $o.Kind $data)) { throw "Windows reports '$($now.Value -join ',')' instead of the original value" }
            } else {
                Remove-AmRegValue $tg.Root $tg.Sub $w.Name
                if ((Read-AmRegValue $tg.Root $tg.Sub $w.Name).Exists) { throw 'the value still exists after deleting it' }
                if ($w.UndoDeleteKey) {
                    $uk = ($w.UndoDeleteKey -replace '^(HKCU|HKLM)\\', '')
                    if ($tg.Tag -eq 'HKCU[DEFAULT]') { $uk = "$script:AmDefaultHiveName\$uk" }
                    try { $tg.Root.DeleteSubKeyTree($uk, $false) } catch { }
                }
            }
            $script:AmOrig.Remove($key); $restored++
        } catch { $errs += "$($tg.Tag)\$($tg.Sub)\$($w.Name): $($_.Exception.Message)" }
    }
    Save-AmOriginals
    # Settings are found by their recorded owner: the hardware (a network adapter) may be gone by now.
    foreach ($key in @($script:AmSetOrig.Keys | Where-Object { $script:AmSetOrig[$_].Owner -eq $t.Id })) {
        try { $kind, $target = $key -split '\|', 2; [void](Restore-AmSetting -Kind $kind -Target $target); $restored++ } catch { $errs += "${key}: $($_.Exception.Message)" }
    }
    $msg = ''
    if ($t.Undo) {
        try { $msg = [string](& $t.Undo | Select-Object -Last 1) } catch { $errs += $_.Exception.Message }
    } elseif ($t.Apply -and -not $t.Reg -and -not $t.Settings -and -not $t.SettingsFrom -and -not $t.RegFrom) {
        Write-AmLog SKIPPED "$($t.Id) - one-time action, nothing to undo"; Add-AmHistory Undo $t.Id SKIPPED 'one-time'; return
    }
    if ($errs.Count) {
        Write-AmLog FAILED "$($t.Id) - undo: $($errs -join ' | ')"; Add-AmHistory Undo $t.Id FAILED ($errs -join ' | ')
        Add-AmJournal -Action Undo -Id $t.Id -Component $t.Category -Stage Result -Result FAILED -Detail ($errs -join ' | '); return
    }
    if ($restored -eq 0 -and ($msg -like 'SKIP:*' -or (-not $t.Undo))) {
        Write-AmLog SKIPPED "$($t.Id) - nothing recorded to undo (never applied by Amethyst, or already undone)"; Add-AmHistory Undo $t.Id SKIPPED ''; return
    }
    $extra = if ($missing) { " ($missing value(s) had no recorded original and were left as they are)" } else { '' }
    Write-AmLog APPLIED "$($t.Id) - undone and checked: $restored value(s) restored$(if ($msg -and $msg -notlike 'SKIP:*') { "; $msg" })$extra"
    Add-AmHistory Undo $t.Id APPLIED "$restored value(s); $msg"
    Add-AmJournal -Action Undo -Id $t.Id -Component $t.Category -Stage Result -Result APPLIED -After (Get-AmTweakState $t) -Detail "$restored value(s) restored$extra"
}

# Program runs that applied something and are not completely undone yet, newest first. Pure: works on journal rows.
function Get-AmRuns($Rows) {
    $open = [ordered]@{}
    foreach ($j in @($Rows)) {
        if (-not $j.Run -or $j.Stage -ne 'Result' -or $j.Result -ne 'APPLIED') { continue }
        if ($j.Action -eq 'Apply') { if (-not $open.Contains($j.Run)) { $open[$j.Run] = [pscustomobject]@{ Run = $j.Run; Time = $j.Time; Ids = @() } }; if ($open[$j.Run].Ids -notcontains $j.Id) { $open[$j.Run].Ids += $j.Id } }
        elseif ($j.Action -eq 'Undo') { foreach ($r in @($open.Values)) { $r.Ids = @($r.Ids | Where-Object { $_ -ne $j.Id }) } }
    }
    $l = @($open.Values | Where-Object { $_.Ids.Count }); [array]::Reverse($l); $l
}

# Changes that were announced in the journal but never finished: the PC or the program stopped in the middle.
# Pure: works on journal rows. Call it only while holding the lock, otherwise a running change looks unfinished.
function Get-AmInterrupted($Rows) {
    $open = [ordered]@{}
    foreach ($j in @($Rows)) { if (-not $j.Id) { continue }; if ($j.Stage -eq 'Intent' -and $j.Action -eq 'Apply') { $open[[string]$j.Id] = $j } elseif ($j.Stage -eq 'Result' -and $open.Contains([string]$j.Id)) { $open.Remove([string]$j.Id) } }
    @($open.Values | ForEach-Object { $_.Id })
}
# Finishes what an interrupted run left: a tweak that is only partly applied is put back completely.
function Repair-AmInterrupted {
    foreach ($id in @(Get-AmInterrupted @(Get-AmJournal 5000))) {
        $t = $AmTweaks | Where-Object { $_.Id -eq $id } | Select-Object -First 1; $s = if ($t) { Get-AmTweakState $t } else { 'Unknown' }
        if ($s -eq 'Partial') { Write-AmLog WARN "$id - the last change was interrupted halfway; putting it back"; Invoke-AmTweakUndo $t }
        else { Write-AmLog WARN "$id - the last change was interrupted; state now: $s" }
        Add-AmJournal -Action Recover -Id $id -Component $(if ($t) { $t.Category } else { '' }) -Stage Result -Result $s -After $(if ($t) { Get-AmTweakState $t } else { '' })
    }
}

function Get-AmStatusRows {
    foreach ($t in $AmTweaks) {
        $why = Get-AmSupport $t
        [pscustomobject]@{
            Id = $t.Id; Tier = $t.Tier; Category = $t.Category; Option = $t.Option; Name = $t.Name
            State = $(if ($why) { 'Unsupported' } else { Get-AmTweakState $t })
            Risk = Get-AmRisk $t
            Default = $(if ($t.Tier -in 'Safe', 'Recommended') { 'On' } elseif ($t.Tier -eq 'Retired') { 'Retired' } else { 'Off' })
            Supported = $(if ($why) { "No: $why" } else { 'Yes' })
            Reversible = $t.Reversible; Restart = $t.Restart
            Benefit = $t.Benefit; Drawback = $t.Drawback; Compatibility = $t.Compat; Description = $t.Description
        }
    }
}

function Write-AmServiceGroupStatus {
    $sl = Join-Path $script:AmRoot 'ServiceList.ps1'
    if (-not (Test-Path $sl)) { return }
    . $sl
    foreach ($g in $AmServiceGroups.GetEnumerator()) {
        $set = 0; $present = 0
        foreach ($s in $g.Value.GetEnumerator()) {
            $c = Read-AmRegValue (Get-AmRoot 'HKLM') "SYSTEM\CurrentControlSet\Services\$($s.Key)" 'Start'
            if (-not $c.Exists) { continue }
            $present++
            # Target 4 = disabled. Any other target means "Windows default": every start type but Disabled is fine.
            if (([int]$s.Value -eq 4) -eq ([int]$c.Value -eq 4)) { $set++ }
        }
        Write-Host ('  service group {0,-18} {1,3} of {2,3} present services at target start type' -f $g.Key, $set, $present)
    }
}
