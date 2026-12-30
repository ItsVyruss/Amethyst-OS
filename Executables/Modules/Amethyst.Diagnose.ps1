# Amethyst diagnosis: finds settings and hardware states that really cost performance or stability.
#
# Two separate halves:
#   Get-AmFacts      reads the PC. Changes nothing. A fact that cannot be read is $null, never a guess.
#   $AmRules         each rule looks only at the facts and returns a finding or nothing. That makes every rule testable
#                    without touching a PC. A rule whose facts are missing is reported as "not checked".
# There is no score: a number would pretend that such different things can be added up.

function Get-AmEvents([hashtable]$Filter, [int]$Days = 30) {
    try { @(Get-WinEvent -FilterHashtable ($Filter + @{ StartTime = (Get-Date).AddDays(-$Days) }) -MaxEvents 200 -ErrorAction Stop).Count }
    catch { if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*') { 0 } else { $null } }
}

$script:AmFactReaders = [ordered]@{
    Laptop     = { (Get-AmHardware).Laptop }
    VM         = { (Get-AmHardware).VM }
    Cpu        = { (Get-AmHardware).Cpu | Select-Object Name, Vendor, Hybrid, DualX3D, Cores, Logical }
    RamGB      = { (Get-AmHardware).RamGB }
    Memory     = { , @((Get-AmHardware).Memory) }
    Screens    = { , @((Get-AmHardware).Screens) }
    Disks      = { , @((Get-AmHardware).Disks) }
    Nics       = { , @((Get-AmHardware).Nics | Where-Object Status -eq 'Up' | ForEach-Object { [pscustomobject]@{ Name = $_.InterfaceDescription; Wired = $_.NdisPhysicalMedium -eq 14; Mbps = [math]::Round([double]$_.ReceiveLinkSpeed / 1e6); DriverDate = $_.DriverDate } }) }
    Gpus       = { , @((Get-AmHardware).Gpus | ForEach-Object { [pscustomobject]@{ Name = $_.Name; Vendor = $_.Vendor; DriverDays = $(if ($_.DriverDate) { [int]((Get-Date) - $_.DriverDate).TotalDays }) } }) }
    SystemFree = { $d = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'" -ErrorAction Stop; [pscustomobject]@{ FreeGB = [math]::Round($d.FreeSpace / 1GB); Percent = [math]::Round(100 * $d.FreeSpace / $d.Size) } }
    PageFile   = { $o = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop; [pscustomobject]@{ SizeMB = [int]($o.SizeStoredInPagingFiles / 1KB); CommitPercent = [int](100 - 100 * $o.FreeVirtualMemory / $o.TotalVirtualMemorySize) } }
    UptimeDays = { [math]::Round(((Get-Date) - (Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).LastBootUpTime).TotalDays, 1) }
    BootMs     = { $e = Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 100 } -MaxEvents 5 -ErrorAction Stop; $v = @($e | ForEach-Object { [int](([xml]$_.ToXml()).Event.EventData.Data | Where-Object Name -eq 'BootTime').'#text' } | Sort-Object); $v[[math]::Floor($v.Count / 2)] }
    Startup    = { , @(Get-AmStartupEntries) }
    Whea       = { Get-AmEvents @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WHEA-Logger' } }
    GpuResets  = { Get-AmEvents @{ LogName = 'System'; ProviderName = 'Display'; Id = 4101 } }
    DiskErrors = { Get-AmEvents @{ LogName = 'System'; ProviderName = 'disk'; Id = 7, 51, 153 } }
    PowerLoss  = { Get-AmEvents @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 41 } }
    CpuLimited = { Get-AmEvents @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Processor-Power'; Id = 37 } 7 }
    Services   = { $h = @{}; foreach ($s in 'wuauserv', 'BITS', 'CryptSvc', 'Winmgmt', 'WinDefend', 'mpssvc', 'EventLog', 'Schedule', 'Audiosrv', 'Dhcp', 'Dnscache') { $h[$s] = Get-AmProviderValue 'service' $s }; $h }
    Repairs    = { $h = @{}; foreach ($t in $AmTweaks | Where-Object { $_.Category -eq 'Repair' -or $_.Id -eq 'storage-trim' }) { $h[$t.Id] = $(try { if (Get-AmSupport $t) { 'Unsupported' } else { Get-AmTweakState $t } } catch { 'Unknown' }) }; $h }
    NicErrors  = { , @(Get-NetAdapter -Physical -ErrorAction Stop | Where-Object Status -eq 'Up' | ForEach-Object { $s = $_ | Get-NetAdapterStatistics -ErrorAction Stop; [pscustomobject]@{ Name = $_.InterfaceDescription; Packets = [double]$s.ReceivedUnicastPackets + [double]$s.SentUnicastPackets; Errors = [double]$s.ReceivedPacketErrors + [double]$s.OutboundPacketErrors } }) }
    DeadPins   = { , @(Get-AmDeadPins) }
    Lost       = { , @(Get-AmLostTweaks) }
    RestorePoint = { $r = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' -ErrorAction Stop; [int]$r.RPSessionInterval -ne 0 }
    Battery    = { if (-not (Get-AmHardware).Battery) { return $null }; $f = (Get-CimInstance -Namespace root\wmi -ClassName BatteryFullChargedCapacity -ErrorAction Stop | Select-Object -First 1).FullChargedCapacity; $d = (Get-CimInstance -Namespace root\wmi -ClassName BatteryStaticData -ErrorAction Stop | Select-Object -First 1).DesignedCapacity; if ($d) { [int](100 * $f / $d) } }
    NvidiaBar  = { $x = Join-Path $env:SystemRoot 'System32\nvidia-smi.exe'; if (-not (Test-Path -LiteralPath $x)) { return $null }
        $q = & $x --query-gpu=memory.total,pcie.link.width.current,pcie.link.width.max --format=csv,noheader,nounits 2>$null | Select-Object -First 1; $m = (& $x -q -d MEMORY 2>$null | Out-String)
        $a = "$q" -split ',\s*'; if ($a.Count -lt 3 -or $m -notmatch 'BAR1 Memory Usage\s+Total\s*:\s*(\d+)') { return $null }; [pscustomobject]@{ VramMB = [int]$a[0]; Bar1MB = [int]$Matches[1]; Width = [int]$a[1]; MaxWidth = [int]$a[2] } }
}
# Tweaks that Amethyst applied and that are no longer in effect, for example after a Windows feature update.
function Get-AmLostTweaks($Rows = (Get-AmJournal 5000)) {
    foreach ($id in @(Get-AmRuns $Rows | ForEach-Object Ids | Select-Object -Unique)) {
        $t = $AmTweaks | Where-Object { $_.Id -eq $id } | Select-Object -First 1
        if ($t -and $t.Tier -ne 'Retired' -and -not (Get-AmSupport $t) -and (Get-AmTweakState $t) -in 'NotApplied', 'Partial') { $id }
    }
}
function Get-AmFacts {
    $f = @{}
    foreach ($k in $script:AmFactReaders.Keys) { try { $f[$k] = & $script:AmFactReaders[$k] } catch { $f[$k] = $null } }
    $f
}

function New-AmFinding([string]$Level, [string]$Text, [string]$Advice, [string[]]$Tweaks = @(), [string]$Guide = '') { [pscustomobject]@{ Id = ''; Area = ''; Level = $Level; Text = $Text; Advice = $Advice; Tweaks = $Tweaks; Guide = $Guide } }

# Level: Problem (costs performance, stability or safety now) | Improve (worth a look) | Info
$script:AmRules = @(
    @{ Id = 'ram-speed'; Area = 'Memory'; Needs = 'Memory'; Test = { param($f)
        $slow = @($f.Memory | Where-Object { $_.Rated -gt 0 -and $_.Running -gt 0 -and $_.Running -lt $_.Rated * 0.95 })
        if ($slow.Count) { New-AmFinding 'Improve' "Memory runs at $($slow[0].Running) MT/s, but reports $($slow[0].Rated) MT/s." 'Look for XMP, EXPO or DOCP in the BIOS. Four modules or an older processor may not reach the full speed.' -Guide 'ram-profile' } } }
    @{ Id = 'ram-single'; Area = 'Memory'; Needs = 'Memory', 'VM'; Test = { param($f)
        if (-not $f.VM -and $f.Memory.Count -eq 1 -and $f.Memory[0].SizeGB -ge 4) { New-AmFinding 'Improve' "Only one memory module ($($f.Memory[0].SizeGB) GB, $($f.Memory[0].Slot))." 'With one module the processor usually reads memory at half the possible speed. A second, equal module helps games and integrated graphics most.' } } }
    @{ Id = 'ram-low'; Area = 'Memory'; Needs = 'RamGB'; Test = { param($f) if ($f.RamGB -le 8) { New-AmFinding 'Info' "$($f.RamGB) GB of memory." 'Fewer programs at startup make a real difference here. The profile "minimal-idle" fits.' } } }
    @{ Id = 'commit'; Area = 'Memory'; Needs = 'PageFile'; Test = { param($f) if ($f.PageFile.CommitPercent -ge 90) { New-AmFinding 'Problem' "$($f.PageFile.CommitPercent)% of the memory Windows can promise to programs is taken." 'Programs will soon fail or crash. Close some, and let Windows manage the page file.' @('fix-page-file') -Guide 'page-file-off' } } }
    @{ Id = 'no-page-file'; Area = 'Memory'; Needs = 'PageFile'; Test = { param($f) if ($f.PageFile.SizeMB -eq 0) { New-AmFinding 'Problem' 'There is no page file.' 'Programs crash when the reserved memory runs out, even with free RAM.' @('fix-page-file') -Guide 'page-file-off' } } }
    @{ Id = 'refresh'; Area = 'Graphics'; Needs = 'Screens'; Test = { param($f)
        $s = @($f.Screens | Where-Object { $_.MaxHz -ge $_.Hz + 5 }); if ($s.Count) { New-AmFinding 'Improve' "A screen runs at $($s[0].Hz) Hz, but can do $($s[0].MaxHz) Hz at $($s[0].Size)." 'Settings > System > Display > Advanced display.' -Guide 'refresh-rate' } } }
    @{ Id = 'gpu-driver-age'; Area = 'Graphics'; Needs = 'Gpus'; Test = { param($f)
        $o = @($f.Gpus | Where-Object { $_.Vendor -in 'NVIDIA', 'AMD', 'Intel' -and $_.DriverDays -gt 365 }); if ($o.Count) { New-AmFinding 'Info' "The driver of $($o[0].Name) is $([math]::Round($o[0].DriverDays / 30)) months old." 'New games often need a newer one. Get it from the manufacturer.' } } }
    @{ Id = 'gpu-resets'; Area = 'Graphics'; Needs = 'GpuResets'; Test = { param($f) if ($f.GpuResets -ge 1) { New-AmFinding 'Problem' "The graphics driver stopped and was restarted $($f.GpuResets) time(s) in 30 days." 'Usual causes: an unstable overclock or undervolt, heat, or a faulty driver.' -Guide 'tdr' } } }
    @{ Id = 'resizable-bar'; Area = 'Graphics'; Needs = 'NvidiaBar'; Test = { param($f) if ($f.NvidiaBar.VramMB -ge 6000 -and $f.NvidiaBar.Bar1MB -le 256) { New-AmFinding 'Improve' 'Resizable BAR is off.' 'If the graphics card (RTX 30 series and later) and mainboard support it, switch it on in the BIOS.' -Guide 'resizable-bar' } } }
    @{ Id = 'pcie-width'; Area = 'Graphics'; Needs = 'NvidiaBar', 'Laptop'; Test = { param($f) if (-not $f.Laptop -and $f.NvidiaBar.Width -gt 0 -and $f.NvidiaBar.Width -lt $f.NvidiaBar.MaxWidth) { New-AmFinding 'Info' "The graphics card uses $($f.NvidiaBar.Width) of $($f.NvidiaBar.MaxWidth) PCI Express lanes." 'Normal on some mainboards when an M.2 slot shares the lanes. Otherwise check that the card is in the top slot and seated well.' } } }
    @{ Id = 'whea'; Area = 'Hardware'; Needs = 'Whea'; Test = { param($f) if ($f.Whea -ge 1) { New-AmFinding 'Problem' "The hardware reported $($f.Whea) error(s) in 30 days (WHEA)." 'Set processor and memory overclocks, also XMP or EXPO, back to standard and see whether it stops. No Windows setting fixes this.' } } }
    @{ Id = 'power-loss'; Area = 'Hardware'; Needs = 'PowerLoss'; Test = { param($f) if ($f.PowerLoss -ge 2) { New-AmFinding 'Problem' "The PC went off without shutting down $($f.PowerLoss) times in 30 days." 'Crash, power cut or held power button. If you did not do it: check temperatures, memory and power supply.' @('sys-stop-on-crash') } } }
    @{ Id = 'cpu-limited'; Area = 'Processor'; Needs = 'CpuLimited'; Test = { param($f) if ($f.CpuLimited -ge 1) { New-AmFinding 'Problem' 'The firmware limited the processor speed in the last 7 days.' 'Usually heat, a weak charger or a power mode of the manufacturer. Clean the fans and use the original charger.' } } }
    @{ Id = 'disk-errors'; Area = 'Storage'; Needs = 'DiskErrors'; Test = { param($f) if ($f.DiskErrors -ge 5) { New-AmFinding 'Problem' "Drives reported $($f.DiskErrors) errors in 30 days." 'Back up your files now. Then check cable and drive.' @('maint-check-drive') } elseif ($f.DiskErrors -ge 1) { New-AmFinding 'Info' "Drives reported $($f.DiskErrors) error(s) in 30 days." 'A few can come from a USB drive that was pulled out. If the number grows, back up your files and check the drive.' @('maint-check-drive') } } }
    @{ Id = 'disk-health'; Area = 'Storage'; Needs = 'Disks'; Test = { param($f) $b = @($f.Disks | Where-Object { $_.Health -and $_.Health -notin 'Healthy', 'Unknown' }); if ($b.Count) { New-AmFinding 'Problem' "The drive $($b[0].Name) reports: $($b[0].Health)." 'Back up your files now and replace the drive.' } } }
    @{ Id = 'system-hdd'; Area = 'Storage'; Needs = 'Disks'; Test = { param($f) if (@($f.Disks | Where-Object { $_.System -and $_.Type -eq 'HDD' }).Count) { New-AmFinding 'Improve' 'Windows is on a hard disk.' 'An SSD speeds up this PC more than every setting together.' } } }
    @{ Id = 'disk-full'; Area = 'Storage'; Needs = 'SystemFree'; Test = { param($f) if ($f.SystemFree.FreeGB -lt 15 -or $f.SystemFree.Percent -lt 8) { New-AmFinding 'Problem' "Only $($f.SystemFree.FreeGB) GB ($($f.SystemFree.Percent)%) free on the Windows drive." 'Updates fail and SSDs get slower when they are nearly full.' @('maint-temp-files', 'maint-component-cleanup', 'maint-do-cache', 'sys-storage-sense') } } }
    @{ Id = 'slow-link'; Area = 'Network'; Needs = 'Nics'; Test = { param($f) $s = @($f.Nics | Where-Object { $_.Wired -and $_.Mbps -gt 0 -and $_.Mbps -le 100 }); if ($s.Count) { New-AmFinding 'Improve' "The wired network runs at only $($s[0].Mbps) Mbit/s." 'Usually a damaged or old cable (4 instead of 8 wires), or an old switch.' } } }
    @{ Id = 'network-errors'; Area = 'Network'; Needs = 'NicErrors'; Test = { param($f) $s = @($f.NicErrors | Where-Object { $_.Errors -ge 100 -and $_.Errors -gt $_.Packets / 10000 }); if ($s.Count) { New-AmFinding 'Improve' "$($s[0].Name) counted $($s[0].Errors) damaged packets since it was connected." 'Try another cable and another port first, then the driver of the manufacturer. No Windows setting repairs this.' } } }
    @{ Id = 'taskbar-pins'; Area = 'Windows'; Needs = 'DeadPins'; Test = { param($f) if (@($f.DeadPins).Count) { New-AmFinding 'Improve' "The taskbar has $(@($f.DeadPins).Count) blank icon(s): $(@($f.DeadPins | ForEach-Object Pin) -join ', ')." 'The program is gone, its pin is still there.' @('fix-taskbar-pins') } } }
    @{ Id = 'boot-slow'; Area = 'Startup'; Needs = 'BootMs'; Test = { param($f) if ($f.BootMs -gt 60000) { New-AmFinding 'Improve' "Starting Windows usually takes $([math]::Round($f.BootMs / 1000)) seconds until everything has settled." 'Switch off startup programs you do not need: Tweaks.ps1 -Mode Startup' } } }
    @{ Id = 'startup-many'; Area = 'Startup'; Needs = 'Startup'; Test = { param($f) $n = @($f.Startup | Where-Object State -eq 'enabled').Count; if ($n -ge 8) { New-AmFinding 'Improve' "$n programs start together with Windows." 'Each one uses memory all day. See them with: Tweaks.ps1 -Mode Startup' @('startup-junk-entries') } } }
    @{ Id = 'uptime'; Area = 'Startup'; Needs = 'UptimeDays'; Test = { param($f) if ($f.UptimeDays -ge 14) { New-AmFinding 'Info' "Windows has been running for $([int]$f.UptimeDays) days." 'Restart to finish updates. With Fast Startup on, "Shut down" does not count as a restart.' } } }
    @{ Id = 'broken-services'; Area = 'Windows'; Needs = 'Services'; Test = { param($f) $b = @($f.Services.Keys | Where-Object { $f.Services[$_] -eq 'disabled' } | Sort-Object); if ($b.Count) { New-AmFinding 'Problem' "Services that Windows needs are disabled: $($b -join ', ')." 'Updates, security or sound cannot work like this. Another tool did it. Amethyst does not change these; undo it in that tool, or repair Windows with "Reset this PC > Keep my files".' } } }
    @{ Id = 'leftovers'; Area = 'Windows'; Needs = 'Repairs'; Test = { param($f)
        $opt = 'fix-page-file', 'fix-adapter-defaults', 'fix-taskbar-pins'   # a different value can be a deliberate choice
        $b = @($f.Repairs.Keys | Where-Object { $f.Repairs[$_] -in 'NotApplied', 'Partial' -and $opt -notcontains $_ } | Sort-Object); if ($b.Count) { New-AmFinding 'Improve' "$($b.Count) setting group(s) differ from the Windows default in a way that has no known benefit." 'Usually left behind by other tweak tools. The repairs put the defaults back, and can be undone.' $b } } }
    @{ Id = 'lost'; Area = 'Windows'; Needs = 'Lost'; Test = { param($f) if (@($f.Lost).Count) { New-AmFinding 'Info' "$(@($f.Lost).Count) tweak(s) you applied are no longer in effect." 'A Windows update or another program changed them back. Apply them again if you still want them.' @($f.Lost) } } }
    @{ Id = 'x3d-plan'; Area = 'Processor'; Needs = 'Cpu'; Test = { param($f) if ($f.Cpu.DualX3D) { New-AmFinding 'Info' "$($f.Cpu.Name) has its extra cache on only one of two chiplets." 'Games run on the right one only with the Balanced plan, Game Mode, an up-to-date chipset driver and Game Bar installed.' @('power-plan-balanced', 'game-mode-on') -Guide 'core-parking' } } }
    @{ Id = 'battery-worn'; Area = 'Hardware'; Needs = 'Battery'; Test = { param($f) if ($f.Battery -lt 70) { New-AmFinding 'Info' "The battery holds $($f.Battery)% of its original charge." 'A worn battery can also make a laptop limit its speed. Details: battery report.' @('maint-battery-report') } } }
    @{ Id = 'no-restore'; Area = 'Windows'; Needs = 'RestorePoint'; Test = { param($f) if (-not $f.RestorePoint) { New-AmFinding 'Improve' 'System protection is off, so there are no restore points.' 'Search for "Create a restore point" in Start and switch protection on for the Windows drive.' } } }
)

function Invoke-AmDiagnosis([hashtable]$Facts) {
    $found = @(); $skipped = @()
    foreach ($r in $script:AmRules) {
        if (@($r.Needs | Where-Object { $null -eq $Facts[$_] }).Count) { $skipped += $r.Id; continue }
        $x = & $r.Test $Facts | Select-Object -First 1
        if ($x) { $x.Id = $r.Id; $x.Area = $r.Area; $found += $x }
    }
    $rank = @{ Problem = 0; Improve = 1; Info = 2 }
    [pscustomobject]@{ Findings = @($found | Sort-Object { $rank[$_.Level] }, Area, Id); NotChecked = $skipped; Checked = $script:AmRules.Count - $skipped.Count }
}
function Write-AmDiagnosis($d) {
    foreach ($x in $d.Findings) {
        Write-Host ''; Write-Host "  [$($x.Level)] $($x.Area): $($x.Text)" -ForegroundColor $(switch ($x.Level) { 'Problem' { 'Yellow' } 'Improve' { 'Cyan' } default { 'Gray' } })
        Write-Host "      $($x.Advice)"; if ($x.Tweaks.Count) { Write-Host "      Tweaks: $($x.Tweaks -join ', ')" }
    }
    Write-Host ''; Write-Host "  $($d.Checked) checks done, $($d.Findings.Count) finding(s).$(if ($d.NotChecked.Count) { " Not checked, no data on this PC: $($d.NotChecked -join ', ')." })"
}
# Tweaks that the findings ask for and that fit this PC. Nothing is applied here.
function Get-AmRecommended($Diagnosis) {
    $seen = @{}
    foreach ($x in $Diagnosis.Findings) { foreach ($id in $x.Tweaks) {
        if ($seen[$id]) { continue }; $seen[$id] = 1; $t = $AmTweaks | Where-Object { $_.Id -eq $id } | Select-Object -First 1
        if (-not $t -or $t.Tier -in 'Retired', 'Experimental' -or (Get-AmSupport $t) -or (Get-AmTweakState $t) -eq 'Applied') { continue }
        [pscustomobject]@{ Id = $id; Name = $t.Name; Risk = Get-AmRisk $t; Because = $x.Text } } }
}
