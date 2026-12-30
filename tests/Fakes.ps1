# Stand-ins for the offline tests. Dot-source this file first; it loads the engine on top of the fakes.
$ErrorActionPreference = 'Stop'
$script:Work = Join-Path ([IO.Path]::GetTempPath()) "amethyst-tests-$PID"
$env:AMETHYST_BACKUP_ROOT = Join-Path $script:Work 'Backup'
[void][IO.Directory]::CreateDirectory($env:AMETHYST_BACKUP_ROOT)
$script:Src = Join-Path (Split-Path -Parent $PSScriptRoot) 'Executables'
$script:Pass = 0; $script:Fail = 0; $script:Calls = New-Object System.Collections.Generic.List[string]

function Test-That([string]$Name, [scriptblock]$Code) {
    try { $r = & $Code | Select-Object -Last 1; if ($r -is [bool] -and -not $r) { throw 'wrong result' }; $script:Pass++; [Console]::WriteLine("ok    $Name") }
    catch { $script:Fail++; [Console]::WriteLine("FAIL  $Name - $($_.Exception.Message) [$(Split-Path -Leaf ([string]$_.InvocationInfo.ScriptName)):$($_.InvocationInfo.ScriptLineNumber)]") }
}
function Assert-Equal($Got, $Want, [string]$What = '') { if ((@($Got) -join '|') -cne (@($Want) -join '|')) { throw "$What expected '$(@($Want) -join '|')', got '$(@($Got) -join '|')'" } }
function Test-Throws([scriptblock]$Code, [string]$Like = '*') { try { $null = & $Code } catch { if ($_.Exception.Message -notlike $Like) { throw "other error: $($_.Exception.Message)" }; return $true }; return $false }
function Complete-Tests { [IO.Directory]::Delete($script:Work, $true); [Console]::WriteLine("$script:Pass passed, $script:Fail failed"); exit [int]($script:Fail -gt 0) }

Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Linq; using Microsoft.Win32;
public class FakeValue { public object Data; public RegistryValueKind Kind; }
public class FakeRoot {
    public string Name; public SortedDictionary<string, SortedDictionary<string, FakeValue>> Keys = new SortedDictionary<string, SortedDictionary<string, FakeValue>>(StringComparer.OrdinalIgnoreCase);
    public string FailOn = ""; public bool IgnoreWrites = false;
    public FakeRoot(string n) { Name = n; }
    static string Norm(string s) { return s.Trim('\\'); }
    public bool Has(string s) { s = Norm(s); return Keys.ContainsKey(s) || Keys.Keys.Any(k => k.StartsWith(s + "\\", StringComparison.OrdinalIgnoreCase)); }
    public FakeKey OpenSubKey(string s, bool w) { s = Norm(s); if (!Has(s)) return null; return new FakeKey(this, s, w); }
    public FakeKey CreateSubKey(string s) { s = Norm(s); if (!Keys.ContainsKey(s)) Keys[s] = new SortedDictionary<string, FakeValue>(StringComparer.OrdinalIgnoreCase); return new FakeKey(this, s, true); }
    public string[] GetSubKeyNames() { return Keys.Keys.Select(k => k.Split('\\')[0]).Distinct(StringComparer.OrdinalIgnoreCase).ToArray(); }
    public void DeleteSubKeyTree(string s, bool t) { s = Norm(s); foreach (var k in Keys.Keys.Where(k => k.Equals(s, StringComparison.OrdinalIgnoreCase) || k.StartsWith(s + "\\", StringComparison.OrdinalIgnoreCase)).ToList()) Keys.Remove(k); }
    public string Dump() { var l = new List<string>(); foreach (var k in Keys) foreach (var v in k.Value) { var a = v.Value.Data as Array; l.Add(Name + "\\" + k.Key + "|" + v.Key + "=" + v.Value.Kind + ":" + (a != null ? string.Join(",", a.Cast<object>()) : Convert.ToString(v.Value.Data))); } return string.Join("\n", l).ToLowerInvariant(); }
}
public class FakeKey {
    FakeRoot r; string s; bool w; public string Name { get { return r.Name + "\\" + s; } }
    public FakeKey(FakeRoot r, string s, bool w) { this.r = r; this.s = s; this.w = w; }
    SortedDictionary<string, FakeValue> D { get { SortedDictionary<string, FakeValue> d; return r.Keys.TryGetValue(s, out d) ? d : new SortedDictionary<string, FakeValue>(); } }
    public object GetValue(string n, object def, RegistryValueOptions o) { FakeValue v; return D.TryGetValue(n ?? "", out v) ? v.Data : def; }
    public RegistryValueKind GetValueKind(string n) { return D[n ?? ""].Kind; }
    public string[] GetValueNames() { return D.Keys.ToArray(); }
    public string[] GetSubKeyNames() { return r.Keys.Keys.Where(k => k.StartsWith(s + "\\", StringComparison.OrdinalIgnoreCase)).Select(k => k.Substring(s.Length + 1).Split('\\')[0]).Distinct(StringComparer.OrdinalIgnoreCase).ToArray(); }
    public void SetValue(string n, object v, RegistryValueKind k) {   // same type rules as the real registry class
        if (!w) throw new UnauthorizedAccessException("key opened read-only");
        if (r.FailOn != "" && string.Equals(n, r.FailOn, StringComparison.OrdinalIgnoreCase)) throw new UnauthorizedAccessException("access denied (test)");
        if (r.IgnoreWrites) return;
        if (k == RegistryValueKind.DWord) v = Convert.ToInt32(v); else if (k == RegistryValueKind.QWord) v = Convert.ToInt64(v);
        else if (k == RegistryValueKind.Binary) { if (!(v is byte[])) throw new ArgumentException("binary needs byte[]"); } else if (k == RegistryValueKind.MultiString) { if (!(v is string[])) throw new ArgumentException("multistring needs string[]"); }
        else { if (v is Array) throw new ArgumentException("string expected"); v = v.ToString(); }
        r.CreateSubKey(s); r.Keys[s][n ?? ""] = new FakeValue { Data = v, Kind = k };
    }
    public void DeleteValue(string n, bool t) { if (!w) throw new UnauthorizedAccessException("key opened read-only"); D.Remove(n ?? ""); }
    public void Close() { }
}
'@

# ---------------------------------------------------------------- the pretend PC -----------------
$script:Bal = '381b4222-f694-41f0-9685-ff5bb260df2e'; $script:High = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
function New-FakePC {
    $script:FHKLM = New-Object FakeRoot 'HKEY_LOCAL_MACHINE'; $script:FHKCU = New-Object FakeRoot 'HKEY_CURRENT_USER'; $script:FHKU = New-Object FakeRoot 'HKEY_USERS'
    $k = $script:FHKLM.CreateSubKey('SOFTWARE\Microsoft\Windows NT\CurrentVersion')
    foreach ($x in @('CurrentBuildNumber', '26200', 'String'), @('UBR', 7000, 'DWord'), @('DisplayVersion', '25H2', 'String'), @('EditionID', 'Professional', 'String'), @('ProductName', 'Windows 11 Pro', 'String')) { $k.SetValue($x[0], $x[1], $x[2]) }
    $script:PC = @{
        Plan = $script:Bal; Power = @{}; Tcp = @{ AutoTuningLevelLocal = 'Normal'; EcnCapability = 'Default'; Timestamps = 'Allowed'; CongestionProvider = 'BBR2' }
        Rss = 'Enabled'; Rsc = 'Enabled'; Boot = [ordered]@{ useplatformclock = 'yes'; numproc = '4' }; Features = @{ 'SMB1Protocol' = 'Enabled'; 'WorkFolders-Client' = 'Enabled'; 'Printing-XPSServices-Features' = 'Enabled'; 'Windows-Defender-Default-Definitions' = 'Disabled' }
        Tasks = @{}; MMAgent = @{ MemoryCompression = $false }; Reserved = 'Enabled'
        DevPower = @([pscustomobject]@{ InstanceName = 'USB\ROOT_HUB30\4&1_0'; Enable = $true }, [pscustomobject]@{ InstanceName = 'USB\VID_046D&PID_C08B\5&1_0'; Enable = $true })
        NicProps = @{ '*EEE' = '1'; '*InterruptModeration' = '1'; '*FlowControl' = '3'; '*RSS' = '0'; 'EnableGreenEthernet' = '1'; '*LsoV2IPv4' = '0'; '*LsoV2IPv6' = '0'; '*TCPChecksumOffloadIPv4' = '0' }; NicPower = 'Enabled'
    }
    foreach ($s in 'Spooler', 'SysMain', 'wuauserv', 'BITS', 'CryptSvc', 'Winmgmt', 'EventLog', 'Schedule', 'Audiosrv', 'Dhcp', 'Dnscache', 'WinDefend', 'mpssvc') { $script:FHKLM.CreateSubKey("SYSTEM\CurrentControlSet\Services\$s").SetValue('Start', 2, 'DWord') }
    foreach ($s in 'DiagTrack', 'RemoteRegistry', 'WSearch', 'MapsBroker', 'Fax', 'DusmSvc') { $script:FHKLM.CreateSubKey("SYSTEM\CurrentControlSet\Services\$s").SetValue('Start', 2, 'DWord') }
    $script:FHKLM.CreateSubKey('SYSTEM\CurrentControlSet\Services\SysMain').SetValue('Start', 4, 'DWord')
    $script:AmNicCache = @{}; $script:AmFeatureCache = $null; $script:AmDevPowerCache = $null
}
function Get-Dump { (($script:FHKLM.Dump(), $script:FHKCU.Dump(), ($script:PC | ConvertTo-Json -Depth 5)) -join "`n" -split '\r?\n' | ForEach-Object { $_.TrimEnd(',') } | Sort-Object) -join "`n" }

# ---------------------------------------------------------------- commands ----------------------
function Split-FakeReg([string]$p) { if ($p -match '^(Registry::)?(HKLM|HKEY_LOCAL_MACHINE):?\\(.+)$') { , @($script:FHKLM, $Matches[3]) } elseif ($p -match '^(Registry::)?(HKCU|HKEY_CURRENT_USER):?\\(.+)$') { , @($script:FHKCU, $Matches[3]) } }
function Test-Path { param([Parameter(Position = 0)][string]$Path, [string]$LiteralPath, $PathType = 'Any') $p = "$Path$LiteralPath"; $r = Split-FakeReg $p; if ($r) { return $r[0].Has($r[1]) }; if (-not $p) { return $false }; Microsoft.PowerShell.Management\Test-Path -LiteralPath $p -PathType $PathType }
function Get-ItemProperty { param([Parameter(Position = 0)][string]$Path, [string]$LiteralPath, [string]$Name) $p = "$Path$LiteralPath"; $r = Split-FakeReg $p; if (-not $r) { throw "offline test: Get-ItemProperty '$p'" }
    $k = $r[0].OpenSubKey($r[1], $false); if (-not $k) { if ($PSBoundParameters.ErrorAction -eq 'SilentlyContinue') { return }; throw "key '$p' does not exist" }
    $o = [ordered]@{}; foreach ($n in $k.GetValueNames()) { $o[$(if ($n) { $n } else { '(default)' })] = $k.GetValue($n, $null, 'None') }; [pscustomobject]$o }
function Set-ItemProperty { param([string]$LiteralPath, [string]$Name, $Value, $Type, $ErrorAction) $r = Split-FakeReg $LiteralPath; if (-not $r) { throw "offline test: Set-ItemProperty '$LiteralPath'" }; $r[0].CreateSubKey($r[1]).SetValue($Name, $Value, $Type) }
function sc.exe { $script:Calls.Add("sc $args"); $global:LASTEXITCODE = 0; if ($args[0] -ne 'config') { throw "offline test: sc.exe $args" }
    $sub = "SYSTEM\CurrentControlSet\Services\$($args[1])"; if (-not $script:FHKLM.Has($sub)) { $global:LASTEXITCODE = 1060; return }
    $k = $script:FHKLM.CreateSubKey($sub); $k.SetValue('Start', @{ 'auto' = 2; 'delayed-auto' = 2; 'demand' = 3; 'disabled' = 4 }[$args[3]], 'DWord'); if ($args[3] -eq 'delayed-auto') { $k.SetValue('DelayedAutostart', 1, 'DWord') } else { $k.DeleteValue('DelayedAutostart', $false) } }
function powercfg.exe { $global:LASTEXITCODE = 0
    switch ($args[0]) {
        '/getactivescheme' { "Power Scheme GUID: $($script:PC.Plan)  (x)" }
        '/list' { "GUID: $script:Bal (Balanced)"; "GUID: $script:High (High performance)" }
        '/setactive' { $script:Calls.Add("powercfg $args"); $script:PC.Plan = [string]$args[1] }
        '/qh' { $k = "$($args[1])|$($args[2])|$($args[3])"; '    Minimum: 0x00000000'; "    AC: 0x{0:x8}" -f [int]$(if ($script:PC.Power.ContainsKey("$k|ac")) { $script:PC.Power["$k|ac"] } else { 7 }); "    DC: 0x{0:x8}" -f [int]$(if ($script:PC.Power.ContainsKey("$k|dc")) { $script:PC.Power["$k|dc"] } else { 8 }) }
        { $_ -in '/setacvalueindex', '/setdcvalueindex' } { $script:Calls.Add("powercfg $args"); $m = $_.Substring(4, 2); $k = "$($args[1])|$($args[2])|$($args[3])|$m"; $d = @{ ac = '7'; dc = '8' }[$m]; if ([string]$args[4] -eq $d) { $script:PC.Power.Remove($k) } else { $script:PC.Power[$k] = [string]$args[4] } }
        default { throw "offline test: powercfg.exe $args" }
    } }
function netsh.exe { $global:LASTEXITCODE = 0; $script:Calls.Add("netsh $args"); $n, $v = $args[-1] -split '='; $p = @{ autotuninglevel = 'AutoTuningLevelLocal'; ecncapability = 'EcnCapability'; timestamps = 'Timestamps'; congestionprovider = 'CongestionProvider' }[$n]; if (-not $p) { throw "offline test: netsh $args" }; $script:PC.Tcp[$p] = $v }
function bcdedit.exe { $global:LASTEXITCODE = 0
    switch ($args[0]) { '/enum' { 'identifier              {current}'; foreach ($k in $script:PC.Boot.Keys) { '{0,-24}{1}' -f $k, $script:PC.Boot[$k] } } '/deletevalue' { $script:PC.Boot.Remove($args[2]) } '/set' { $script:PC.Boot[$args[2]] = $args[3] } default { throw "offline test: bcdedit $args" } } }
function fsutil.exe { $global:LASTEXITCODE = 0; if ("$args" -notmatch 'query') { throw "offline test: fsutil $args" }; 'NTFS DisableDeleteNotify = 0'; 'Repair status: 0' }
function Get-NetTCPSetting { [pscustomobject]$script:PC.Tcp }
function Get-NetOffloadGlobalSetting { [pscustomobject]@{ ReceiveSideScaling = $script:PC.Rss; ReceiveSegmentCoalescing = $script:PC.Rsc } }
function Set-NetOffloadGlobalSetting { param($ReceiveSideScaling, $ReceiveSegmentCoalescing, $ErrorAction) if ($ReceiveSideScaling) { $script:PC.Rss = $ReceiveSideScaling }; if ($ReceiveSegmentCoalescing) { $script:PC.Rsc = $ReceiveSegmentCoalescing } }
$script:Nic = [pscustomobject]@{ Name = 'Ethernet'; InterfaceGuid = '{11111111-2222-3333-4444-555555555555}'; InterfaceDescription = 'Test 2.5GbE'; NdisPhysicalMedium = 14; Status = 'Up'; ReceiveLinkSpeed = 1000000000; DriverVersion = '1'; DriverDate = '2026-01-01'; LinkSpeed = '1 Gbps' }
$script:Wlan = [pscustomobject]@{ Name = 'Wi-Fi'; InterfaceGuid = '{11111111-2222-3333-4444-666666666666}'; InterfaceDescription = 'Test Wi-Fi 6'; NdisPhysicalMedium = 9; Status = 'Up'; ReceiveLinkSpeed = 1000000000; DriverVersion = '1'; DriverDate = '2026-01-01'; LinkSpeed = '1 Gbps' }
function Get-NetAdapter { $script:Nic; $script:Wlan }
function Get-NetAdapterAdvancedProperty { param($Name, [switch]$AllProperties, $ErrorAction) if ($Name -ne 'Ethernet') { return }; foreach ($k in $script:PC.NicProps.Keys) { [pscustomobject]@{ RegistryKeyword = $k; RegistryValue = @($script:PC.NicProps[$k]); ValidRegistryValues = @('0', '1', '2', '3'); DefaultRegistryValue = $(if ($k -like '*FlowControl') { '0' } else { '1' }) } } }
function Set-NetAdapterAdvancedProperty { param([Parameter(ValueFromPipeline)]$InputObject, $RegistryValue, [switch]$NoRestart) process { $script:PC.NicProps[$InputObject.RegistryKeyword] = [string]$RegistryValue } }
function Get-NetAdapterPowerManagement { [pscustomobject]@{ AllowComputerToTurnOffDevice = $script:PC.NicPower } }
function Set-NetAdapterPowerManagement { param([Parameter(ValueFromPipeline)]$InputObject, [switch]$NoRestart) process { $script:PC.NicPower = $InputObject.AllowComputerToTurnOffDevice } }
function Get-ScheduledTask { param($TaskPath, $TaskName, $ErrorAction) foreach ($k in $script:PC.Tasks.Keys) { $i = $k.LastIndexOf('\'); $p = $k.Substring(0, $i + 1); $n = $k.Substring($i + 1); if ((-not $TaskPath -or $p -like $TaskPath) -and (-not $TaskName -or $n -like $TaskName)) { [pscustomobject]@{ TaskPath = $p; TaskName = $n; State = $script:PC.Tasks[$k] } } } }
function Enable-ScheduledTask { param($TaskPath, $TaskName, $ErrorAction) $script:PC.Tasks["$TaskPath$TaskName"] = 'Ready' }
function Disable-ScheduledTask { param($TaskPath, $TaskName, $ErrorAction) $script:PC.Tasks["$TaskPath$TaskName"] = 'Disabled' }
function Get-WindowsOptionalFeature { foreach ($k in $script:PC.Features.Keys) { [pscustomobject]@{ FeatureName = $k; State = $script:PC.Features[$k] } } }
function Enable-WindowsOptionalFeature { param([switch]$Online, $FeatureName, [switch]$All, [switch]$NoRestart, $WarningAction, $ErrorAction) $script:PC.Features[$FeatureName] = 'Enabled' }
function Disable-WindowsOptionalFeature { param([switch]$Online, $FeatureName, [switch]$NoRestart, $WarningAction, $ErrorAction) $script:PC.Features[$FeatureName] = 'Disabled' }
function Get-MMAgent { [pscustomobject]$script:PC.MMAgent }
function Enable-MMAgent { param([switch]$MemoryCompression, $ErrorAction) $script:PC.MMAgent.MemoryCompression = $true }
function Disable-MMAgent { param([switch]$MemoryCompression, $ErrorAction) $script:PC.MMAgent.MemoryCompression = $false }
function Get-WindowsReservedStorageState { [pscustomobject]@{ ReservedStorageState = $script:PC.Reserved } }
function Set-WindowsReservedStorageState { param($State, $ErrorAction) $script:PC.Reserved = $State }
function Get-CimInstance { param($ClassName, $Namespace, $Filter, $ErrorAction) if ("$ClassName" -eq 'MSPower_DeviceEnable') { $script:PC.DevPower } }
function Set-CimInstance { param($InputObject, $Property, $ErrorAction) $InputObject.Enable = $Property.Enable }
function Get-AppxPackage { foreach ($n in 'A', 'B', 'C', 'D', 'Good') { [pscustomobject]@{ PackageFamilyName = "${n}_abcdefgh12345" } } }
function Get-NetAdapterStatistics { param([Parameter(ValueFromPipeline)]$InputObject, $ErrorAction) process { [pscustomobject]@{ ReceivedUnicastPackets = 1000; SentUnicastPackets = 1000; ReceivedPacketErrors = 0; OutboundPacketErrors = 0 } } }
function Get-PnpDevice { }
function Get-WinEvent { throw 'offline test: no event log' }
# Everything else that could change a PC stops the test. Files may only be touched below the test folder.
foreach ($c in 'reg.exe', 'icacls.exe', 'dism.exe', 'sfc.exe', 'chkdsk.exe', 'defrag.exe', 'w32tm.exe', 'Stop-Process', 'Stop-Service', 'Start-Service', 'Set-Service', 'Clear-DnsClientCache', 'Delete-DeliveryOptimizationCache', 'Restart-Computer', 'Stop-Computer', 'Checkpoint-Computer', 'Invoke-CimMethod', 'New-ItemProperty', 'Remove-ItemProperty', 'schtasks.exe', 'Remove-AppxPackage', 'Start-Process', 'taskkill.exe') { Set-Item "function:$c" ([scriptblock]::Create("throw 'offline test: $c was called'")) }
foreach ($c in 'Remove-Item', 'Move-Item', 'New-Item', 'Copy-Item', 'Set-Content') {
    Set-Item "function:$c" ([scriptblock]::Create("
        `$t = @(`$args | Where-Object { `$_ -is [string] -and `$_ -match '^[A-Za-z]:\\\\' }) + @(`$args | Where-Object { `$_ -is [array] } | ForEach-Object { `$_ })
        if ('$c' -eq 'Copy-Item') { `$t = @(`$t | Select-Object -Last 1) }
        foreach (`$p in `$t) { if (-not ([IO.Path]::GetFullPath(`$p)).StartsWith(`$script:Work, 'OrdinalIgnoreCase')) { throw ""offline test: $c outside the test folder: `$p"" } }
        if (@(`$MyInvocation.ExpectingInput)) { `$input | Microsoft.PowerShell.Management\$c @args } else { Microsoft.PowerShell.Management\$c @args }"))
}

New-FakePC
. (Join-Path $script:Src 'Common.ps1')
$script:AmComponent = 'Test'
function Write-Host { $script:Screen += "$args`n" }   # quiet, and readable for the tests
$script:RealProgramFiles = $env:ProgramFiles
$env:TEMP = $script:Work; $env:APPDATA = Join-Path $script:Work 'AppData'; $env:ProgramFiles = Join-Path $script:Work 'PF'; $env:ProgramData = Join-Path $script:Work 'PD'
[void][IO.Directory]::CreateDirectory($env:APPDATA)
. (Join-Path $script:Src 'Modules\Amethyst.Load.ps1')
function Get-AmRoot([string]$Hive) { switch ($Hive) { 'HKLM' { $script:FHKLM } 'HKCU' { $script:FHKCU } 'HKU' { $script:FHKU } default { throw "unknown hive '$Hive'" } } }
function Write-AmLog { param([Parameter(Mandatory)][ValidateSet('APPLIED', 'ALREADY', 'SKIPPED', 'FAILED', 'INFO', 'WARN')][string]$Result, [Parameter(Mandatory)][string]$Message) if ($script:AmCounts.ContainsKey($Result)) { $script:AmCounts[$Result]++ }; $script:LastLog = "$Result $Message" }

function Get-Am7Zip { $z = Join-Path $script:RealProgramFiles '7-Zip\7z.exe'; if ([IO.File]::Exists($z)) { $z } }   # only packs and reads files in the test folder
# Pretend WinRust: "installs" by making empty files in the pretend Program Files.
function Reset-FakeWinRust { $script:WR = @{ Calls = @(); Blocked = @(); Stuck = @(); Extra = @(); Offline = $false; Latest = 'v0.9.1'; CutPower = $false }; foreach ($d in $env:ProgramFiles, $env:ProgramData) { if ([IO.Directory]::Exists($d)) { [IO.Directory]::Delete($d, $true) } }; [IO.Directory]::GetFiles($env:APPDATA, 'topbar-*') | ForEach-Object { [IO.File]::Delete($_) } }
function Set-FakePart([string]$Name, [bool]$There) { $f = Join-Path $env:ProgramFiles ((Get-AmWinRustConfig).components | Where-Object { $_.name -eq $Name }).file; if ($There) { [void][IO.Directory]::CreateDirectory((Split-Path $f)); [IO.File]::WriteAllText($f, '') } elseif ([IO.File]::Exists($f)) { [IO.File]::Delete($f) } }
function Set-FakeWinRust([string]$Version) { $h = Get-AmWinRustHome; [void][IO.Directory]::CreateDirectory((Split-Path $h)); [void][IO.Directory]::CreateDirectory("$env:ProgramData\WinRust"); [IO.File]::WriteAllText($h, ''); [IO.File]::WriteAllText((Join-Path (Split-Path $h) 'version.txt'), $Version) }
function Get-AmWinRustFile($Config) { $script:WR.Calls += 'download'; if ($script:WR.Offline) { throw 'WinRust could not be downloaded' }; $f = Join-Path $script:Work 'dl.exe'; [IO.File]::WriteAllText($f, ''); $f }
function Get-AmWinRustLatest { $script:WR.Latest }
function Invoke-AmWinRust([string]$Exe, [string]$Arguments, [int]$Minutes) {
    if (-not [IO.File]::Exists($Exe)) { throw "no such program: $Exe" }
    $script:WR.Calls += $Arguments; $a = @($Arguments -split ' '); $n = @($a | Select-Object -Skip 1 | Where-Object { $_ -notlike '--*' }); $text = ''; $code = 0
    switch ($a[0]) {
        'install' { if ($a -contains '--dry-run') { $text = @{ components = @(@($n + $script:WR.Extra) | ForEach-Object { @{ name = $_ } }) } | ConvertTo-Json -Depth 4 } else { if ($Exe -ne (Get-AmWinRustHome)) { Set-FakeWinRust 'v0.9.1' }; foreach ($x in $n) { if ($script:WR.Blocked -contains $x) { $code = 1; $text = "$x failed" } else { Set-FakePart $x $true }; if ($script:WR.CutPower) { throw 'power cut' } } } }
        'uninstall' { foreach ($x in $n) { if ($script:WR.Stuck -notcontains $x) { Set-FakePart $x $false } } }
        'rollback' { foreach ($x in (Get-AmWinRustConfig).components) { if ($script:WR.Stuck -notcontains $x.name) { Set-FakePart $x.name $false } }; [IO.File]::Delete((Get-AmWinRustHome)) }
        'update' { Set-FakeWinRust 'v0.9.1' }
        'autoupdate' { if ($a[1] -eq 'approved' -and $script:WR.Blocked -notcontains 'update') { Set-FakeWinRust $a[2] } }
    }
    [pscustomobject]@{ Code = $code; Text = $text }
}
Reset-FakeWinRust
function Set-FakeHardware([ValidateSet('Desktop', 'Laptop')][string]$Kind) {
    $d = $Kind -eq 'Desktop'
    $script:AmEnv = [pscustomobject]@{ Build = 26200; UBR = 7000; DisplayVersion = '25H2'; Edition = 'Professional'; ProductName = 'Windows 11 Pro'; IsPortable = -not $d; IsVM = $false; User = 'test' }
    $script:AmHw = [pscustomobject]@{ Windows = 'Windows 11 Pro'; Edition = 'Professional'; Build = '26200.7000'; Model = 'Test PC'; Laptop = -not $d; VM = $false; RamGB = $(if ($d) { 32 } else { 8 })
        Cpu = [pscustomobject]@{ Name = $(if ($d) { 'AMD Ryzen 9 9900X' } else { 'Intel Core Ultra 7' }); Vendor = $(if ($d) { 'AMD' } else { 'Intel' }); Cores = 12; Logical = 24; MaxMHz = 4400; IsRyzen = $d; Hybrid = -not $d; PCores = 6; ECores = 8; L3 = @(); Chiplets = $(if ($d) { 2 } else { 1 }); IsX3D = $false; DualX3D = $false; Sets = @(); Parked = 0 }
        Gpus = @([pscustomobject]@{ Name = 'Test GPU'; Vendor = $(if ($d) { 'NVIDIA' } else { 'Intel' }); Driver = '1'; DriverDate = (Get-Date).AddDays(-10); VramGB = 12; RefreshHz = 60 })
        Disks = @([pscustomobject]@{ Name = 'SSD'; Type = 'SSD'; Bus = 'NVMe'; SizeGB = 1000; Health = 'Healthy'; System = $true }; if (-not $d) { [pscustomobject]@{ Name = 'HDD'; Type = 'HDD'; Bus = 'SATA'; SizeGB = 1000; Health = 'Healthy'; System = $false } })
        Nics = @($script:Nic, $script:Wlan); Battery = -not $d; Memory = @(1, 2 | ForEach-Object { [pscustomobject]@{ Slot = "DIMM $_"; SizeGB = 16; Rated = 6000; Running = 6000; Part = 'x'; Type = 'DDR5' } }); Screens = @([pscustomobject]@{ Size = '2560x1440'; Hz = 165; MaxHz = 165 })
        Board = 'Test'; Bios = $null; Hypervisor = $true; VbsRunning = $true; SecurityServices = @(2) }
}
Set-FakeHardware Desktop
function Reset-Test { New-FakePC; $script:AmOrig = @{}; $script:AmSetOrig = @{}; $script:AmWriters = $null; Reset-AmCounts; $script:Screen = ''; foreach ($f in $script:AmJournalFile, $script:AmOrigFile, $script:AmSetOrigFile) { if ([IO.File]::Exists($f)) { [IO.File]::Delete($f) } } }
