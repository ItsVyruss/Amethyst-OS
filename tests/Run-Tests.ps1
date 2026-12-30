# Runs all offline tests, each suite in its own process, at the same time. Changes nothing on this PC.
param([string[]]$Suite = @('Static', 'Engine', 'RoundTrip', 'Features', 'Measure', 'Taskbar', 'Safety', 'WinRust'))
$ps = Join-Path $PSHOME 'powershell.exe'; $jobs = @()
foreach ($s in $Suite) {
    $log = [IO.Path]::GetTempFileName()
    $p = Start-Process -FilePath $ps -ArgumentList '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSScriptRoot\$s.Tests.ps1`"" -RedirectStandardOutput $log -PassThru -WindowStyle Hidden
    $null = $p.Handle; $jobs += [pscustomobject]@{ Name = $s; Process = $p; Log = $log }
}
$bad = 0
foreach ($j in $jobs) {
    if (-not $j.Process.WaitForExit(300000)) { $j.Process.Kill(); Write-Host "FAIL  $($j.Name): no result after 5 minutes" }
    Write-Host "`n[$($j.Name)]"; $out = @(Get-Content -LiteralPath $j.Log); $out | Where-Object { $_ -match '^(FAIL|NOTE|\d+ passed)' } | Write-Host
    if ($j.Process.ExitCode -ne 0 -or -not @($out -match '^\d+ passed').Count) { $bad++; if (-not @($out -match '^\d+ passed').Count) { Write-Host 'FAIL  the suite stopped before its end' } }; Remove-Item -LiteralPath $j.Log -ErrorAction SilentlyContinue
}
Write-Host "`n$(if ($bad) { "$bad suite(s) FAILED" } else { 'All suites passed' })"; exit $bad
