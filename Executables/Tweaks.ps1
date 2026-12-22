# =================================================================================================
#  Amethyst tweaks, command line: apply / undo / report every tweak individually.
#  The engine is in Modules\, the tweaks in TweakCatalog.ps1 and Catalog\.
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
#    .\Tweaks.ps1 -Mode Changed                      adapter, TCP, power and graphics settings: original and current value
#    .\Tweaks.ps1 -Mode Profile -Name competitive -DryRun    show what a profile would do on this PC
#    .\Tweaks.ps1 -Mode Profile -Name competitive            apply it (default, minimal-idle, max-performance, competitive)
#  Experimental tweaks need -AllowExperimental when selected by -Id (there are none at the moment).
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
    [ValidateSet('Apply', 'Undo', 'Status', 'List', 'Menu', 'Record', 'Profile', 'Changed')][string]$Mode = 'Status',
    [string[]]$Option,
    [string[]]$Id,
    [string]$Name,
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
if ($Mode -in 'Apply', 'Undo', 'Menu', 'Record', 'Profile' -and -not $isAdmin) { Write-AmLog FAILED 'Run this from an elevated (Administrator) PowerShell.'; exit 1 }

# Two programs that change settings at the same time could overwrite each other's records.
$lock = $null
if ($Mode -in 'Apply', 'Undo', 'Menu', 'Record', 'Profile') {
    $lock = New-Object Threading.Mutex($false, 'Global\AmethystEngine')
    try { $got = $lock.WaitOne(30000) } catch [Threading.AbandonedMutexException] { $got = $true }
    if (-not $got) { Write-AmLog FAILED 'Another Amethyst change is still running. Wait until it is done, then run this again.'; exit 1 }
}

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
    'Record' { try { Save-AmAllOriginals } catch { Write-AmLog FAILED "originals could not be recorded: $($_.Exception.Message)" }; exit (Complete-AmRun) }
    'Changed' { Get-AmChangedSettings | Format-Table Component, Original, Current, Owner, Key -AutoSize | Out-String -Width 250 | Write-Host; exit 0 }
    'Profile' {
        $p = Get-AmProfiles | Where-Object { $_.id -eq $Name }
        if (-not $p) { Write-AmLog FAILED "unknown profile '$Name' (use: $((Get-AmProfiles | ForEach-Object id) -join ', '))"; exit 1 }
        if ($DryRun) { New-AmPlan $p.tweaks | Format-Table Action, Risk, Name, Why -AutoSize | Out-String -Width 250 | Write-Host; exit 0 }
        Invoke-AmPlan $p.name $p.tweaks | Format-Table Result, Tweak, Restart -AutoSize | Out-String -Width 250 | Write-Host
        exit (Complete-AmRun)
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
            if ($Mode -eq 'Undo' -and $All) { Restore-AmManualSettings }
        } finally { Dismount-AmDefaultHive }
        exit (Complete-AmRun)
    }
}
