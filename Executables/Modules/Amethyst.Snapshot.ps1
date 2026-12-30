# Amethyst snapshots: write down the settings of this PC, compare two moments, and go back to one.
# A snapshot is one JSON file in C:\AmethystBackup\Snapshots. It holds settings only: no files, names or passwords.

$script:AmSnapDir = Join-Path $script:AmBackupRoot 'Snapshots'
function Get-AmSafeName([string]$Name) { $n = ($Name -replace '[^\w\-. ]', '_').Trim(' .'); if (-not $n) { throw 'give the snapshot a name' }; $n.Substring(0, [math]::Min(60, $n.Length)) }

function New-AmSnapshot {
    $tweaks = [ordered]@{}; $values = [ordered]@{}; $services = [ordered]@{}; $tasks = [ordered]@{}; $startup = [ordered]@{}
    foreach ($t in $AmTweaks | Where-Object Tier -ne 'Retired') {
        $tweaks[$t.Id] = $(try { if (Get-AmSupport $t) { 'Unsupported' } else { Get-AmTweakState $t } } catch { 'Unknown' })
        if ($t.Reversible -eq 'No' -or $tweaks[$t.Id] -eq 'Unsupported') { continue }
        foreach ($c in @(Get-AmTweakChanges $t | Where-Object Where -ne 'action')) { $values[$c.Where] = $c.Now }
    }
    foreach ($s in Get-AmSubKeyNames 'HKLM\SYSTEM\CurrentControlSet\Services') { $v = Get-AmProviderValue 'service' $s; if ($v) { $services[$s] = $v } }
    foreach ($x in Get-ScheduledTask -ErrorAction SilentlyContinue) { $tasks["$($x.TaskPath)$($x.TaskName)"] = $(if ([string]$x.State -eq 'Disabled') { 'disabled' } else { 'enabled' }) }
    foreach ($e in Get-AmStartupEntries) { $startup[$e.Entry] = $e.State }
    [pscustomobject][ordered]@{ Format = 1; Time = (Get-Date).ToString('s'); Build = "$($script:AmEnv.Build).$($script:AmEnv.UBR)"; PowerPlan = [string](Get-AmActivePlan)
        Tweaks = [pscustomobject]$tweaks; Values = [pscustomobject]$values; Services = [pscustomobject]$services; Tasks = [pscustomobject]$tasks; Startup = [pscustomobject]$startup }
}
function Save-AmSnapshot([string]$Name) {
    New-Item -ItemType Directory -Path $script:AmSnapDir -Force | Out-Null
    $f = Join-Path $script:AmSnapDir "$(Get-AmSafeName $Name).json"
    if (Test-Path -LiteralPath $f) { throw "a snapshot '$Name' already exists" }
    Write-AmFileSafe $f (New-AmSnapshot | ConvertTo-Json -Depth 4); $f
}
function Read-AmSnapshot([string]$Name) {
    $f = Join-Path $script:AmSnapDir "$(Get-AmSafeName $Name).json"; if (-not (Test-Path -LiteralPath $f)) { throw "there is no snapshot '$Name'" }
    $s = Get-Content -LiteralPath $f -Raw -Encoding UTF8 | ConvertFrom-Json; if ($s.Format -ne 1) { throw "the snapshot '$Name' was made by another version" }; $s
}
function Get-AmSnapshots { if (Test-Path -LiteralPath $script:AmSnapDir) { Get-ChildItem -LiteralPath $script:AmSnapDir -Filter '*.json' | Sort-Object LastWriteTime | ForEach-Object { [pscustomobject]@{ Name = $_.BaseName; Time = $_.LastWriteTime.ToString('yyyy-MM-dd HH:mm') } } } }

# Every difference between two snapshots. Pure: works on two objects.
function Compare-AmSnapshots($Before, $After) {
    foreach ($k in 'Build', 'PowerPlan') { if ($Before.$k -ne $After.$k) { [pscustomobject]@{ Area = $k; Item = ''; Before = $Before.$k; After = $After.$k } } }
    foreach ($area in 'Tweaks', 'Values', 'Services', 'Tasks', 'Startup') {
        $a = @{}; $b = @{}
        if ($Before.$area) { foreach ($p in $Before.$area.PSObject.Properties) { $a[$p.Name] = [string]$p.Value } }
        if ($After.$area) { foreach ($p in $After.$area.PSObject.Properties) { $b[$p.Name] = [string]$p.Value } }
        foreach ($k in @(@($a.Keys) + @($b.Keys) | Sort-Object -Unique)) {
            $x = if ($a.ContainsKey($k)) { $a[$k] } else { '(missing)' }; $y = if ($b.ContainsKey($k)) { $b[$k] } else { '(missing)' }
            if ($x -cne $y) { [pscustomobject]@{ Area = $area; Item = $k; Before = $x; After = $y } }
        }
    }
}
# Which tweaks to undo and to apply so that all tweaks are again as in the snapshot. Changes nothing itself.
function Get-AmReturnPlan($Snapshot, $Current) {
    foreach ($p in $Snapshot.Tweaks.PSObject.Properties) {
        $now = [string]$Current.Tweaks.($p.Name); if (-not $now -or $now -eq [string]$p.Value) { continue }
        if ($p.Value -eq 'NotApplied' -and $now -in 'Applied', 'Partial') { [pscustomobject]@{ Id = $p.Name; Action = 'undo' } }
        elseif ($p.Value -eq 'Applied' -and $now -in 'NotApplied', 'Partial') { [pscustomobject]@{ Id = $p.Name; Action = 'apply' } }
        # Which half was set is not something a tweak can go back to by itself: tell instead of staying silent.
        elseif ($p.Value -eq 'Partial' -and $now -in 'Applied', 'NotApplied') { [pscustomobject]@{ Id = $p.Name; Action = 'by hand' } }
    }
}
