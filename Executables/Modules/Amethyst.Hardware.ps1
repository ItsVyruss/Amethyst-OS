# Amethyst hardware detection. Read-only. Results are cached for the lifetime of the process.
# CPU layout comes from the documented Windows APIs GetSystemCpuSetInformation and
# GetLogicalProcessorInformationEx, not from a list of CPU names.

function Initialize-AmNative {
    if ('Amethyst.Native' -as [type]) { return }
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Runtime.InteropServices;
namespace Amethyst {
    public class CpuSet { public uint Id; public int Group, Logical, Core, Cache, Efficiency; public bool Parked; }
    public class L3Cache { public long Size; public int Group; public ulong Mask; }
    public static class Native {
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool GetSystemCpuSetInformation(IntPtr info, uint length, out uint returned, IntPtr process, uint flags);
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool GetLogicalProcessorInformationEx(int relation, IntPtr buffer, ref uint length);

        public static CpuSet[] GetCpuSets() {
            uint need; GetSystemCpuSetInformation(IntPtr.Zero, 0, out need, IntPtr.Zero, 0);
            if (need == 0) return new CpuSet[0];
            IntPtr p = Marshal.AllocHGlobal((int)need);
            try {
                if (!GetSystemCpuSetInformation(p, need, out need, IntPtr.Zero, 0)) throw new Win32Exception();
                var list = new List<CpuSet>(); int at = 0;
                while (at < need) {
                    int size = Marshal.ReadInt32(p, at);
                    if (size <= 0) break;
                    if (Marshal.ReadInt32(p, at + 4) == 0) list.Add(new CpuSet {
                        Id = (uint)Marshal.ReadInt32(p, at + 8), Group = Marshal.ReadInt16(p, at + 12), Logical = Marshal.ReadByte(p, at + 14),
                        Core = Marshal.ReadByte(p, at + 15), Cache = Marshal.ReadByte(p, at + 16), Efficiency = Marshal.ReadByte(p, at + 18),
                        Parked = (Marshal.ReadByte(p, at + 19) & 1) != 0 });
                    at += size;
                }
                return list.ToArray();
            } finally { Marshal.FreeHGlobal(p); }
        }
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct DevMode {
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string Device; public ushort Spec, Driver, Size, Extra; public uint Fields;
            public int X, Y; public uint Orientation, FixedOutput; public short Color, Duplex, YRes, TT, Collate;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string Form; public ushort LogPixels; public uint Bits, Width, Height, Flags, Hz;
            public uint A, B, C, D, E, F, G, H; }
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct DisplayDevice { public int cb; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string Name; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string Text; public int State;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string Id; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string Key; }
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplaySettingsW(string device, int mode, ref DevMode dm);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplayDevicesW(string device, uint n, ref DisplayDevice dd, uint flags);
        // "width x height | current Hz | highest Hz at this resolution" for every active screen
        public static string[] GetScreens() {
            var list = new List<string>();
            for (uint i = 0; ; i++) {
                var dd = new DisplayDevice(); dd.cb = Marshal.SizeOf(typeof(DisplayDevice));
                if (!EnumDisplayDevicesW(null, i, ref dd, 0)) break;
                if ((dd.State & 1) == 0) continue;
                var cur = new DevMode(); cur.Size = (ushort)Marshal.SizeOf(typeof(DevMode));
                if (!EnumDisplaySettingsW(dd.Name, -1, ref cur)) continue;
                uint max = cur.Hz; var m = new DevMode(); m.Size = cur.Size;
                for (int k = 0; EnumDisplaySettingsW(dd.Name, k, ref m); k++) if (m.Width == cur.Width && m.Height == cur.Height && m.Hz > max) max = m.Hz;
                list.Add(cur.Width + "x" + cur.Height + "|" + cur.Hz + "|" + max);
            }
            return list.ToArray();
        }
        public static L3Cache[] GetL3() {
            uint need = 0; GetLogicalProcessorInformationEx(2, IntPtr.Zero, ref need);
            if (need == 0) return new L3Cache[0];
            IntPtr p = Marshal.AllocHGlobal((int)need);
            try {
                if (!GetLogicalProcessorInformationEx(2, p, ref need)) throw new Win32Exception();
                var list = new List<L3Cache>(); int at = 0;
                while (at < need) {
                    int size = Marshal.ReadInt32(p, at + 4);
                    if (size <= 0) break;
                    if (Marshal.ReadByte(p, at + 8) == 3) list.Add(new L3Cache { Size = (uint)Marshal.ReadInt32(p, at + 12),
                        Mask = (ulong)Marshal.ReadInt64(p, at + 40), Group = Marshal.ReadInt16(p, at + 48) });
                    at += size;
                }
                return list.ToArray();
            } finally { Marshal.FreeHGlobal(p); }
        }
    }
}
'@
}

function Get-AmGpuVendor([string]$PnpId) {
    if ($PnpId -match 'VEN_10DE') { 'NVIDIA' } elseif ($PnpId -match 'VEN_1002|VEN_1022') { 'AMD' } elseif ($PnpId -match 'VEN_8086') { 'Intel' } else { 'Other' }
}

function Get-AmCpu {
    $c = Get-CimInstance Win32_Processor | Select-Object -First 1
    $name = ([string]$c.Name -replace '\s+', ' ').Trim()
    $vendor = if ($c.Manufacturer -match 'AMD') { 'AMD' } elseif ($c.Manufacturer -match 'Intel') { 'Intel' } else { [string]$c.Manufacturer }
    $sets = @(); $l3 = @()
    try { Initialize-AmNative; $sets = @([Amethyst.Native]::GetCpuSets()); $l3 = @([Amethyst.Native]::GetL3()) } catch { Write-AmLog WARN "CPU layout could not be read: $($_.Exception.Message)" }
    $classes = @($sets | ForEach-Object Efficiency | Sort-Object -Unique)
    $hybrid = $classes.Count -gt 1
    $top = if ($classes.Count) { $classes[-1] } else { 0 }
    $cores = { param($list) @($list | ForEach-Object { "$($_.Group).$($_.Core)" } | Sort-Object -Unique).Count }
    $sizes = @($l3 | ForEach-Object Size | Sort-Object -Unique)
    # One chiplet of these CPUs carries extra L3 cache: the caches have different sizes.
    $dualX3D = $vendor -eq 'AMD' -and $l3.Count -ge 2 -and $sizes.Count -ge 2 -and $sizes[-1] -ge 64MB
    [pscustomobject]@{
        Name = $name; Vendor = $vendor; Cores = [int]$c.NumberOfCores; Logical = [int]$c.NumberOfLogicalProcessors; MaxMHz = [int]$c.MaxClockSpeed
        IsRyzen = $name -match 'Ryzen'; Hybrid = $hybrid
        PCores = $(if ($hybrid) { & $cores ($sets | Where-Object Efficiency -eq $top) } else { [int]$c.NumberOfCores })
        ECores = $(if ($hybrid) { & $cores ($sets | Where-Object Efficiency -ne $top) } else { 0 })
        L3 = $l3; Chiplets = $(if ($vendor -eq 'AMD') { $l3.Count } else { 1 })
        IsX3D = ($vendor -eq 'AMD' -and ($name -match 'X3D' -or $sizes[-1] -ge 64MB)); DualX3D = $dualX3D; Sets = $sets
        Parked = @($sets | Where-Object Parked).Count
    }
}

function Get-AmGpus {
    foreach ($g in Get-CimInstance Win32_VideoController | Where-Object { $_.PNPDeviceID -match '^PCI' }) {
        $vram = $null
        try {
            $drv = (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Enum\$($g.PNPDeviceID)" -ErrorAction Stop).Driver
            $vram = (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Class\$drv" -ErrorAction Stop).'HardwareInformation.qwMemorySize'
        } catch { }
        [pscustomobject]@{ Name = $g.Name; Vendor = Get-AmGpuVendor $g.PNPDeviceID; Driver = $g.DriverVersion; DriverDate = $g.DriverDate
            VramGB = $(if ($vram) { [math]::Round([double]$vram / 1GB, 1) } else { $null }); RefreshHz = $g.CurrentRefreshRate }
    }
}

function Get-AmDisks {
    $sysDisk = $null
    try { $sysDisk = (Get-Partition -DriveLetter $env:SystemDrive[0] -ErrorAction Stop | Get-Disk).Number } catch { }
    foreach ($d in @(Get-PhysicalDisk -ErrorAction SilentlyContinue)) {
        [pscustomobject]@{ Name = $d.FriendlyName; Type = [string]$d.MediaType; Bus = [string]$d.BusType; SizeGB = [int]($d.Size / 1GB)
            Health = [string]$d.HealthStatus; System = ([string]$d.DeviceId -eq [string]$sysDisk) }
    }
}

function Get-AmMemoryModules {
    foreach ($m in @(Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue)) {
        [pscustomobject]@{ Slot = [string]$m.DeviceLocator; SizeGB = [math]::Round($m.Capacity / 1GB); Rated = [int]$m.Speed; Running = [int]$m.ConfiguredClockSpeed; Part = ([string]$m.PartNumber).Trim()
            Type = $(switch ([int]$m.SMBIOSMemoryType) { 24 { 'DDR3' } 26 { 'DDR4' } 30 { 'LPDDR4' } 34 { 'DDR5' } 35 { 'LPDDR5' } default { '' } }) }
    }
}
function Get-AmScreens {
    try { Initialize-AmNative; foreach ($s in [Amethyst.Native]::GetScreens()) { $a = $s -split '\|'; [pscustomobject]@{ Size = $a[0]; Hz = [int]$a[1]; MaxHz = [int]$a[2] } } } catch { }
}

function Get-AmHardware([switch]$Refresh) {
    if ($script:AmHw -and -not $Refresh) { return $script:AmHw }
    $os = Get-CimInstance Win32_OperatingSystem; $cs = Get-CimInstance Win32_ComputerSystem
    $chassis = @((Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue).ChassisTypes)
    $laptop = $script:AmEnv.IsPortable -or @($chassis | Where-Object { $_ -in 8, 9, 10, 11, 14, 30, 31, 32 }).Count -gt 0
    $dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction SilentlyContinue
    $script:AmHw = [pscustomobject]@{
        Windows = "$($os.Caption) $($script:AmEnv.DisplayVersion)"; Edition = $script:AmEnv.Edition; Build = "$($script:AmEnv.Build).$($script:AmEnv.UBR)"
        Model = "$($cs.Manufacturer) $($cs.Model)".Trim(); Laptop = $laptop; VM = $script:AmEnv.IsVM
        RamGB = [math]::Round($cs.TotalPhysicalMemory / 1GB); Cpu = Get-AmCpu; Gpus = @(Get-AmGpus); Disks = @(Get-AmDisks)
        Nics = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue)
        Battery = $script:AmEnv.IsPortable; Memory = @(Get-AmMemoryModules); Screens = @(Get-AmScreens)
        Board = $(try { $b = Get-CimInstance Win32_BaseBoard -ErrorAction Stop; "$($b.Manufacturer) $($b.Product)".Trim() } catch { '' })
        Bios = $(try { $b = Get-CimInstance Win32_BIOS -ErrorAction Stop; [pscustomobject]@{ Version = [string]$b.SMBIOSBIOSVersion; Date = $b.ReleaseDate } } catch { $null })
        Hypervisor = [bool]$cs.HypervisorPresent
        VbsRunning = $(if ($dg) { [int]$dg.VirtualizationBasedSecurityStatus -eq 2 } else { $null })
        SecurityServices = $(if ($dg) { @($dg.SecurityServicesRunning) } else { @() })
    }
    return $script:AmHw
}

# Conditions used by tweaks (When) and profiles. An unknown name is an error, never "yes".
$script:AmConditions = @{
    'desktop'     = @{ Text = 'desktop PCs only';                                Test = { -not (Get-AmHardware).Laptop } }
    'laptop'      = @{ Text = 'laptops only';                                    Test = { (Get-AmHardware).Laptop } }
    'physical'    = @{ Text = 'not in a virtual machine';                        Test = { -not (Get-AmHardware).VM } }
    'gpu'         = @{ Text = 'needs a graphics card with a vendor driver';      Test = { @((Get-AmHardware).Gpus | Where-Object Vendor -in 'NVIDIA', 'AMD', 'Intel').Count -gt 0 } }
    'battery'     = @{ Text = 'needs a battery';                                 Test = { [bool](Get-AmHardware).Battery } }
    'amdcpu'      = @{ Text = 'AMD processors only';                             Test = { (Get-AmHardware).Cpu.Vendor -eq 'AMD' } }
    'intelcpu'    = @{ Text = 'Intel processors only';                           Test = { (Get-AmHardware).Cpu.Vendor -eq 'Intel' } }
    'hdd'         = @{ Text = 'needs a hard disk';                               Test = { @((Get-AmHardware).Disks | Where-Object Type -eq 'HDD').Count -gt 0 } }
    'nvme'        = @{ Text = 'needs an NVMe drive';                             Test = { @((Get-AmHardware).Disks | Where-Object Bus -eq 'NVMe').Count -gt 0 } }
    'nvidia'      = @{ Text = 'NVIDIA graphics only';                            Test = { @((Get-AmHardware).Gpus | Where-Object Vendor -eq 'NVIDIA').Count -gt 0 } }
    'amdgpu'      = @{ Text = 'AMD graphics only';                               Test = { @((Get-AmHardware).Gpus | Where-Object Vendor -eq 'AMD').Count -gt 0 } }
    'hybrid'      = @{ Text = 'CPUs with performance and efficiency cores only'; Test = { (Get-AmHardware).Cpu.Hybrid } }
    'multichiplet'= @{ Text = 'Ryzen CPUs with two or more chiplets only';       Test = { (Get-AmHardware).Cpu.Chiplets -ge 2 } }
    'not-dualx3d' = @{ Text = 'not for Ryzen X3D CPUs with two chiplets, which need core parking'; Test = { -not (Get-AmHardware).Cpu.DualX3D } }
    'lowram'      = @{ Text = 'PCs with 8 GB of memory or less only';            Test = { (Get-AmHardware).RamGB -le 8 } }
    'ethernet'    = @{ Text = 'needs a wired network adapter';                   Test = { @((Get-AmHardware).Nics | Where-Object NdisPhysicalMedium -eq 14).Count -gt 0 } }
    'wifi'        = @{ Text = 'needs a Wi-Fi adapter';                           Test = { @((Get-AmHardware).Nics | Where-Object NdisPhysicalMedium -eq 9).Count -gt 0 } }
    'ssd-only'    = @{ Text = 'only when every drive is an SSD';                 Test = { $d = @((Get-AmHardware).Disks); $d.Count -gt 0 -and @($d | Where-Object Type -ne 'SSD').Count -eq 0 } }
}
function Test-AmCondition([string]$Name) {
    if (-not $script:AmConditions.ContainsKey($Name)) { throw "unknown condition '$Name'" }
    return [bool](& $script:AmConditions[$Name].Test)
}
function Get-AmConditionText([string]$Name) { if ($script:AmConditions.ContainsKey($Name)) { $script:AmConditions[$Name].Text } else { $Name } }

# Flat list for the interface and the diagnostics report.
function Get-AmHardwareReport {
    $h = Get-AmHardware
    $row = { param($a, $b, $c) [pscustomobject]@{ Part = $a; Value = $b; Note = $c } }
    & $row 'Windows' $h.Windows "build $($h.Build), $($h.Edition)"
    & $row 'PC' $h.Model $(if ($h.VM) { 'virtual machine' } elseif ($h.Laptop) { 'laptop' } else { 'desktop' })
    $c = $h.Cpu
    $note = if ($c.Hybrid) { "$($c.PCores) performance + $($c.ECores) efficiency cores: leave thread placement to Windows" }
            elseif ($c.DualX3D) { 'two chiplets, one with 3D V-Cache: needs the Balanced plan, Game Mode and core parking' }
            elseif ($c.IsX3D) { '3D V-Cache on a single cache group: no special scheduling needed' }
            elseif ($c.Chiplets -ge 2) { "$($c.Chiplets) separate L3 cache groups" } else { 'all cores are equal' }
    & $row 'Processor' $c.Name "$($c.Cores) cores, $($c.Logical) threads; $note"
    foreach ($g in $h.Gpus) { & $row 'Graphics' $g.Name "$($g.Vendor), driver $($g.Driver)$(if ($g.VramGB) { ", $($g.VramGB) GB" })" }
    & $row 'Mainboard' $h.Board $(if ($h.Bios) { "BIOS $($h.Bios.Version)$(if ($h.Bios.Date) { ' of ' + ([datetime]$h.Bios.Date).ToString('yyyy-MM-dd') })" })
    foreach ($s in $h.Screens) { & $row 'Screen' $s.Size "$($s.Hz) Hz$(if ($s.MaxHz -gt $s.Hz + 1) { ", can do $($s.MaxHz) Hz" })" }
    foreach ($m in $h.Memory) { & $row 'Memory module' "$($m.SizeGB) GB $($m.Type)" "$($m.Slot), running at $($m.Running) MT/s" }
    & $row 'Memory' "$($h.RamGB) GB" $(if ($h.RamGB -le 8) { 'little memory: fewer startup apps make a real difference' } else { 'enough that unused memory gains nothing' })
    foreach ($d in $h.Disks) { & $row 'Drive' $d.Name "$($d.Type), $($d.Bus), $($d.SizeGB) GB, health: $($d.Health)$(if ($d.System) { ', Windows drive' })" }
    foreach ($n in $h.Nics) { & $row 'Network' $n.InterfaceDescription "$($n.Name), $($n.Status), $($n.LinkSpeed), driver $($n.DriverVersion)" }
    $svc = @{ 1 = 'Credential Guard'; 2 = 'Memory integrity (HVCI)'; 3 = 'System Guard'; 4 = 'SMM protection' }
    $run = @($h.SecurityServices | Where-Object { $_ -and $svc.ContainsKey([int]$_) } | ForEach-Object { $svc[[int]$_] })
    & $row 'Virtualization' $(if ($h.Hypervisor) { 'hypervisor running' } else { 'no hypervisor running' }) "virtualization-based security: $(if ($null -eq $h.VbsRunning) { 'unknown' } elseif ($h.VbsRunning) { 'on' } else { 'off' })$(if ($run) { ' - ' + ($run -join ', ') })"
}
