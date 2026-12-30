# =================================================================================================
#  Amethyst tweaks, command line: apply / undo / report every tweak individually.
#  The engine is in Modules\, the tweaks in TweakCatalog.ps1 and Catalog\.
#
#  After the playbook, the engine and catalog are in C:\AmethystBackup. Use them from an elevated
#  PowerShell (or double-click C:\AmethystBackup\Amethyst-Tweaks.cmd for a selection window):
#
#    .\Tweaks.ps1 -Mode Menu                         everything below in a text menu
#
#  Look only:
#    .\Tweaks.ps1 -Mode Diagnose                     what slows this PC down, with the reason
#    .\Tweaks.ps1 -Mode Status                       current state of every tweak (+ CSV report)
#    .\Tweaks.ps1 -Mode List [-Category Network]     ids, tiers, categories
#    .\Tweaks.ps1 -Mode Search -Name "usb"           find tweaks, and popular ones that are left out
#    .\Tweaks.ps1 -Mode Explain -Id game-hags        what, why, default, risk, source, undo
#    .\Tweaks.ps1 -Mode Preview -Id game-hags        present and new value of everything it would change
#    .\Tweaks.ps1 -Mode Guide [-Name timer-resolution]   popular tweaks we left out, and advice
#    .\Tweaks.ps1 -Mode WinRust [-Name update]     what is installed of the Rust shell; one update
#    .\Tweaks.ps1 -Mode Database -Path folder       all tweaks, services and removed apps as .json and .csv
#    .\Tweaks.ps1 -Mode NvidiaProfile -Path my.nip  what an NVIDIA Profile Inspector file would change
#    .\Tweaks.ps1 -Mode History                      what was applied and undone, newest last
#    .\Tweaks.ps1 -Mode Changed                      adapter, TCP, power and similar settings: original and current value
#    .\Tweaks.ps1 -Mode Report                       all of it as one HTML file in C:\AmethystBackup
#
#  Change (administrator):
#    .\Tweaks.ps1 -Mode Apply -Id game-hags,ui-menu-delay
#    .\Tweaks.ps1 -Mode Apply -Option minimal-ui     everything behind one playbook option
#    .\Tweaks.ps1 -Mode Recommend                    apply what -Mode Diagnose suggests, after a preview
#    .\Tweaks.ps1 -Mode Profile -Name competitive -DryRun    show what a profile would do on this PC
#    .\Tweaks.ps1 -Mode Profile -Name competitive            apply it (names: -Mode Profile without -Name)
#    .\Tweaks.ps1 -Mode Startup [-Name "user|Steam" [-To disabled|original]]
#    .\Tweaks.ps1 -Mode Undo  -Id exp-classic-context-menu
#    .\Tweaks.ps1 -Mode Undo  -Category Network      one category
#    .\Tweaks.ps1 -Mode Undo  -Run last              everything the last run applied
#    .\Tweaks.ps1 -Mode Undo  -All                   undo every tweak that has a recorded original
#    .\Tweaks.ps1 -Mode Snapshot -Name before        write down all settings
#    .\Tweaks.ps1 -Mode Compare -Name before         what is different now (-With other: compare two snapshots)
#    .\Tweaks.ps1 -Mode Return -Name before          tweaks back to that snapshot
#    .\Tweaks.ps1 -Mode Export -Path my.apbx         the tweaks that are on (or -Id ...) as .apbx or .json
#    .\Tweaks.ps1 -Mode Import -Path my.apbx         apply such a file, after a preview
#  -Yes skips the questions of Recommend, Import and Return.
#  Experimental tweaks need -AllowExperimental when selected by -Id.
#  Retired tweaks are never applied; undo them with  .\Tweaks.ps1 -Mode Undo -Option retired
#
#  Safety model
#    - Before a registry value is changed for the first time, its original state (type + data, or
#      "did not exist") is written to C:\AmethystBackup\Tweaks\registry-originals.json. Undo
#      restores exactly that state. Values are never "restored" to a guessed default.
#    - Every tweak is checked first: build range, desktop-only, required registry key, custom
#      prerequisites. Unsupported tweaks are SKIPPED with the reason; one failure never stops the run.
#    - A tweak is applied completely or not at all: on an error its changes are put back.
#    - Every apply/undo is appended to C:\AmethystBackup\Tweaks\journal.jsonl and history.csv.
#    - Microsoft Defender, Windows Security, SmartScreen and the firewall cannot be changed (see the
#      protected areas in Modules\Amethyst.Engine.ps1).
#    - Exit code 0 = OK, 1 = at least one tweak FAILED (AME Wizard shows an error, the playbook goes on).
# =================================================================================================
param(
    [ValidateSet('Apply', 'Undo', 'Status', 'List', 'Menu', 'Record', 'Profile', 'Changed', 'Diagnose', 'Recommend', 'Search', 'Explain', 'Preview', 'Guide', 'History', 'Report', 'Startup', 'Snapshot', 'Compare', 'Return', 'Export', 'Import', 'NvidiaProfile', 'WinRust', 'Database')][string]$Mode = 'Status',
    [string[]]$Option,
    [string[]]$Id,
    [string]$Name,
    [string]$Category,
    [string]$Run,
    [string]$With,
    [string]$Path,
    [ValidateSet('disabled', 'enabled', 'original')][string]$To,
    [switch]$Yes,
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

. "$PSScriptRoot\Modules\Amethyst.Load.ps1"

# ------------------------------------------------------------------ main ------------------------
Write-AmLog INFO ("{0} | build {1}.{2} ({3}) | edition {4} | {5}{6} | user {7} | mode {8}" -f $script:AmEnv.ProductName, $script:AmEnv.Build, $script:AmEnv.UBR, $script:AmEnv.DisplayVersion, $script:AmEnv.Edition,
    $(if ($script:AmEnv.IsPortable) { 'battery present' } else { 'no battery' }), $(if ($script:AmEnv.IsVM) { ', virtual machine' } else { '' }), $script:AmEnv.User, $Mode)

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$changes = $Mode -in 'Apply', 'Undo', 'Menu', 'Record', 'Profile', 'Recommend', 'Report', 'Snapshot', 'Return', 'Import' -or ($Mode -eq 'Startup' -and $To) -or ($Mode -eq 'WinRust' -and $Name -eq 'update')
if ($Mode -eq 'Profile' -and ($DryRun -or -not $Name)) { $changes = $false }
if ($changes -and -not $isAdmin) { Write-AmLog FAILED 'Run this from an elevated (Administrator) PowerShell.'; exit 1 }

# Two programs that change settings at the same time could overwrite each other's records.
$lock = $null
if ($changes) {
    $lock = New-Object Threading.Mutex($false, 'Global\AmethystEngine')
    try { $got = $lock.WaitOne(30000) } catch [Threading.AbandonedMutexException] { $got = $true }
    if (-not $got) { Write-AmLog FAILED 'Another Amethyst change is still running. Wait until it is done, then run this again.'; exit 1 }
}

if ($changes -and -not $DryRun -and $Mode -notin 'Record', 'Report', 'Snapshot') { try { Repair-AmInterrupted } catch { Write-AmLog WARN "An interrupted change could not be checked: $($_.Exception.Message)" } }

function Select-AmTweaks {
    $sel = @()
    if ($Id.Count) {
        foreach ($i in $Id) { $t = $AmTweaks | Where-Object Id -eq $i; if ($t) { $sel += $t } else { Write-AmLog WARN "unknown tweak id '$i' (see -Mode List)" } }
    }
    if ($Option.Count) { $sel += @($AmTweaks | Where-Object { $Option -contains $_.Option }) }
    if ($Category) { $sel += @($AmTweaks | Where-Object { $_.Category -eq $Category -and ($Mode -ne 'Apply' -or $_.Tier -in 'Safe', 'Recommended') }); if (-not $sel.Count) { Write-AmLog WARN "unknown category '$Category' (use: $(($AmTweaks | ForEach-Object { $_.Category } | Sort-Object -Unique) -join ', '))" } }
    if ($Run -and $Mode -eq 'Undo') {
        $runs = @(Get-AmRuns (Get-AmJournal 5000)); $r = if ($Run -eq 'last') { $runs | Select-Object -First 1 } else { $runs | Where-Object { $_.Run -eq $Run } | Select-Object -First 1 }
        if ($r) { $sel += @($r.Ids | ForEach-Object { Get-AmTweak $_ } | Where-Object { $_ }) } else { Write-AmLog WARN "no run '$Run' with anything left to undo (see -Mode History)" }
    }
    if ($All) {
        if ($Mode -eq 'Apply') { $sel += @($AmTweaks | Where-Object { $_.Tier -in 'Safe', 'Recommended' }) } else { $sel += $AmTweaks }
    }
    $seen = @{}; foreach ($t in $sel) { if (-not $seen.ContainsKey($t.Id)) { $seen[$t.Id] = 1; $t } }
}

switch ($Mode) {
    'List' {
        # Property names in a hashtable need a scriptblock to be sorted by.
        $AmTweaks | Where-Object { -not $Category -or $_.Category -eq $Category } | Sort-Object { $tierOrder[$_.Tier] }, { $_.Category }, { $_.Id } | ForEach-Object { [pscustomobject]@{ Id = $_.Id; Tier = $_.Tier; Risk = Get-AmRisk $_; Category = $_.Category; Option = $_.Option; Name = $_.Name } } | Format-Table -AutoSize | Out-String -Width 250 | Write-Host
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
    'Record' { try { Save-AmAllOriginals } catch { Write-AmLog FAILED "originals could not be recorded: $($_.Exception.Message)" }; exit (Complete-AmRun) }
    'Changed' { Get-AmChangedSettings | Format-Table Component, Original, Current, Owner, Key -AutoSize | Out-String -Width 250 | Write-Host; exit 0 }
    'Profile' {
        if (-not $Name) { Get-AmProfiles | Format-Table @{ n = 'Name'; e = { $_.id } }, for, expect -AutoSize -Wrap | Out-String -Width 200 | Write-Host; exit 0 }
        $p = Get-AmProfiles | Where-Object { $_.id -eq $Name }
        if (-not $p) { Write-AmLog FAILED "unknown profile '$Name' (use: $((Get-AmProfiles | ForEach-Object id) -join ', '))"; exit 1 }
        if ($DryRun) { New-AmPlan $p.tweaks | Format-Table Action, Risk, Name, Why -AutoSize | Out-String -Width 250 | Write-Host; exit 0 }
        if ($IncludeDefaultProfile) { Mount-AmDefaultHive }
        try { Invoke-AmPlan $p.name $p.tweaks | Format-Table Result, Tweak, Restart -AutoSize | Out-String -Width 250 | Write-Host } finally { Dismount-AmDefaultHive }
        exit (Complete-AmRun)
    }
    'Menu' { Show-AmMenu; exit 0 }
    'Diagnose' { $d = Invoke-AmDiagnosis (Get-AmFacts); Write-AmDiagnosis $d; $r = @(Get-AmRecommended $d); if ($r.Count) { Write-Host "  Apply the $($r.Count) matching tweak(s), after a preview, with: .\Tweaks.ps1 -Mode Recommend" }; exit 0 }
    'Recommend' { $d = Invoke-AmDiagnosis (Get-AmFacts); Write-AmDiagnosis $d; [void](Invoke-AmConfirmed @(Get-AmRecommended $d | ForEach-Object { Get-AmTweak $_.Id }) -Yes:$Yes); exit (Complete-AmRun) }
    'Search' { $h = @(Search-AmTweaks $Name); if ($h.Count) { $h | Format-Table Kind, Id, Name, Text -AutoSize -Wrap | Out-String -Width 200 | Write-Host } else { Write-Host "Nothing found for '$Name'." }; exit 0 }
    'Explain' { foreach ($t in @(Select-AmTweaks)) { Write-AmTitle $t.Name; Write-AmTweakInfo $t; $why = Get-AmSupport $t; Write-Host "  This PC    $(if ($why) { $why } else { Get-AmTweakState $t })" }; exit 0 }
    'Preview' { Write-AmPreview @(Select-AmTweaks); exit 0 }
    'Guide' { Write-AmGuide $Name; exit 0 }
    'NvidiaProfile' { try { Write-AmNip $Path; exit 0 } catch { Write-AmLog FAILED "NvidiaProfile - $($_.Exception.Message)"; exit 1 } }
    'WinRust' {
        if ($Name -eq 'update') { try { $r = [string](Update-AmWinRust); if ($r -like 'SKIP:*') { Write-AmLog SKIPPED $r.Substring(5).Trim() } else { Write-AmLog APPLIED $r } } catch { Write-AmLog FAILED "WinRust - $($_.Exception.Message)" }; exit (Complete-AmRun) }
        Write-AmTitle 'Rust shell (WinRust)'; Write-AmWinRustStatus; exit 0
    }
    'Database' { try { Write-Host "Written: $((Export-AmDatabase $Path) -join ', ')"; exit 0 } catch { Write-AmLog FAILED "Database - $($_.Exception.Message)"; exit 1 } }
    'History' { Get-AmJournal 5000 | Where-Object { $_.Stage -eq 'Result' -and $_.Action -in 'Apply', 'Undo', 'Profile' } | Select-Object -Last 200 | Format-Table @{ n = 'Time'; e = { ([string]$_.Time).Substring(0, 16) } }, Run, Action, Id, Result, Detail -AutoSize | Out-String -Width 220 | Write-Host; exit 0 }
    'Report' { try { Write-AmLog APPLIED "Report written to $(Save-AmReport)" } catch { Write-AmLog FAILED "Report: $($_.Exception.Message)" }; exit (Complete-AmRun) }
    'Startup' {
        if ($Name -and $To) { Set-AmStartupEntry $Name $To; exit (Complete-AmRun) }
        Get-AmStartupEntries | Format-Table State, Entry, Command -AutoSize | Out-String -Width 200 | Write-Host; exit 0
    }
    { $_ -in 'Snapshot', 'Compare', 'Return', 'Export', 'Import' } {
        try {
            switch ($Mode) {
                'Snapshot' { Write-AmLog APPLIED "Snapshot written to $(Save-AmSnapshot $Name)" }
                'Compare' { $x = @(Compare-AmSnapshots (Read-AmSnapshot $Name) $(if ($With) { Read-AmSnapshot $With } else { New-AmSnapshot })); if ($x.Count) { $x | Format-Table -AutoSize -Wrap | Out-String -Width 220 | Write-Host }; Write-Host "$($x.Count) difference(s)." }
                'Return' { Invoke-AmReturn $Name -Yes:$Yes }
                'Export' { $ids = if ($Id.Count -or $Option.Count -or $Category) { @(Select-AmTweaks | ForEach-Object { $_.Id }) } else { @(Get-AmAppliedIds) }; Write-AmLog APPLIED "Configuration with $($ids.Count) tweak(s) written to $(Export-AmSelection $Path $(if ($Name) { $Name } else { [IO.Path]::GetFileNameWithoutExtension($Path) }) $ids)" }
                'Import' { $x = Import-AmSelection $Path; foreach ($y in $x.Rejected) { Write-AmLog SKIPPED "$($y.Id) - $($y.Why)" }; [void](Invoke-AmConfirmed @($x.Ids | ForEach-Object { Get-AmTweak $_ }) -Yes:$Yes) }
            }
        } catch { Write-AmLog FAILED "$Mode - $($_.Exception.Message)" }
        exit (Complete-AmRun)
    }
    default {
        $list = @(Select-AmTweaks)
        if (-not $list.Count) { Write-AmLog WARN 'No tweaks selected: use -Id, -Option, -Category or -All.'; exit 0 }
        if ($Mode -eq 'Apply' -and $Id.Count -and -not $AllowExperimental) {
            $blocked = @($list | Where-Object { $_.Tier -eq 'Experimental' -and $Option -notcontains $_.Option })
            foreach ($b in $blocked) { Write-AmLog SKIPPED "$($b.Id) - experimental: add -AllowExperimental to apply it" }
            $list = @($list | Where-Object { $blocked -notcontains $_ })
        }
        if ($Mode -eq 'Apply') {
            $sel = Resolve-AmSelection $list; $list = @($sel.Apply)
            foreach ($d in $sel.Dropped) { Write-AmLog SKIPPED "$($d.Tweak.Id) - conflicts with '$($d.With)', which was selected as well" }
        } else { [array]::Reverse($list) }   # last change first
        if ($IncludeDefaultProfile) { Mount-AmDefaultHive }
        try {
            foreach ($t in $list) {
                try { if ($Mode -eq 'Apply') { Invoke-AmTweakApply $t } else { Invoke-AmTweakUndo $t } }
                catch { Write-AmLog FAILED "$($t.Id) - unexpected error: $($_.Exception.Message)" }
            }
            if ($Mode -eq 'Undo' -and $All) { Restore-AmManualSettings }
        } finally { Dismount-AmDefaultHive }
        exit (Complete-AmRun)
    }
}
