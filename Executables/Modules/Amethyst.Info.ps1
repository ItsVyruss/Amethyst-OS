# Amethyst knowledge: explains a tweak completely, searches, and lists popular tweaks that are left out on purpose.
# Reads only. The texts are in the tweak entries, Config\tweak-info.json and Config\guide.json.

function Read-AmConfig([string]$Name) { Get-Content -LiteralPath (Join-Path $script:AmRoot "Config\$Name") -Raw -Encoding UTF8 | ConvertFrom-Json }
function Get-AmGuide { if (-not $script:AmGuide) { $script:AmGuide = (Read-AmConfig 'guide.json').entries }; $script:AmGuide }

$script:AmPurposes = @{
    'Repair' = 'Compatibility'; 'Gaming' = 'Gaming'; 'Gaming & Input' = 'Gaming'; 'Power' = 'Efficiency'; 'CPU & Power' = 'Efficiency'; 'Network' = 'Performance'; 'Services' = 'Efficiency'; 'Scheduled tasks' = 'Efficiency'
    'Windows features' = 'Compatibility'; 'Developer' = 'Compatibility'; 'Storage & Maintenance' = 'Maintenance'; 'Windows Update' = 'Maintenance'; 'Privacy & AI' = 'Privacy'; 'Devices' = 'Compatibility'
}
function Get-AmPurpose($t) { if ($t.Purpose) { $t.Purpose } elseif ($script:AmPurposes.ContainsKey($t.Category)) { $script:AmPurposes[$t.Category] } elseif ($t.Id -like 'priv-*' -or $t.Id -in 'sys-recall-off', 'sys-advertising-id', 'sys-tailored-off', 'sys-activity-history', 'sys-suggestions-off', 'sys-search-web-off', 'sys-error-reporting', 'sys-clipboard-history') { 'Privacy' } else { 'Responsiveness' } }

# Everything there is to know about one tweak. How it is done, checked and undone is derived from the entry
# itself, so the text cannot differ from what the engine does.
function Get-AmTweakInfo($t) {
    if (-not $script:AmTweakInfo) { $script:AmTweakInfo = (Read-AmConfig 'tweak-info.json').tweaks }
    $extra = $script:AmTweakInfo.($t.Id)
    $how = @()
    foreach ($r in @($t.Reg | Where-Object { $_ })) { $how += $(if ($r.Delete) { "delete registry value $($r.Key)\$($r.Name)" } else { "registry value $($r.Key)\$(if ($r.Name) { $r.Name } else { '(default)' }) = $(@($r.Value) -join ',') ($($r.Type))" }) }
    if ($t.RegFrom) { $how += 'registry values that depend on this PC (see Preview)' }
    foreach ($s in @($t.Settings | Where-Object { $_ })) { $how += "$((Get-AmProvider $s.Kind).Component): $($s.Target) = $($s.Value)" }
    if ($t.SettingsFrom) { $how += 'settings of the devices or parts of Windows found on this PC (see Preview)' }
    if ($t.Apply) { $how += 'a script in the tweak entry' }
    $hw = @($t.When | Where-Object { $_ } | ForEach-Object { Get-AmConditionText $_ })
    if ($t.DesktopOnly) { $hw += 'desktop PCs only' }
    $builds = if ($t.MinBuild -and $t.MaxBuild) { "builds $($t.MinBuild) to $($t.MaxBuild)" } elseif ($t.MinBuild) { "build $($t.MinBuild) and later" } elseif ($t.MaxBuild) { "up to build $($t.MaxBuild)" } else { 'Windows 11 24H2, 25H2, 26H1 and 26H2 (builds 26100, 26200, 28000, 26300)' }
    [pscustomobject][ordered]@{
        Id = $t.Id; Name = $t.Name; Category = $t.Category; Purpose = Get-AmPurpose $t; Risk = Get-AmRisk $t; Tier = $t.Tier
        What = $t.Description; Expected = $t.Benefit; Drawback = $t.Drawback
        Windows = $builds; Hardware = $(if ($hw.Count) { $hw -join '; ' } else { 'any' }); Note = $t.Compat
        Default = $(if ($t.Default) { $t.Default } elseif ($extra) { $extra.Default } else { '' }); How = $how
        Check = $(if ($t.Reversible -eq 'No') { 'the action reports its result' } else { 'every value is read back after it is written' })
        Undo = $(if ($t.Reversible -eq 'No') { 'one-time action, nothing to undo' } else { 'the value recorded on this PC before the first change is put back and checked' })
        Restart = $(switch ($t.Restart) { 'None' { 'not needed' } 'Explorer' { 'restart File Explorer or sign out' } 'SignOut' { 'sign out' } 'Reboot' { 'restart Windows' } default { $t.Restart } })
        Conflicts = @(Get-AmConflicts $t); Needs = @($t.Needs | Where-Object { $_ })
        Source = $(if ($t.Source) { $t.Source } elseif ($extra) { $extra.Source } else { '' })
    }
}
function Write-AmTweakInfo($t) {
    $i = Get-AmTweakInfo $t
    foreach ($p in $i.PSObject.Properties) { $v = @($p.Value | Where-Object { "$_" }); if (-not $v.Count) { continue }; Write-Host ('  {0,-10} {1}' -f $p.Name, $v[0]); foreach ($x in $v | Select-Object -Skip 1) { Write-Host ('  {0,-10} {1}' -f '', $x) } }
}

# Finds tweaks and guide entries. Every word has to occur; hits in the name count most.
function Search-AmTweaks([string]$Text) {
    $words = @($Text.ToLower() -split '\s+' | Where-Object { $_ }); if (-not $words.Count) { return }
    $score = { param($title, $body) $s = 0; foreach ($w in $words) { if ($title.Contains($w)) { $s += 10 } elseif ($body.Contains($w)) { $s += 1 } else { return 0 } }; $s }
    $hits = @(foreach ($t in $AmTweaks | Where-Object Tier -ne 'Retired') {
        $reg = @($t.Reg | Where-Object { $_ } | ForEach-Object { "$($_.Key) $($_.Name)" }) -join ' '
        $s = & $score "$($t.Id) $($t.Name)".ToLower() "$($t.Category) $($t.Description) $($t.Benefit) $($t.Drawback) $($t.Compat) $reg".ToLower()
        if ($s) { [pscustomobject]@{ Score = $s; Kind = 'tweak'; Id = $t.Id; Name = $t.Name; Text = $t.Benefit } }
    })
    $hits += @(foreach ($g in Get-AmGuide) { $s = & $score "$($g.id) $($g.name)".ToLower() "$($g.why) $($g.instead)".ToLower(); if ($s) { [pscustomobject]@{ Score = $s; Kind = $(if ($g.kind -eq 'do it yourself') { 'advice' } else { 'left out' }); Id = $g.id; Name = $g.name; Text = $g.why } } })
    $hits | Sort-Object @{ e = 'Score'; Descending = $true }, Id
}
