# Amethyst profiles.
# A profile is only a list of tweak ids (Config\profiles.json). New-AmPlan shows what would happen on this PC;
# Invoke-AmPlan does it and checks the result.

function Get-AmProfiles { (Get-Content (Join-Path $script:AmRoot 'Config\profiles.json') -Raw | ConvertFrom-Json).profiles }
function Get-AmTweak([string]$Id) { $AmTweaks | Where-Object { $_.Id -eq $Id } | Select-Object -First 1 }

function New-AmPlan([string[]]$Ids) {
    foreach ($id in ($Ids | Select-Object -Unique)) {
        $t = Get-AmTweak $id
        if (-not $t) { [pscustomobject]@{ Id = $id; Name = $id; Risk = ''; Action = 'skip'; Why = 'not a tweak of this version'; Benefit = ''; Drawback = ''; Restart = '' }; continue }
        $why = Get-AmSupport $t; $state = if ($why) { 'Unsupported' } else { Get-AmTweakState $t }
        $act = if ($why -or $t.Tier -eq 'Retired') { 'skip' } elseif ($state -eq 'Applied') { 'keep' } else { 'apply' }
        [pscustomobject]@{ Id = $id; Name = $t.Name; Risk = Get-AmRisk $t; Action = $act; Why = $(if ($why) { $why } elseif ($act -eq 'keep') { 'already set' } elseif ($act -eq 'skip') { $t.RetiredReason } else { $t.Benefit }); Benefit = $t.Benefit; Drawback = $t.Drawback; Restart = $t.Restart }
    }
}
function Invoke-AmPlan([string]$Name, [string[]]$Ids) {
    # Order and conflicts first: the power plan has to be active before settings are written into it.
    $sel = Resolve-AmSelection @($Ids | ForEach-Object { Get-AmTweak $_ } | Where-Object { $_ })
    foreach ($d in $sel.Dropped) { Write-AmLog SKIPPED "$($d.Tweak.Id) - conflicts with '$($d.With)'" }
    $plan = @(New-AmPlan @($sel.Apply | ForEach-Object { $_.Id })); $todo = @($plan | Where-Object Action -eq 'apply'); $n = 0
    $rows = foreach ($p in $plan) {
        if ($p.Action -ne 'apply') { [pscustomobject]@{ Tweak = $p.Name; Result = $(if ($p.Action -eq 'keep') { 'already set' } else { 'skipped' }); Detail = $p.Why; Restart = '' }; continue }
        $n++
        $t = Get-AmTweak $p.Id; $f = $script:AmCounts.FAILED; $k = $script:AmCounts.SKIPPED; Invoke-AmTweakApply $t; $s = Get-AmTweakState $t
        $res = if ($script:AmCounts.FAILED -gt $f) { 'failed, put back' } elseif ($script:AmCounts.SKIPPED -gt $k) { 'skipped, see the log' } elseif ($s -in 'Applied', 'One-time', 'Unknown') { 'applied and checked' } else { "check again after a restart ($s)" }
        [pscustomobject]@{ Tweak = $p.Name; Result = $res; Detail = $p.Benefit; Restart = $t.Restart }
    }
    Add-AmJournal -Action Profile -Id $Name -Component 'Profile' -Stage Result -Result "$n tweak(s)" -Detail (($todo | ForEach-Object Id) -join ', ')
    return @($rows)
}
# Recorded settings that no tweak of this version owns any more.
function Restore-AmManualSettings {
    foreach ($key in @($script:AmSetOrig.Keys)) {
        $kind, $target = $key -split '\|', 2
        try { $v = Restore-AmSetting -Kind $kind -Target $target; Write-AmLog APPLIED "$key - original restored ($(([string]$v).Substring(0, [math]::Min(40, ([string]$v).Length))))" }
        catch { if ($_.Exception.Message -like '*not present*') { Write-AmLog SKIPPED "$key - $($_.Exception.Message)" } else { Write-AmLog FAILED "$key - $($_.Exception.Message)" } }
    }
}
# Records the original value of every single-switch tweak before the playbook writes the same values, so
# Undo returns to what this PC had before Amethyst, not to a guessed default.
function Save-AmAllOriginals {
    $n = 0
    foreach ($t in $AmTweaks | Where-Object { $_.Option -eq 'control' -and $_.Category -ne 'Repair' }) { foreach ($r in @($t.Reg | Where-Object { $_ })) { foreach ($tg in @(Resolve-AmRegTargets $r.Key -CurrentOnly)) { if (Save-AmOriginalValue $tg $r.Name $t.Id) { $n++ } } } }
    Write-AmLog APPLIED "$n original value(s) recorded"
}

