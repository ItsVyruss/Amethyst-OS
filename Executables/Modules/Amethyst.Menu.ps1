# Amethyst menu: the text interface behind Amethyst-Tweaks.cmd. Nothing stays running after you close it.
# Every change goes through: choose -> preview with the present and the new values -> confirm -> result.

function Read-AmAnswer([string]$Question) { ([string](Read-Host $Question)).Trim() }
function Write-AmTitle([string]$Text) { Write-Host ''; Write-Host "  $Text" -ForegroundColor Magenta; Write-Host "  $('-' * $Text.Length)" -ForegroundColor DarkGray }
# "1,3-5" -> 1 3 4 5; 'a' -> everything; numbers outside the list are ignored
function ConvertFrom-AmNumbers([string]$Text, [int]$Max) {
    if ($Text -match '^(a|all)$') { return @(1..$Max) }
    $n = foreach ($p in $Text -split '[,\s]+') { if ($p -match '^(\d{1,4})-(\d{1,4})$') { $a = [int]$Matches[1]; $b = [int]$Matches[2]; if ($a -le $b) { $a..[math]::Min($b, $Max) } } elseif ($p -match '^\d{1,4}$') { [int]$p } }
    @($n | Where-Object { $_ -ge 1 -and $_ -le $Max } | Select-Object -Unique)
}
function Write-AmPreview($Tweaks) {
    foreach ($t in $Tweaks) {
        $why = Get-AmSupport $t
        Write-Host ''; Write-Host "  $($t.Name)  [$(Get-AmRisk $t) risk]  $($t.Id)" -ForegroundColor White
        if ($why) { Write-Host "    left out: $why" -ForegroundColor DarkGray; continue }
        $c = @(Get-AmTweakChanges $t); $new = @($c | Where-Object Changes)
        if (-not $new.Count) { Write-Host '    already as wanted' -ForegroundColor DarkGray; continue }
        foreach ($x in $new) { Write-Host "    $($x.Where)"; Write-Host "      $(if ($x.Now) { "$($x.Now)  ->  " })$($x.New)" -ForegroundColor Cyan }
        if (@($c).Count -gt $new.Count) { Write-Host "    $(@($c).Count - $new.Count) more value(s) are already as wanted" -ForegroundColor DarkGray }
        if ($t.Drawback -and $t.Drawback -ne 'None.') { Write-Host "    Drawback: $($t.Drawback)" -ForegroundColor Yellow }
    }
}
# Preview, confirmation and execution, used by the menu and by Import / Recommend / Return.
# Returns $true when the changes were started.
function Invoke-AmConfirmed($Tweaks, [switch]$Yes, [switch]$AllowExperimental) {
    $sel = Resolve-AmSelection @($Tweaks); $list = @($sel.Apply)
    foreach ($d in $sel.Dropped) { Write-Host "  Left out: $($d.Tweak.Id) conflicts with $($d.With)" -ForegroundColor Yellow }
    $exp = @($list | Where-Object Tier -eq 'Experimental')
    if ($exp.Count -and -not $AllowExperimental) {
        if ($Yes) { $list = @($list | Where-Object Tier -ne 'Experimental') }
        else {
            Write-Host "  Experimental: $($exp.Id -join ', '). These can make things worse. Create a restore point first." -ForegroundColor Yellow
            if ((Read-AmAnswer 'Type I UNDERSTAND to include them') -cne 'I UNDERSTAND') { $list = @($list | Where-Object Tier -ne 'Experimental') }
        }
    }
    if (-not $list.Count) { Write-Host '  Nothing to do.'; return $false }
    if (-not $Yes) { Write-AmPreview $list; Write-Host ''; if ((Read-AmAnswer "Apply $($list.Count) tweak(s)? Type Y") -notmatch '^(y|yes)$') { Write-Host '  Nothing was changed.'; return $false } }
    foreach ($t in $list) { try { Invoke-AmTweakApply $t } catch { Write-AmLog FAILED "$($t.Id) - unexpected error: $($_.Exception.Message)" } }
    Write-AmResult $list
    return $true
}
function Write-AmResult($Tweaks) {
    $c = $script:AmCounts; Write-Host ''; Write-Host "  Done: $($c.APPLIED) applied, $($c.ALREADY) already set, $($c.SKIPPED) skipped, $($c.FAILED) failed." -ForegroundColor $(if ($c.FAILED) { 'Yellow' } else { 'Green' })
    if ($c.FAILED) { Write-Host "  A failed tweak was put back. The reason is in $script:AmLogFile" }
    $r = @($Tweaks | ForEach-Object { $_.Restart } | Select-Object -Unique)
    if ($r -contains 'Reboot') { Write-Host '  Restart Windows to finish.' } elseif ($r -contains 'SignOut') { Write-Host '  Sign out and in again to finish.' } elseif ($r -contains 'Explorer') { Write-Host '  Restart File Explorer, or sign out, to finish.' }
}

# One list of tweaks with everything you can do with it.
function Show-AmTweakList([string]$Title, $Tweaks) {
    $Tweaks = @($Tweaks | Where-Object { $_ }); if (-not $Tweaks.Count) { Write-Host '  Nothing here.'; return }
    while ($true) {
        Write-AmTitle $Title
        for ($i = 0; $i -lt $Tweaks.Count; $i++) {
            $t = $Tweaks[$i]; $why = Get-AmSupport $t; $s = if ($why) { 'n/a' } else { switch (Get-AmTweakState $t) { 'Applied' { 'ON' } 'NotApplied' { '-' } 'Partial' { 'partly' } 'One-time' { 'action' } default { '?' } } }
            Write-Host ('  {0,3}  {1,-7} {2,-7} {3}' -f ($i + 1), $s, (Get-AmRisk $t), $t.Name) -ForegroundColor $(if ($why) { 'DarkGray' } elseif ($s -eq 'ON') { 'Green' } else { 'Gray' })
        }
        Write-Host '  Columns: number, state (n/a = not for this PC), risk, name' -ForegroundColor DarkGray
        $a = Read-AmAnswer 'Numbers to apply (1,3-5 or all) | u + numbers = undo | i + number = explain | Enter = back'
        if (-not $a) { return }
        if ($a -match '^i\s*(\d+)') { $n = @(ConvertFrom-AmNumbers $Matches[1] $Tweaks.Count); if ($n.Count) { Write-AmTitle $Tweaks[$n[0] - 1].Name; Write-AmTweakInfo $Tweaks[$n[0] - 1]; $why = Get-AmSupport $Tweaks[$n[0] - 1]; if ($why) { Write-Host "  This PC    $why" -ForegroundColor Yellow }; [void](Read-AmAnswer 'Enter = back') }; continue }
        $undo = $a -match '^u\s*(.+)$'; $n = @(ConvertFrom-AmNumbers $(if ($undo) { $Matches[1] } else { $a }) $Tweaks.Count)
        if (-not $n.Count) { Write-Host '  Not understood.'; continue }
        $sel = @($n | ForEach-Object { $Tweaks[$_ - 1] }); Reset-AmCounts
        if ($undo) { [array]::Reverse($sel); foreach ($t in $sel) { Invoke-AmTweakUndo $t }; Write-AmResult $sel } else { [void](Invoke-AmConfirmed $sel) }
    }
}
function Reset-AmCounts { foreach ($k in @($script:AmCounts.Keys)) { $script:AmCounts[$k] = 0 } }

function Show-AmStartup {
    while ($true) {
        $l = @(Get-AmStartupEntries); Write-AmTitle 'Programs that start with Windows'
        if (-not $l.Count) { Write-Host '  None.'; return }
        for ($i = 0; $i -lt $l.Count; $i++) { $c = $l[$i].Command; Write-Host ('  {0,3}  {1,-9} {2,-42} {3}' -f ($i + 1), $l[$i].State, $l[$i].Entry, $c.Substring(0, [math]::Min(70, $c.Length))) }
        $a = Read-AmAnswer 'Numbers to switch off | u + numbers = put back | Enter = back'; if (-not $a) { return }
        $undo = $a -match '^u\s*(.+)$'; foreach ($n in @(ConvertFrom-AmNumbers $(if ($undo) { $Matches[1] } else { $a }) $l.Count)) { Set-AmStartupEntry $l[$n - 1].Entry $(if ($undo) { 'original' } else { 'disabled' }) }
    }
}
function Set-AmStartupEntry([string]$Entry, [string]$To) {
    try {
        if ($To -eq 'original') { [void](Restore-AmSetting -Kind 'startup' -Target $Entry); Write-AmLog APPLIED "startup '$Entry' - put back as it was" }
        elseif ((Set-AmSetting -Kind 'startup' -Target $Entry -Value $To -Owner 'startup').Changed) { Write-AmLog APPLIED "startup '$Entry' - $To" } else { Write-AmLog ALREADY "startup '$Entry' - already $To" }
    } catch { Write-AmLog FAILED "startup '$Entry' - $($_.Exception.Message)" }
}

function Show-AmMenu {
    while ($true) {
        Write-AmTitle "Amethyst OS   build $($script:AmEnv.Build).$($script:AmEnv.UBR)"
        Write-Host '   1  Check this PC            find what really slows it down'
        Write-Host '   2  Profiles                 a set of tweaks for one purpose'
        Write-Host '   3  All tweaks by category'
        Write-Host '   4  Search'
        Write-Host '   5  Startup programs'
        Write-Host '   6  Undo'
        Write-Host '   7  Snapshots                save, compare, go back'
        Write-Host '   8  Export or import a configuration'
        Write-Host '   9  Tweaks we left out, and why'
        Write-Host '  10  Report as a file         to read or to send to someone who helps you'
        Write-Host '  11  Look into an NVIDIA profile (.nip) before you import it'
        Write-Host '  12  Rust shell               status, install, update, Win+Tab on or off'
        $a = Read-AmAnswer 'Number, or Enter to close'
        try {
            switch ($a) {
                '' { return }
                '1' { Write-AmTitle 'Check this PC'; Write-Host '  Reading, this takes a moment...'; $d = Invoke-AmDiagnosis (Get-AmFacts); Write-AmDiagnosis $d; $r = @(Get-AmRecommended $d); if ($r.Count) { [void](Read-AmAnswer 'Enter = show the tweaks for these findings'); Show-AmTweakList 'Tweaks for these findings' @($r | ForEach-Object { Get-AmTweak $_.Id }) } else { [void](Read-AmAnswer 'Enter = back') } }
                '2' { $p = @(Get-AmProfiles); Write-AmTitle 'Profiles'; for ($i = 0; $i -lt $p.Count; $i++) { Write-Host ('  {0,3}  {1,-30} {2}' -f ($i + 1), $p[$i].name, $p[$i].for); Write-Host "       Expect: $($p[$i].expect)" -ForegroundColor DarkGray }
                    $n = @(ConvertFrom-AmNumbers (Read-AmAnswer 'Number, or Enter = back') $p.Count); if ($n.Count) { Show-AmTweakList "$($p[$n[0] - 1].name)  (type: all)" @($p[$n[0] - 1].tweaks | ForEach-Object { Get-AmTweak $_ }) } }
                '3' { $g = @($AmTweaks | Where-Object Tier -ne 'Retired' | Group-Object { $_.Category } | Sort-Object Name); Write-AmTitle 'Categories'; for ($i = 0; $i -lt $g.Count; $i++) { Write-Host ('  {0,3}  {1} ({2})' -f ($i + 1), $g[$i].Name, $g[$i].Count) }
                    $n = @(ConvertFrom-AmNumbers (Read-AmAnswer 'Number, or Enter = back') $g.Count); if ($n.Count) { Show-AmTweakList $g[$n[0] - 1].Name $g[$n[0] - 1].Group } }
                '4' { $q = Read-AmAnswer 'Search for'; if ($q) { $h = @(Search-AmTweaks $q); foreach ($x in $h | Where-Object Kind -ne 'tweak') { Write-Host "  [$($x.Kind)] $($x.Name): $($x.Text)" -ForegroundColor DarkGray }; Show-AmTweakList "Results for '$q'" @($h | Where-Object Kind -eq 'tweak' | ForEach-Object { Get-AmTweak $_.Id }) } }
                '5' { Show-AmStartup }
                '6' { $runs = @(Get-AmRuns (Get-AmJournal 5000)); Write-AmTitle 'Undo'; if (-not $runs.Count) { Write-Host '  Amethyst has no applied tweak on record.'; continue }
                    for ($i = 0; $i -lt $runs.Count; $i++) { Write-Host ('  {0,3}  {1}  {2} tweak(s): {3}' -f ($i + 1), ([string]$runs[$i].Time).Substring(0, 16).Replace('T', ' '), $runs[$i].Ids.Count, (@($runs[$i].Ids | Select-Object -First 4) -join ', ')) }
                    $n = @(ConvertFrom-AmNumbers (Read-AmAnswer 'Number = choose what to undo from that time, Enter = back') $runs.Count); if ($n.Count) { Show-AmTweakList 'Undo with: u all' @($runs[$n[0] - 1].Ids | ForEach-Object { Get-AmTweak $_ }) } }
                '7' { $s = @(Get-AmSnapshots); Write-AmTitle 'Snapshots'; foreach ($x in $s) { Write-Host "  $($x.Time)  $($x.Name)" }
                    $b = Read-AmAnswer 's name = save now | c name = compare with now | r name = tweaks back to it | Enter = back'
                    if ($b -match '^s\s+(.+)$') { Write-Host "  Saved: $(Save-AmSnapshot $Matches[1])" } elseif ($b -match '^c\s+(.+)$') { $x = @(Compare-AmSnapshots (Read-AmSnapshot $Matches[1]) (New-AmSnapshot)); if ($x.Count) { $x | Format-Table -AutoSize -Wrap | Out-String -Width 200 | Write-Host } else { Write-Host '  No difference.' } } elseif ($b -match '^r\s+(.+)$') { Reset-AmCounts; Invoke-AmReturn $Matches[1] } }
                '8' { $b = Read-AmAnswer 'e path = export the tweaks that are on (.json or .apbx) | i path = import | Enter = back'
                    if ($b -match '^e\s+(.+)$') { $f = $Matches[1].Trim('"'); Write-Host "  Written: $(Export-AmSelection $f ([IO.Path]::GetFileNameWithoutExtension($f)) (Get-AmAppliedIds))" }
                    elseif ($b -match '^i\s+(.+)$') { $x = Import-AmSelection $Matches[1].Trim('"'); foreach ($y in $x.Rejected) { Write-Host "  Left out: $($y.Id) ($($y.Why))" -ForegroundColor Yellow }; Reset-AmCounts; [void](Invoke-AmConfirmed @($x.Ids | ForEach-Object { Get-AmTweak $_ })) } }
                '9' { Write-AmGuide; [void](Read-AmAnswer 'Enter = back') }
                '10' { Write-Host '  Reading, this takes a moment...'; Write-Host "  Written: $(Save-AmReport)" }
                '11' { $f = Read-AmAnswer 'Path of the .nip file, or Enter = back'; if ($f) { Write-AmNip $f.Trim('"') } }
                '12' { Write-AmTitle 'Rust shell (WinRust)'; Write-AmWinRustStatus; Show-AmTweakList 'Rust shell' @($AmTweaks | Where-Object Category -eq 'Rust shell')
                    if ((Get-AmWinRustVersion) -and (Read-AmAnswer 'u = look for an update of WinRust, Enter = back') -eq 'u') { Write-Host "  $((Update-AmWinRust) -replace '^SKIP:\s*', '')" } }
                default { Write-Host '  Not understood.' }
            }
        } catch { Write-Host "  $($_.Exception.Message)" -ForegroundColor Yellow }
    }
}
function Write-AmGuide([string]$Id) {
    foreach ($g in Get-AmGuide | Where-Object { -not $Id -or $_.id -eq $Id }) { Write-Host ''; Write-Host "  $($g.name)  [$($g.kind)]" -ForegroundColor White; Write-Host "    $($g.why)"; Write-Host "    Instead: $($g.instead)"; if ($g.fix) { Write-Host "    Put back with: $($g.fix)" }; Write-Host "    $($g.source)" -ForegroundColor DarkGray }
}
function Get-AmAppliedIds { @($AmTweaks | Where-Object { $_.Tier -notin 'Retired', 'Experimental' -and $_.Reversible -ne 'No' -and $_.Category -ne 'Repair' -and -not (Get-AmSupport $_) -and (Get-AmTweakState $_) -eq 'Applied' } | ForEach-Object { $_.Id }) }
function Invoke-AmReturn([string]$Name, [switch]$Yes) {
    $plan = @(Get-AmReturnPlan (Read-AmSnapshot $Name) (New-AmSnapshot)); if (-not $plan.Count) { Write-Host '  All tweaks are already as in the snapshot.'; return }
    foreach ($p in $plan) { Write-Host ('  {0,-8} {1}' -f $p.Action, $p.Id) }
    if (@($plan | Where-Object Action -eq 'by hand').Count) { Write-Host "  By hand: these were only partly set in the snapshot. See their values with: Tweaks.ps1 -Mode Compare -Name `"$Name`"" -ForegroundColor Yellow }
    $plan = @($plan | Where-Object Action -ne 'by hand'); if (-not $plan.Count) { return }
    if (-not $Yes -and (Read-AmAnswer "Change $($plan.Count) tweak(s)? Type Y") -notmatch '^(y|yes)$') { Write-Host '  Nothing was changed.'; return }
    $undo = @($plan | Where-Object Action -eq 'undo'); [array]::Reverse($undo); foreach ($p in $undo) { Invoke-AmTweakUndo (Get-AmTweak $p.Id) }
    foreach ($t in @((Resolve-AmSelection @($plan | Where-Object Action -eq 'apply' | ForEach-Object { Get-AmTweak $_.Id })).Apply)) { Invoke-AmTweakApply $t }
}
