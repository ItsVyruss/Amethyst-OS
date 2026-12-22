# Amethyst one-time actions: checks and clean-ups that Windows itself offers. They run once and change no setting.

@{ Id = 'maint-check-files'; Name = 'Check and repair Windows files'; Category = 'Storage & Maintenance'; Tier = 'Safe'; Option = 'control'; Reversible = 'No'; Restart = 'None'
   Description = 'Runs DISM /RestoreHealth, then sfc /scannow.'
   Benefit = 'Repairs damaged system files, the usual cause of failing updates.'; Drawback = 'Takes 10 to 30 minutes and needs the Internet.'; Compat = 'All supported builds.'
   Default = 'Not run.'; Source = 'https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/repair-a-windows-image'
   Test = { $null }
   Apply = {
       & dism.exe /English /Online /Cleanup-Image /RestoreHealth /NoRestart 2>&1 | Out-Null; $d = $LASTEXITCODE
       & sfc.exe /scannow 2>&1 | Out-Null; $s = $LASTEXITCODE
       if ($d -notin 0, 3010) { throw "DISM ended with code $d (sfc: $s). See C:\Windows\Logs\DISM\dism.log" }
       if ($s -ne 0) { throw "sfc ended with code $s. See C:\Windows\Logs\CBS\CBS.log" }
       'Windows files checked'
   } }

@{ Id = 'maint-check-drive'; Name = 'Check the Windows drive for errors'; Category = 'Storage & Maintenance'; Tier = 'Safe'; Option = 'control'; Reversible = 'No'; Restart = 'None'
   Description = 'Runs chkdsk /scan while Windows is running. Nothing is repaired without asking.'
   Benefit = 'Finds file system errors before they cost data.'; Drawback = 'Takes a few minutes.'; Compat = 'All supported builds.'
   Default = 'Not run.'; Source = 'https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/chkdsk'
   Test = { $null }
   Apply = {
       & chkdsk.exe $env:SystemDrive /scan 2>&1 | Out-Null
       switch ($LASTEXITCODE) { 0 { 'no errors found' } 1 { 'errors were found and fixed' } default { throw "chkdsk ended with code $LASTEXITCODE. Errors may need: chkdsk $env:SystemDrive /spotfix (with a restart)" } }
   } }

@{ Id = 'maint-optimize-drives'; Name = 'Optimize the Windows drive now'; Category = 'Storage & Maintenance'; Tier = 'Safe'; Option = 'control'; Reversible = 'No'; Restart = 'None'
   Description = 'Runs defrag /O: TRIM for an SSD, defragmentation for a hard disk.'
   Benefit = 'The same as the weekly task of Windows, at once.'; Drawback = 'A hard disk can take hours.'; Compat = 'All supported builds.'
   Default = 'Not run.'; Source = 'https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/defrag'
   Test = { $null }
   Apply = {
       $out = & defrag.exe $env:SystemDrive /O 2>&1; if ($LASTEXITCODE -notin @(0)) { throw "defrag.exe ended with code $LASTEXITCODE : $((@($out) | Select-Object -Last 2) -join ' ')" }
       'drive optimized'
   } }

@{ Id = 'maint-shader-cache'; Name = 'Clear the DirectX shader cache'; Category = 'Storage & Maintenance'; Tier = 'Safe'; Option = 'control'; Reversible = 'No'; Restart = 'None'
   Description = 'Deletes the files in %LocalAppData%\D3DSCache.'
   Benefit = 'Can fix stutter, wrong textures or crashes after a graphics driver update.'; Drawback = 'Games build the cache again: the first minutes stutter more. Do not do this regularly.'; Compat = 'All supported builds.'
   Default = 'Not run.'; Source = 'https://learn.microsoft.com/en-us/windows/win32/api/d3d12/nn-d3d12-id3d12shadercachesession'
   Test = { $null }
   Apply = {
       $d = Join-Path $env:LOCALAPPDATA 'D3DSCache'; if (-not (Test-Path -LiteralPath $d)) { return 'SKIP: there is no shader cache' }
       $n = 0; Get-ChildItem -LiteralPath $d -Recurse -File -Force -ErrorAction SilentlyContinue | ForEach-Object { try { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction Stop; $n++ } catch { } }
       "$n file(s) removed"
   } }

@{ Id = 'maint-flush-dns'; Name = 'Clear the DNS cache'; Category = 'Storage & Maintenance'; Tier = 'Safe'; Option = 'control'; Reversible = 'No'; Restart = 'None'
   Description = 'Clear-DnsClientCache.'
   Benefit = 'Helps when a website moved and does not open.'; Drawback = 'None.'; Compat = 'All supported builds.'
   Default = 'Not run.'; Source = 'https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/ipconfig'
   Test = { $null }
   Apply = {
       Clear-DnsClientCache -ErrorAction Stop; 'DNS cache cleared'
   } }

@{ Id = 'maint-sync-clock'; Name = 'Set the clock from the Internet'; Category = 'Storage & Maintenance'; Tier = 'Safe'; Option = 'control'; Reversible = 'No'; Restart = 'None'
   Description = 'Starts the Windows time service and runs w32tm /resync.'
   Benefit = 'Fixes sign-in and certificate errors caused by a wrong clock.'; Drawback = 'None.'; Compat = 'All supported builds.'
   Default = 'Not run.'; Source = 'https://learn.microsoft.com/en-us/windows-server/networking/windows-time-service/windows-time-service-tools-and-settings'
   Test = { $null }
   Apply = {
       Start-Service w32time -ErrorAction Stop
       $out = & w32tm.exe /resync /force 2>&1; if ($LASTEXITCODE -notin @(0)) { throw "w32tm.exe ended with code $LASTEXITCODE : $((@($out) | Select-Object -Last 2) -join ' ')" }
       'clock set'
   } }

@{ Id = 'maint-battery-report'; Name = 'Write a battery report'; Category = 'Storage & Maintenance'; Tier = 'Safe'; Option = 'control'; Reversible = 'No'; Restart = 'None'
   Description = 'Runs powercfg /batteryreport.'
   Benefit = 'Shows how much capacity the battery has left.'; Drawback = 'None.'; Compat = 'All supported builds.'
   Default = 'Not run.'; Source = 'https://learn.microsoft.com/en-us/windows-hardware/design/device-experiences/powercfg-command-line-options'
   When = @('battery'); Test = { $null }
   Apply = {
       $f = Join-Path $script:AmBackupRoot 'battery-report.html'
       $out = & powercfg.exe /batteryreport /output $f 2>&1; if ($LASTEXITCODE -ne 0) { throw "$out" }
       "written to $f"
   } }
