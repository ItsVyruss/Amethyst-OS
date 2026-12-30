# Amethyst databases: every tweak, service and removed app as .json and .csv, together with what this PC has now.
# Reads only. Everything is taken from the lists the playbook itself uses, so the files cannot differ from it.

# The kind of a tweak. Nothing is called "verified performance": Amethyst has no measurement that holds for every PC.
function Get-AmTweakClass($t) {
    if ($t.Tier -eq 'Retired') { return 'Redundant, ineffective or harmful (only undone, never applied)' }
    if ($t.Tier -eq 'Experimental') { return 'Experimental' }
    if ($t.Category -in 'Repair', 'Rust shell') { return $(if ($t.Category -eq 'Repair') { 'Repair (back to the Windows default)' } else { 'Quality of life' }) }
    if ($t.When -or $t.DesktopOnly -or $t.RegFrom -or $t.SettingsFrom) { return 'Hardware-dependent' }
    switch (Get-AmPurpose $t) { 'Privacy' { 'Privacy' } { $_ -in 'Performance', 'Gaming', 'Efficiency' } { 'Performance (documented effect, not measured)' } default { 'Quality of life' } }
}
function Get-AmTweakDatabase {
    foreach ($t in $AmTweaks) {
        $i = Get-AmTweakInfo $t
        $base = [ordered]@{ Id = $t.Id; Name = $t.Name; Kind = Get-AmTweakClass $t; Category = $t.Category; Risk = $i.Risk; Option = $t.Option; What = $i.What; Benefit = $i.Expected; Drawback = $i.Drawback; Windows = $i.Windows; Hardware = $i.Hardware; WindowsDefault = $i.Default; Restart = $i.Restart; Reversible = $t.Reversible; Check = $i.Check; Source = $(if ($t.RetiredReason) { $t.RetiredReason } else { $i.Source }) }
        $rows = 0
        foreach ($r in @(Get-AmTweakReg $t)) { foreach ($tg in @(Resolve-AmRegTargets $r.Key -CurrentOnly)) {
            $c = try { & { $ErrorActionPreference = 'Stop'; Read-AmRegValue $tg.Root $tg.Sub $r.Name } } catch { $null }; $o = $script:AmOrig[(Get-AmOrigKey $tg $r.Name)]; $rows++
            [pscustomobject]($base + @{ Place = $r.Key; Value = $r.Name; Type = $r.Type; Proposed = $(if ($r.Delete) { '(deleted)' } else { @($r.Value) -join ',' }); Now = $(if (-not $c) { '(not readable)' } elseif ($c.Exists) { @($c.Value) -join ',' } else { '(not set)' }); Original = $(if (-not $o) { '' } elseif ($o.Existed) { @($o.Data) -join ',' } else { '(not set)' }) })
        } }
        foreach ($s in @(Get-AmTweakSettings $t)) { $now = try { [string](Get-AmProviderValue $s.Kind $s.Target) } catch { '' }; $rows++; [pscustomobject]($base + @{ Place = (Get-AmProvider $s.Kind).Component; Value = $s.Target; Type = 'setting'; Proposed = [string]$s.Value; Now = $now; Original = '' }) }
        if (-not $rows) { [pscustomobject]($base + @{ Place = ''; Value = ''; Type = 'script'; Proposed = ''; Now = [string](Get-AmTweakState $t); Original = '' }) }
    }
    # Popular tweaks that are left out, with the reason.
    foreach ($g in Get-AmGuide) { [pscustomobject]@{ Id = "guide:$($g.id)"; Name = $g.name; Kind = "Left out: $($g.kind)"; What = $g.why; Benefit = $g.instead; Source = $g.source } }
}
function Get-AmServiceDatabase {
    . (Join-Path $script:AmRoot 'ServiceList.ps1'); $text = (Read-AmConfig 'services.json').services
    $orig = @{}; $f = Join-Path $script:AmOriginalDir 'services.csv'; if (Test-Path $f) { foreach ($r in Import-Csv $f) { $orig[$r.Name] = $r.Start } }
    $word = @{ '0' = 'Boot'; '1' = 'System'; '2' = 'Automatic'; '3' = 'Manual'; '4' = 'Disabled' }
    $run = @{}; foreach ($x in @(Get-CimInstance -ClassName Win32_Service -ErrorAction SilentlyContinue)) { if ($x.ProcessId) { $run[$x.Name] = [int]$x.ProcessId } }
    $share = @{}; foreach ($x in $run.Values) { $share[$x]++ }
    $purpose = @{}; foreach ($m in [regex]::Matches([IO.File]::ReadAllText((Join-Path $script:AmRoot 'ServiceList.ps1')), "(?m)^\s+'([\w.]+)'\s*=\s*\d\s*#\s*(.+?)\s*$")) { $purpose[$m.Groups[1].Value] = $m.Groups[2].Value }
    foreach ($g in $AmServiceGroups.Keys) { foreach ($n in $AmServiceGroups[$g].Keys) {
        $s = Get-Service -Name $n -ErrorAction SilentlyContinue | Select-Object -First 1; $start = (Read-AmRegValue (Get-AmRoot 'HKLM') "SYSTEM\CurrentControlSet\Services\$n" 'Start').Value; $to = [string]$AmServiceGroups[$g][$n]
        $ram = if (-not $run[$n]) { '' } elseif ($share[$run[$n]] -gt 1) { 'shares a process' } else { $p = Get-Process -Id $run[$n] -ErrorAction SilentlyContinue; if ($p) { [string][math]::Round($p.PrivateMemorySize64 / 1MB, 1) } else { '' } }
        [pscustomobject][ordered]@{ Name = $n; DisplayName = [string]$s.DisplayName; Group = $g; Purpose = $purpose[$n]; Proposed = $(if ($to -eq '4') { 'Disabled' } else { "$($word[$to]) (Windows default; changed only when it is disabled now)" })
            Now = $(if ($null -eq $start) { 'not on this PC' } else { $word["$start"] }); Original = $(if ($orig[$n]) { $word[$orig[$n]] } else { '' }); NeedsServices = @($s.ServicesDependedOn | ForEach-Object { $_.Name } | Where-Object { $_ }) -join ', '; NeededBy = @($s.DependentServices | ForEach-Object { $_.Name } | Where-Object { $_ }) -join ', '
            MemoryMB = $ram; Consequence = $(if ($to -eq '4') { $text.$n } else { 'None.' }); Restore = 'C:\AmethystBackup\Restore.ps1 puts the recorded start type back' }
    } }
}
function Get-AmAppDatabase {
    $a = Read-AmConfig 'apps.json'
    foreach ($x in $a.apps) { [pscustomobject][ordered]@{ Package = $x.package; Purpose = $x.purpose; Action = $(if ($x.option) { "removed with the option $($x.option)" } else { 'removed' }); GetItBack = $x.again; Reversible = $(if ($x.again -like 'No longer*') { 'No' } else { 'Install again' }); Consequence = $x.consequence; Store = 'not affected'; Xbox = 'not affected'; WindowsUpdate = 'not affected'; Recovery = 'not affected' } }
    foreach ($x in $a.kept) { [pscustomobject][ordered]@{ Package = $x.package; Purpose = $x.why; Action = 'kept' } }
}
function Export-AmDatabase([string]$Folder) {
    if (-not $Folder) { throw 'name a folder: -Path C:\Folder' }
    $d = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Folder); [void][IO.Directory]::CreateDirectory($d)
    foreach ($n in 'tweaks', 'services', 'apps') {
        $rows = @(switch ($n) { 'tweaks' { Get-AmTweakDatabase } 'services' { Get-AmServiceDatabase } 'apps' { Get-AmAppDatabase } })
        $cols = @($rows | ForEach-Object { $_.PSObject.Properties.Name } | Select-Object -Unique)
        [IO.File]::WriteAllText((Join-Path $d "amethyst-$n.json"), (ConvertTo-Json $rows -Depth 4)); $rows | Select-Object $cols | Export-Csv -LiteralPath (Join-Path $d "amethyst-$n.csv") -NoTypeInformation -Encoding UTF8
        "amethyst-$n.json"; "amethyst-$n.csv"
    }
}
