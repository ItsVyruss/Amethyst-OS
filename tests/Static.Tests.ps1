# Checks the source files and the tweak entries without applying anything.
. "$PSScriptRoot\Fakes.ps1"
$files = @(Get-ChildItem $script:Src -Recurse -Filter *.ps1)
$fn = @{}; $used = @{}
foreach ($f in $files) {
    $tok = $null; $err = $null; $a = [Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$tok, [ref]$err)
    Test-That "syntax $($f.Name)" { if ($err.Count) { throw $err[0].Message }; $true }
    if ($f.FullName -notmatch '\\(Modules|Catalog)\\|\\TweakCatalog') { continue }
    foreach ($x in $a.FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] }, $true)) { $fn[$x.Name] = 1 }
    foreach ($x in $a.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] }, $true)) { $n = $x.GetCommandName(); if ($n) { $used[$n] = $f.Name } }
}
# Commands that only read or format. Everything else the engine uses needs a stand-in in Fakes.ps1.
$reads = 'Add-Member Compare-Object Import-Csv Get-Process Add-Type ConvertFrom-Json ConvertTo-Json Export-Csv ForEach-Object Format-Table Get-ChildItem Get-Command Get-Content Get-Date Get-Disk Get-Item Get-Partition Get-PhysicalDisk Get-Service Get-UICulture Group-Object Join-Path New-Object Out-Null Out-String Read-Host Select-Object Sort-Object Split-Path Start-Sleep Where-Object Write-Host' -split ' '
Test-That 'every command that changes Windows has a stand-in' { $x = @($used.Keys | Where-Object { -not $fn[$_] -and $reads -notcontains $_ -and -not ([IO.File]::ReadAllText("$PSScriptRoot\Fakes.ps1") -match "function $([regex]::Escape($_)) |'$([regex]::Escape($_))'") }); if ($x) { throw "$($x -join ', ')" }; $true }
Test-That 'only Get-AmRoot opens the registry' { $x = @($files | Where-Object { $_.FullName -match '\\(Modules|Catalog)\\|\\TweakCatalog' -and $_.Name -ne 'Amethyst.Engine.ps1' } | Where-Object { [IO.File]::ReadAllText($_.FullName) -match 'Registry\]::(LocalMachine|CurrentUser|Users)' }); if ($x) { throw $x.Name }; $true }
Test-That 'only the WinRust module asks the web, and only for one header of GitHub' { $x = @($files | Where-Object { $_.FullName -match '\\(Modules|Catalog)\\' -and [IO.File]::ReadAllText($_.FullName) -match 'WebRequest|WebClient|HttpClient|Start-BitsTransfer' }); Assert-Equal @($x | ForEach-Object Name) 'Amethyst.WinRust.ps1'; $m = [regex]::Matches([IO.File]::ReadAllText($x[0].FullName), 'WebRequest\]::Create\("https://github\.com/'); $m.Count -eq 1 -and [IO.File]::ReadAllText($x[0].FullName) -match "Method = 'HEAD'" }
Test-That 'nothing downloads or runs text' { $x = @($files | Where-Object { $_.FullName -match '\\(Modules|Catalog)\\' } | Where-Object { [IO.File]::ReadAllText($_.FullName) -match 'Invoke-Expression|\biex\b|Invoke-WebRequest|Invoke-RestMethod|DownloadString|EncodedCommand' }); if ($x) { throw $x.Name }; $true }

$active = @($AmTweaks | Where-Object Tier -ne 'Retired'); $ids = @($AmTweaks | ForEach-Object { $_.Id })
Test-That 'ids are unique' { $d = @($AmTweaks | Group-Object { $_.Id } | Where-Object Count -gt 1); if ($d) { throw $d.Name }; $true }
foreach ($t in $active) { Test-That "entry $($t.Id)" {
    foreach ($f in 'Name', 'Category', 'Tier', 'Description', 'Benefit', 'Drawback', 'Compat', 'Reversible', 'Restart') { if (-not $t[$f]) { throw "$f is missing" } }
    if ($t.Tier -notin 'Safe', 'Recommended', 'Advanced', 'Experimental') { throw "tier $($t.Tier)" }; if ($t.Restart -notin 'None', 'Explorer', 'SignOut', 'Reboot') { throw "restart $($t.Restart)" }
    if (-not ($t.Reg -or $t.RegFrom -or $t.Settings -or $t.SettingsFrom -or $t.Apply)) { throw 'does nothing' }
    if ($t.Apply -and $t.Reversible -ne 'No' -and -not $t.Undo) { throw 'script without undo' }
    $i = Get-AmTweakInfo $t; if (-not $i.Default) { throw 'no Windows default' }; if ($i.Source -notmatch '^https://' -and $i.Source.Length -lt 25) { throw 'neither a source nor a statement that there is none' }; if (-not $i.How) { throw 'no implementation text' }
    if ("$($t.Description) $($t.Benefit)" -match '\d+\s*(%|percent)\s*(faster|more fps|higher|less latency)') { throw 'promises a percentage' }
    foreach ($c in @($t.When | Where-Object { $_ })) { [void](Test-AmCondition $c) }
    foreach ($x in @(@($t.Conflicts) + @($t.Needs) | Where-Object { $_ })) { if ($ids -notcontains $x) { throw "names the unknown tweak $x" } }
    foreach ($r in @($t.Reg | Where-Object { $_ })) { Assert-AmAllowed $r.Key $r.Name }; $true } }
foreach ($p in Get-AmProfiles) { Test-That "profile $($p.id)" {
    foreach ($x in $p.tweaks) { $t = Get-AmTweak $x; if (-not $t) { throw "unknown $x" }; if ($t.Tier -in 'Experimental', 'Retired') { throw "$x is $($t.Tier)" }; if ($t.Reversible -eq 'No') { throw "$x cannot be undone" } }
    $r = Resolve-AmSelection @($p.tweaks | ForEach-Object { Get-AmTweak $_ }); if ($r.Dropped.Count) { throw "$($r.Dropped[0].Tweak.Id) conflicts with $($r.Dropped[0].With)" }; $true } }
Test-That 'repairs do not work against the tweaks Amethyst applies itself' {
    $conf = [IO.File]::ReadAllText((Join-Path (Split-Path $script:Src) 'playbook.conf')); $on = @('core') + @([regex]::Matches($conf, '(?s)IsChecked="true">.*?<Name>(.+?)</Name>') | ForEach-Object { $_.Groups[1].Value })
    foreach ($t in $active | Where-Object { $on -contains $_.Option }) { $c = @(Get-AmConflicts $t | Where-Object { $_ -like 'fix-*' }); if ($c) { throw "$($t.Id) and $($c -join ', ')" } }; $true }
Test-That 'wizard sets exist' { $conf = [IO.File]::ReadAllText((Join-Path (Split-Path $script:Src) 'playbook.conf')); $n = @([regex]::Matches($conf, '<Name>profile-(.+?)</Name>') | ForEach-Object { $_.Groups[1].Value }); $all = @(Get-AmProfiles | ForEach-Object id); if ($n.Count -ne 4 -or @($n | Where-Object { $all -notcontains $_ })) { throw ($n -join ',') }; $true }
Test-That 'guide entries are complete and point to existing tweaks' { foreach ($g in Get-AmGuide) { foreach ($f in 'id', 'name', 'kind', 'why', 'instead', 'source') { if (-not $g.$f) { throw "$($g.id): $f" } }; foreach ($x in @($g.fix -split '[,\s]+' | Where-Object { $_ -match '^[a-z]+-[a-z0-9-]+$' })) { if ($ids -notcontains $x) { throw "$($g.id): $x" } } }; $true }
Test-That 'diagnosis rules point to existing tweaks and guide entries' { $s = [IO.File]::ReadAllText((Join-Path $script:Src 'Modules\Amethyst.Diagnose.ps1')); $gi = @(Get-AmGuide | ForEach-Object id)
    foreach ($m in [regex]::Matches($s, "-Guide '([^']+)'")) { if ($gi -notcontains $m.Groups[1].Value) { throw "guide $($m.Groups[1].Value)" } }
    foreach ($m in [regex]::Matches($s, "@\(((?:'[a-z0-9-]+'(?:, )?)+)\)")) { foreach ($x in [regex]::Matches($m.Groups[1].Value, "'([^']+)'")) { if ($ids -notcontains $x.Groups[1].Value) { throw "tweak $($x.Groups[1].Value)" } } }; $true }
Test-That 'tools copy of Measure.ps1 is identical' { [IO.File]::ReadAllText((Join-Path $script:Src 'Measure.ps1')) -ceq [IO.File]::ReadAllText((Join-Path (Split-Path $script:Src) 'tools\Measure-Amethyst.ps1')) }
Complete-Tests
