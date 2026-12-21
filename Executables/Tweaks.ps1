# =================================================================================================
#  Amethyst tweak engine: apply / undo / report every tweak in TweakCatalog.ps1 individually.
#
#  After the playbook, the engine and catalog are in C:\AmethystBackup. Use them from an elevated
#  PowerShell (or double-click C:\AmethystBackup\Amethyst-Tweaks.cmd for a selection window):
#
#    .\Tweaks.ps1 -Mode Status                       current state of every tweak (+ CSV report)
#    .\Tweaks.ps1 -Mode List                         ids, tiers, categories
#    .\Tweaks.ps1 -Mode Apply -Id game-hags,ui-menu-delay
#    .\Tweaks.ps1 -Mode Apply -Option minimal-ui     everything behind one playbook option
#    .\Tweaks.ps1 -Mode Undo  -Id exp-classic-context-menu
#    .\Tweaks.ps1 -Mode Undo  -All                   undo every tweak that has a recorded original
#    .\Tweaks.ps1 -Mode Menu                         pick tweaks in a grid, then apply or undo
#  Experimental tweaks need -AllowExperimental when selected by -Id (there are none at the moment).
#  Retired tweaks are never applied; undo them with  .\Tweaks.ps1 -Mode Undo -Option retired
#
#  Safety model
#    - Before a registry value is changed for the first time, its original state (type + data, or
#      "did not exist") is written to C:\AmethystBackup\Tweaks\registry-originals.json. Undo
#      restores exactly that state. Values are never "restored" to a guessed default.
#    - Every tweak is checked first: build range, desktop-only, required registry key, custom
#      prerequisites. Unsupported tweaks are SKIPPED with the reason; one failure never stops the run.
#    - Every apply/undo is appended to C:\AmethystBackup\Tweaks\history.csv.
#    - Exit code 0 = OK, 1 = at least one tweak FAILED (AME Wizard shows an error, the playbook goes on).
# =================================================================================================
param(
    [ValidateSet('Apply', 'Undo', 'Status', 'List', 'Menu')][string]$Mode = 'Status',
    [string[]]$Option,
    [string[]]$Id,
    [switch]$All,
    [switch]$AllowExperimental,
    [switch]$IncludeDefaultProfile,
    [string]$ReportName,
    [switch]$DryRun
)

# 32-bit PowerShell on 64-bit Windows sees the WOW64 registry view: re-launch 64-bit.
if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
    $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath)
    foreach ($k in $PSBoundParameters.Keys) {
        $v = $PSBoundParameters[$k]
        if ($v -is [System.Management.Automation.SwitchParameter]) { if ($v) { $a += "-$k" } }
        else { $a += "-$k"; $a += (@($v) -join ',') }
    }
    & "$env:windir\sysnative\WindowsPowerShell\v1.0\powershell.exe" @a
    exit $LASTEXITCODE
}

. "$PSScriptRoot\Common.ps1"
$script:AmComponent = 'Tweaks'
$ErrorActionPreference = 'Continue'

# -File passes "a,b" as one string: normalise list parameters.
$Option = @($Option | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$Id     = @($Id     | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })

$script:AmTweakDir = Join-Path $script:AmBackupRoot 'Tweaks'
$script:AmOrigFile = Join-Path $script:AmTweakDir 'registry-originals.json'
$script:AmHistFile = Join-Path $script:AmTweakDir 'history.csv'
New-Item -ItemType Directory -Path (Join-Path $script:AmTweakDir 'state') -Force | Out-Null
$script:AmUserSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$script:AmDefaultHiveLoaded = $false
$script:AmDefaultHiveName = 'AME_DEFAULT_PROFILE'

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
function ConvertTo-AmRegData([string]$Type, $Value) {
    switch ($Type) {
        'DWord'       { if ($Value -is [int]) { return [int]$Value }; return [BitConverter]::ToInt32([BitConverter]::GetBytes([uint32]$Value), 0) }
        'QWord'       { return [int64]$Value }
        'Binary'      { return [byte[]]$Value }
        'MultiString' { return [string[]]@($Value) }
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
    $k = $Root.CreateSubKey($Sub)
    if (-not $k) { throw "cannot open or create key $Sub" }
    try { $k.SetValue($Name, (ConvertTo-AmRegData $Type $Value), [Microsoft.Win32.RegistryValueKind]$Type) } finally { $k.Close() }
}

function Remove-AmRegValue($Root, [string]$Sub, [string]$Name) {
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

# A catalog key "HKLM\..." / "HKCU\..." maps to one or more concrete targets. During the playbook
# HKCU also targets the Default profile (new users) when -IncludeDefaultProfile loaded it.
function Resolve-AmRegTargets([string]$Key, [switch]$CurrentOnly) {
    if ($Key -match '^(HKLM|HKEY_LOCAL_MACHINE)\\(.+)$') {
        return @(@{ Tag = 'HKLM'; Root = [Microsoft.Win32.Registry]::LocalMachine; Sub = $Matches[2] })
    }
    if ($Key -match '^(HKCU|HKEY_CURRENT_USER)\\(.+)$') {
        $sub = $Matches[2]
        $t = @(@{ Tag = "HKCU[$script:AmUserSid]"; Root = [Microsoft.Win32.Registry]::CurrentUser; Sub = $sub })
        if ($script:AmDefaultHiveLoaded -and -not $CurrentOnly) {
            $t += @{ Tag = 'HKCU[DEFAULT]'; Root = [Microsoft.Win32.Registry]::Users; Sub = "$script:AmDefaultHiveName\$sub" }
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
$script:AmOrig = @{}
if (Test-Path $script:AmOrigFile) {
    try { (Get-Content $script:AmOrigFile -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $script:AmOrig[$_.Name] = $_.Value } }
    catch { Write-AmLog WARN "registry-originals.json unreadable: $($_.Exception.Message)" }
}
function Save-AmOriginals {
    $o = [ordered]@{}; foreach ($k in ($script:AmOrig.Keys | Sort-Object)) { $o[$k] = $script:AmOrig[$k] }
    ([pscustomobject]$o | ConvertTo-Json -Depth 5) | Set-Content -Path $script:AmOrigFile -Encoding UTF8
}
function Get-AmOrigKey($Target, [string]$Name) { "$($Target.Tag)\$($Target.Sub -replace "^$script:AmDefaultHiveName\\", '')|$Name" }

function Save-AmOriginalValue($Target, [string]$Name, [string]$TweakId) {
    $key = Get-AmOrigKey $Target $Name
    if ($script:AmOrig.ContainsKey($key)) { return }   # first original wins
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
        } catch { $left += $m }
    }
    Save-AmState $Id @{ Moved = $left }
    if ($left.Count) { throw "$n restored, $($left.Count) could not be moved back" }
    "$n shortcut(s) restored"
}

# Startup entries: disabled through StartupApproved (exactly what Task Manager does). The original
# StartupApproved data (or its absence) is recorded and put back by Restore-AmStartupApproved.
function Read-AmRunEntries([string]$Hive) {
    $root = if ($Hive -eq 'HKLM') { [Microsoft.Win32.Registry]::LocalMachine } else { [Microsoft.Win32.Registry]::CurrentUser }
    $k = $root.OpenSubKey('Software\Microsoft\Windows\CurrentVersion\Run', $false)
    if (-not $k) { return @() }
    try { return @($k.GetValueNames()) } finally { $k.Close() }
}
function Set-AmStartupApproved([string]$Hive, [string]$Name, [bool]$Enabled, [string]$Id) {
    $root = if ($Hive -eq 'HKLM') { [Microsoft.Win32.Registry]::LocalMachine } else { [Microsoft.Win32.Registry]::CurrentUser }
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
        $root = if ($e.Hive -eq 'HKLM') { [Microsoft.Win32.Registry]::LocalMachine } else { [Microsoft.Win32.Registry]::CurrentUser }
        if ($e.Existed) { Write-AmRegValue $root $sub $e.Name 'Binary' ([Convert]::FromBase64String($e.Data)) } else { Remove-AmRegValue $root $sub $e.Name }
    }
    Clear-AmState $Id
    "$(@($s.Entries).Count) startup entr(y/ies) restored"
}

# ------------------------------------------------------------------ catalog --------------------
. "$PSScriptRoot\TweakCatalog.ps1"
$tierOrder = @{ Safe = 0; Recommended = 1; Advanced = 2; Experimental = 3; Retired = 4 }

function Get-AmSupport($t) {
    if ($t.MinBuild -and $script:AmEnv.Build -lt $t.MinBuild) { return "needs build $($t.MinBuild)+ (this PC: $($script:AmEnv.Build))" }
    if ($t.MaxBuild -and $script:AmEnv.Build -gt $t.MaxBuild) { return "only for builds up to $($t.MaxBuild) (this PC: $($script:AmEnv.Build))" }
    if ($t.DesktopOnly -and $script:AmEnv.IsPortable) { return 'desktop-only tweak: a battery was detected (laptop/tablet)' }
    foreach ($r in @($t.Reg)) {
        if (-not $r -or -not $r.RequireKey) { continue }
        foreach ($tg in @(Resolve-AmRegTargets $r.Key -CurrentOnly)) {
            $c = Read-AmRegValue $tg.Root $tg.Sub $r.Name
            if (-not $c.KeyExists) { return "registry key not present on this build: $($r.Key)" }
        }
    }
    if ($t.Requires) { $why = & $t.Requires; if ($why) { return [string]$why } }
    return $null
}

# Applied | Partial | NotApplied | Unknown (scripted tweak without a readable state) | One-time
function Get-AmTweakState($t) {
    $total = 0; $match = 0
    foreach ($r in @($t.Reg)) {
        if (-not $r) { continue }
        foreach ($tg in @(Resolve-AmRegTargets $r.Key -CurrentOnly)) {
            $total++
            $c = Read-AmRegValue $tg.Root $tg.Sub $r.Name
            if ($r.Delete) { if (-not $c.Exists) { $match++ } }
            elseif (Test-AmRegEqual $c $r.Type $r.Value) { $match++ }
        }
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
    if ($match -eq 0) { return 'NotApplied' }
    return 'Partial'
}

function Invoke-AmTweakApply($t) {
    if ($t.Tier -eq 'Retired') { Write-AmLog SKIPPED "$($t.Id) - retired, can only be undone: $($t.RetiredReason)"; Add-AmHistory Apply $t.Id SKIPPED 'retired'; return }
    $why = Get-AmSupport $t
    if ($why) { Write-AmLog SKIPPED "$($t.Id) - $why"; Add-AmHistory Apply $t.Id SKIPPED $why; return }
    $state = Get-AmTweakState $t
    if ($state -eq 'Applied') { Write-AmLog ALREADY "$($t.Id) - already applied"; Add-AmHistory Apply $t.Id ALREADY ''; return }
    if ($DryRun) { Write-AmLog APPLIED "$($t.Id) - [dry run] would apply (state: $state)"; return }

    $done = 0; $errs = @(); $notes = @()
    foreach ($r in @($t.Reg)) {
        if (-not $r) { continue }
        foreach ($tg in @(Resolve-AmRegTargets $r.Key)) {
            try {
                $before = Read-AmRegValue $tg.Root $tg.Sub $r.Name
                if ($r.Delete) {
                    if ($before.Exists) { Save-AmOriginalValue $tg $r.Name $t.Id; Remove-AmRegValue $tg.Root $tg.Sub $r.Name }
                } elseif (-not (Test-AmRegEqual $before $r.Type $r.Value)) {
                    Save-AmOriginalValue $tg $r.Name $t.Id
                    Write-AmRegValue $tg.Root $tg.Sub $r.Name $r.Type $r.Value
                    $after = Read-AmRegValue $tg.Root $tg.Sub $r.Name
                    if (-not (Test-AmRegEqual $after $r.Type $r.Value)) { throw 'value did not stick after writing (protected key or policy refresh)' }
                    if ($before.Exists) { $notes += "$($r.Name): '$($before.Value)' -> '$($r.Value)'" }
                }
                $done++
            } catch { $errs += "$($tg.Tag)\$($tg.Sub)\$($r.Name): $($_.Exception.Message)" }
        }
    }
    Save-AmOriginals

    $msg = ''
    if ($t.Apply) {
        try {
            $msg = [string](& $t.Apply | Select-Object -Last 1)
            if ($msg -like 'SKIP:*') {
                if ($done -eq 0 -and $errs.Count -eq 0) { Write-AmLog SKIPPED "$($t.Id) - $($msg.Substring(5).Trim())"; Add-AmHistory Apply $t.Id SKIPPED $msg; return }
                $notes += $msg
            }
        } catch { $errs += $_.Exception.Message }
    }

    $detail = (@($msg) + $notes | Where-Object { $_ }) -join '; '
    if ($errs.Count -eq 0) {
        Write-AmLog APPLIED "$($t.Id) - $($t.Name)$(if ($detail) { " ($detail)" })"
        Add-AmHistory Apply $t.Id APPLIED $detail
    } else {
        $kind = if ($done -gt 0) { 'PARTIALLY APPLIED' } else { 'failed' }
        Write-AmLog FAILED "$($t.Id) - $kind : $($errs -join ' | ')"
        Add-AmHistory Apply $t.Id FAILED ($errs -join ' | ')
    }
}

function Invoke-AmTweakUndo($t) {
    $restored = 0; $missing = 0; $errs = @()
    foreach ($r in @($t.Reg)) {
        if (-not $r) { continue }
        foreach ($tg in @(Resolve-AmRegTargets $r.Key)) {
            $key = Get-AmOrigKey $tg $r.Name
            if (-not $script:AmOrig.ContainsKey($key)) { $missing++; continue }
            $o = $script:AmOrig[$key]
            try {
                if ($o.Existed) {
                    $data = switch ($o.Kind) { 'Binary' { [Convert]::FromBase64String($o.Data) } 'MultiString' { [string[]]@($o.Data) } default { $o.Data } }
                    $k = $tg.Root.CreateSubKey($tg.Sub)
                    try { $k.SetValue($r.Name, $(if ($o.Kind -eq 'DWord') { [int]$data } elseif ($o.Kind -eq 'QWord') { [int64]$data } else { $data }), [Microsoft.Win32.RegistryValueKind]$o.Kind) } finally { $k.Close() }
                } else {
                    Remove-AmRegValue $tg.Root $tg.Sub $r.Name
                    if ($r.UndoDeleteKey) {
                        $uk = ($r.UndoDeleteKey -replace '^(HKCU|HKLM)\\', '')
                        if ($tg.Tag -eq 'HKCU[DEFAULT]') { $uk = "$script:AmDefaultHiveName\$uk" }
                        try { $tg.Root.DeleteSubKeyTree($uk, $false) } catch { }
                    }
                }
                $script:AmOrig.Remove($key); $restored++
            } catch { $errs += "$($tg.Tag)\$($tg.Sub)\$($r.Name): $($_.Exception.Message)" }
        }
    }
    Save-AmOriginals
    $msg = ''
    if ($t.Undo) {
        try { $msg = [string](& $t.Undo | Select-Object -Last 1) } catch { $errs += $_.Exception.Message }
    } elseif ($t.Apply -and -not $t.Reg) {
        Write-AmLog SKIPPED "$($t.Id) - one-time action, nothing to undo"; Add-AmHistory Undo $t.Id SKIPPED 'one-time'; return
    }
    if ($errs.Count) { Write-AmLog FAILED "$($t.Id) - undo: $($errs -join ' | ')"; Add-AmHistory Undo $t.Id FAILED ($errs -join ' | '); return }
    if ($restored -eq 0 -and ($msg -like 'SKIP:*' -or (-not $t.Undo))) {
        Write-AmLog SKIPPED "$($t.Id) - nothing recorded to undo (never applied by Amethyst, or already undone)"; Add-AmHistory Undo $t.Id SKIPPED ''; return
    }
    $extra = if ($missing) { " ($missing value(s) had no recorded original and were left as they are)" } else { '' }
    Write-AmLog APPLIED "$($t.Id) - undone: $restored value(s) restored$(if ($msg -and $msg -notlike 'SKIP:*') { "; $msg" })$extra"
    Add-AmHistory Undo $t.Id APPLIED "$restored value(s); $msg"
}

function Get-AmStatusRows {
    foreach ($t in $AmTweaks) {
        $why = Get-AmSupport $t
        [pscustomobject]@{
            Id = $t.Id; Tier = $t.Tier; Category = $t.Category; Option = $t.Option; Name = $t.Name
            State = $(if ($why) { 'Unsupported' } else { Get-AmTweakState $t })
            Default = $(if ($t.Tier -in 'Safe', 'Recommended') { 'On' } elseif ($t.Tier -eq 'Retired') { 'Retired' } else { 'Off' })
            Supported = $(if ($why) { "No: $why" } else { 'Yes' })
            Reversible = $t.Reversible; Restart = $t.Restart
            Benefit = $t.Benefit; Drawback = $t.Drawback; Compatibility = $t.Compat; Description = $t.Description
        }
    }
}

function Write-AmServiceGroupStatus {
    $sl = Join-Path $PSScriptRoot 'ServiceList.ps1'
    if (-not (Test-Path $sl)) { return }
    . $sl
    foreach ($g in $AmServiceGroups.GetEnumerator()) {
        $set = 0; $present = 0
        foreach ($s in $g.Value.GetEnumerator()) {
            $c = Read-AmRegValue ([Microsoft.Win32.Registry]::LocalMachine) "SYSTEM\CurrentControlSet\Services\$($s.Key)" 'Start'
            if (-not $c.Exists) { continue }
            $present++
            # Target 4 = disabled. Any other target means "Windows default": every start type but Disabled is fine.
            if (([int]$s.Value -eq 4) -eq ([int]$c.Value -eq 4)) { $set++ }
        }
        Write-Host ('  service group {0,-18} {1,3} of {2,3} present services at target start type' -f $g.Key, $set, $present)
    }
}

# ------------------------------------------------------------------ main ------------------------
Write-AmLog INFO ("{0} | build {1}.{2} ({3}) | edition {4} | {5}{6} | user {7} | mode {8}" -f $script:AmEnv.ProductName, $script:AmEnv.Build, $script:AmEnv.UBR, $script:AmEnv.DisplayVersion, $script:AmEnv.Edition,
    $(if ($script:AmEnv.IsPortable) { 'battery present' } else { 'no battery' }), $(if ($script:AmEnv.IsVM) { ', virtual machine' } else { '' }), $script:AmEnv.User, $Mode)

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($Mode -in 'Apply', 'Undo', 'Menu' -and -not $isAdmin) { Write-AmLog FAILED 'Run this from an elevated (Administrator) PowerShell.'; exit 1 }

function Select-AmTweaks {
    $sel = @()
    if ($Id.Count) {
        foreach ($i in $Id) { $t = $AmTweaks | Where-Object Id -eq $i; if ($t) { $sel += $t } else { Write-AmLog WARN "unknown tweak id '$i' (see -Mode List)" } }
    }
    if ($Option.Count) { $sel += @($AmTweaks | Where-Object { $Option -contains $_.Option }) }
    if ($All) {
        if ($Mode -eq 'Apply') { $sel += @($AmTweaks | Where-Object { $_.Tier -in 'Safe', 'Recommended' }) } else { $sel += $AmTweaks }
    }
    $seen = @{}; foreach ($t in $sel) { if (-not $seen.ContainsKey($t.Id)) { $seen[$t.Id] = 1; $t } }
}

switch ($Mode) {
    'List' {
        $AmTweaks | Sort-Object { $tierOrder[$_.Tier] }, Category, Id | Format-Table Id, Tier, Category, Option, Name -AutoSize | Out-String -Width 250 | Write-Host
        exit 0
    }
    'Status' {
        $rows = @(Get-AmStatusRows)
        $name = if ($ReportName) { $ReportName } else { Get-Date -Format 'yyyyMMdd-HHmmss' }
        $csv = Join-Path $script:AmBackupRoot "Tweaks-Status-$name.csv"
        $rows | Export-Csv -Path $csv -NoTypeInformation -Encoding UTF8
        $rows | Sort-Object { $tierOrder[$_.Tier] }, Category, Id | Format-Table Id, Tier, State, Default, Reversible, Name -AutoSize | Out-String -Width 250 | Write-Host
        $rows | Group-Object State | ForEach-Object { Write-Host ('  {0,-12} {1}' -f $_.Name, $_.Count) }
        Write-AmServiceGroupStatus
        Write-AmLog INFO "Status report written to $csv"
        exit 0
    }
    'Menu' {
        $rows = @(Get-AmStatusRows | Sort-Object { $tierOrder[$_.Tier] }, Category, Id)
        $picked = $null
        try { $picked = @($rows | Out-GridView -Title 'Amethyst tweaks - select one or more, then OK' -OutputMode Multiple -ErrorAction Stop) }
        catch {
            $rows | Format-Table Id, Tier, State, Name -AutoSize | Out-String -Width 250 | Write-Host
            $ids = (Read-Host 'Tweak ids (comma separated)') -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }
            $picked = @($rows | Where-Object { $ids -contains $_.Id })
        }
        if (-not $picked.Count) { Write-Host 'Nothing selected.'; exit 0 }
        $act = Read-Host "Type A to APPLY or U to UNDO the $($picked.Count) selected tweak(s)"
        $list = @($AmTweaks | Where-Object { ($picked.Id) -contains $_.Id })
        if ($act -match '^[Aa]') {
            $exp = @($list | Where-Object Tier -eq 'Experimental')
            if ($exp.Count) {
                Write-Host "Experimental: $($exp.Id -join ', '). Read the drawbacks in the status report first."
                if ((Read-Host 'Type I UNDERSTAND to include them') -cne 'I UNDERSTAND') { $list = @($list | Where-Object Tier -ne 'Experimental') }
            }
            foreach ($t in $list) { Invoke-AmTweakApply $t }
        } elseif ($act -match '^[Uu]') { foreach ($t in $list) { Invoke-AmTweakUndo $t } }
        else { Write-Host 'Cancelled.'; exit 0 }
        Write-Host 'Some changes need Explorer restart, sign-out or reboot (see the Restart column of -Mode Status).'
        exit (Complete-AmRun)
    }
    default {
        $list = @(Select-AmTweaks)
        if (-not $list.Count) { Write-AmLog WARN 'No tweaks selected: use -Id, -Option or -All.'; exit 0 }
        if ($Mode -eq 'Apply' -and $Id.Count -and -not $AllowExperimental) {
            $blocked = @($list | Where-Object { $_.Tier -eq 'Experimental' -and $Option -notcontains $_.Option })
            foreach ($b in $blocked) { Write-AmLog SKIPPED "$($b.Id) - experimental: add -AllowExperimental to apply it" }
            $list = @($list | Where-Object { $blocked -notcontains $_ })
        }
        if ($IncludeDefaultProfile) { Mount-AmDefaultHive }
        try {
            foreach ($t in $list) {
                try { if ($Mode -eq 'Apply') { Invoke-AmTweakApply $t } else { Invoke-AmTweakUndo $t } }
                catch { Write-AmLog FAILED "$($t.Id) - unexpected error: $($_.Exception.Message)" }
            }
        } finally { Dismount-AmDefaultHive }
        exit (Complete-AmRun)
    }
}
