# The arithmetic of Measure.ps1: its functions are taken out of the script, nothing is measured on this PC.
. "$PSScriptRoot\Fakes.ps1"
$k = $null; $e = $null; $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $script:Src 'Measure.ps1'), [ref]$k, [ref]$e)
foreach ($f in $ast.FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] }, $false)) { . ([scriptblock]::Create($f.Extent.Text)) }
Test-That 'median' { Assert-Equal (Get-Median @(3, 1, 2)) 2; Assert-Equal (Get-Median @(4, 1, 2, 3)) 2.5; $true }
Test-That 'verdict: overlapping groups are noise' { Assert-Equal (Get-Verdict @(100, 110, 120) @(90, 105, 115) 1) 'within noise'; $true }
Test-That 'verdict: clear difference' { Assert-Equal (Get-Verdict @(100, 101) @(80, 81) 5) 'better'; Assert-Equal (Get-Verdict @(80, 81) @(100, 101) 5) 'worse'; Assert-Equal (Get-Verdict @(80, 81) @(100, 101) 5 $false) 'better'; $true }
Test-That 'verdict: below the floor is noise, nothing is no data' { Assert-Equal (Get-Verdict @(100) @(97) 5) 'within noise'; Assert-Equal (Get-Verdict @() @(97) 5) 'no data'; $true }
$ms = [double[]](@(10) * 990 + @(50) * 10)
Test-That 'frame figures' { $s = Get-FrameStats $ms; Assert-Equal ([math]::Round($s.Average, 2)) ([math]::Round(1000 / 10.4, 2)); Assert-Equal ([math]::Round($s.Low1, 2)) 20; Assert-Equal ([math]::Round($s.Low01, 2)) 20; $true }
Test-That 'too few frames are refused' { Test-Throws { Get-FrameStats @(10, 10) } '*only 2 frames*' }
$csv = { param($n, $v, $col) $l = @("Application,$col") + @($v | ForEach-Object { 'game.exe,' + $_.ToString([Globalization.CultureInfo]::InvariantCulture) }); [IO.File]::WriteAllLines((Join-Path $script:Work $n), $l) }
foreach ($i in 1..3) { & $csv "b-$i.csv" (@(10.0 + $i / 100) * 300) 'MsBetweenPresents'; & $csv "a-$i.csv" (@(8.0 + $i / 100) * 300) 'FrameTime' }
[IO.File]::WriteAllLines((Join-Path $script:Work 'two.csv'), @('Application,FrameTime', 'a.exe,1', 'b.exe,2'))
Test-That 'reads both PresentMon column names' { Assert-Equal (Read-Frames (Join-Path $script:Work 'b-1.csv')).Count 300; Assert-Equal (Read-Frames (Join-Path $script:Work 'a-1.csv')).Count 300; $true }
Test-That 'several programs in one file need a choice' { Test-Throws { Read-Frames (Join-Path $script:Work 'two.csv') } '*choose one*' }
$ps = Join-Path $PSHOME 'powershell.exe'; $m = Join-Path $script:Src 'Measure.ps1'
function Invoke-Measure([string[]]$a) { $o = (& $ps -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $m @a 2>&1 | Out-String); if ($LASTEXITCODE) { throw $o }; $o }
Test-That 'frame comparison from the command line' { $o = Invoke-Measure '-Frames', "$script:Work\b-*.csv,$script:Work\a-*.csv"; if ($o -notmatch 'Average FPS.*better') { throw $o }; $o = Invoke-Measure '-Frames', "$script:Work\b-1.csv,$script:Work\a-1.csv"; $o -match 'too few runs' }
$run = { param($n, $use, $svc) [IO.File]::WriteAllText((Join-Path $script:Work $n), (@{ Label = $n; Build = '26200.1'; TotalMB = 16000; InUseMB = $use; CommittedMB = 5000; StandbyMB = 100; Processes = 150; SvchostProcesses = 60; RunningServices = 80; StartupEntries = 5; CpuIdlePercentBusy = 1; RunningServiceList = $svc; Samples = @{ InUseMB = @(($use - 10), $use, ($use + 10)) } } | ConvertTo-Json -Depth 4)) }
& $run 'before.json' 5000 @('A', 'B'); & $run 'after.json' 4000 @('A')
[IO.File]::WriteAllText((Join-Path $script:Work 'old.json'), '{"Build":"26200.1","TotalMB":16000,"InUseMB":5000,"Processes":150,"RunningServiceList":["A"]}')
Test-That 'idle comparison from the command line' { $o = Invoke-Measure '-Compare', "$script:Work\before.json,$script:Work\after.json"; if ($o -notmatch 'InUseMB.*better') { throw $o }; if ($o -notmatch 'not after \(1\): B') { throw $o }; $o -match 'Result: 1 better, 0 worse' }
Test-That 'files of older versions still work' { (Invoke-Measure '-Compare', "$script:Work\old.json,$script:Work\after.json") -match 'InUseMB' }
Complete-Tests
