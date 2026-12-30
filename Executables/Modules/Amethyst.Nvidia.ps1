# Amethyst NVIDIA profiles: reads a .nip file (exported by NVIDIA Profile Inspector) and says what is in it, so that you
# know what a file from the Internet would change before you import it. It never changes a driver setting.
#
# Importing stays a job for NVIDIA Profile Inspector itself: Amethyst does not ship it, and driver settings that NVIDIA
# does not document have unknown effects. Names and numbers below are from NVIDIA's public header NvApiDriverSettings.h
# (https://github.com/NVIDIA/nvapi). It has more settings than this list of the common ones.
$script:AmNvidiaSettings = @{
    0x00A879CF = 'Vertical Sync'
    0x1057EB71 = 'Power management mode'
    0x007BA09E = 'Maximum pre-rendered frames'
    0x10835002 = 'Frame Rate Limiter'
    0x101E61A9 = 'Anisotropic filtering setting'
    0x10D2BB16 = 'Anisotropic filtering mode'
    0x00CE2691 = 'Texture filtering - Quality'
    0x00198FFF = 'Shader Cache'
    0x00AC8497 = 'Shader disk cache maximum size'
    0x1194F158 = 'Enable G-SYNC globally'
    0x10A879CF = 'G-SYNC'
    0x20C1221E = 'Threaded optimization'
    0x107EFC5B = 'Antialiasing - Mode'
    0x10D773D2 = 'Antialiasing - Setting'
    0x1074C972 = 'Enable FXAA'
    0x0064B541 = 'Preferred refresh rate'
    0x00667329 = 'Ambient Occlusion'
    0x101AE763 = 'Flag to control smooth AFR behavior'
    0x10F9DC81 = 'Enable application for Optimus'
    0x00E73211 = 'Texture filtering - Anisotropic sample optimization'
    0x0084CD70 = 'Texture filtering - Anisotropic filter optimization'
    0x002ECAF2 = 'Texture filtering - Trilinear optimization'
    0x00738E8F = 'Texture filtering - LOD Bias'
}
function Read-AmNip([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "'$Path' does not exist" }
    if ($Path -notlike '*.nip') { throw 'choose a .nip file' }
    $f = Get-Item -LiteralPath $Path -Force; if ($f.Length -gt 5MB) { throw 'the file is too large to be a profile' }
    $o = New-Object Xml.XmlReaderSettings; $o.DtdProcessing = 'Prohibit'; $o.XmlResolver = $null   # no references to other files or servers
    $x = New-Object Xml.XmlDocument; $x.XmlResolver = $null; $r = $null; $s = $null
    try { $s = [IO.File]::OpenRead($f.FullName); $r = [Xml.XmlReader]::Create($s, $o); $x.Load($r) } catch { throw "the file is damaged or not a profile: $($_.Exception.GetBaseException().Message)" } finally { if ($r) { $r.Close() }; if ($s) { $s.Close() } }
    if ($x.DocumentElement.LocalName -ne 'ArrayOfProfile') { throw 'the file is not a profile of NVIDIA Profile Inspector' }
    $clean = { param($t) $t = ([string]$t -replace '[\x00-\x1f\x7f]', ' ').Trim(); $t.Substring(0, [math]::Min(80, $t.Length)) }   # shown on the screen
    foreach ($p in $x.DocumentElement.SelectNodes("*[local-name()='Profile']")) {
        $name = & $clean $p.SelectSingleNode("*[local-name()='ProfileName']").InnerText
        $exe = @($p.SelectNodes("*[local-name()='Executeables' or local-name()='Executables']/*") | ForEach-Object { & $clean $_.InnerText }) -join ', '
        foreach ($s in $p.SelectNodes("*[local-name()='Settings']/*")) {
            $id = [string]$s.SelectSingleNode("*[local-name()='SettingID']").InnerText; $n = [uint32]0
            $ok = if ($id -match '^0x([0-9a-fA-F]{1,8})$') { $n = [Convert]::ToUInt32($Matches[1], 16); $true } else { [uint32]::TryParse($id, [ref]$n) }
            $known = if ($ok -and $n -le [int]::MaxValue) { $script:AmNvidiaSettings[[int]$n] }   # the numbers in the list all fit into an int
            [pscustomobject]@{ Profile = $name; Programs = $exe; Id = $(if ($ok) { '0x{0:X8}' -f $n } else { 'invalid' }); Setting = $(if ($known) { $known } else { "$(& $clean $s.SelectSingleNode("*[local-name()='SettingNameInfo']").InnerText) (not in Amethyst's list)".Trim() }); Value = (& $clean $s.SelectSingleNode("*[local-name()='SettingValue']").InnerText); Known = [bool]$known; Valid = $ok }
        }
    }
}
function Write-AmNip([string]$Path) {
    $l = @(Read-AmNip $Path); if (-not $l.Count) { Write-Host '  The file contains no settings.'; return }
    foreach ($g in $l | Group-Object Profile) { Write-AmTitle "$($g.Name)$(if ($g.Group[0].Programs) { ": $($g.Group[0].Programs)" })"; $g.Group | Format-Table Id, Setting, Value -AutoSize | Out-String -Width 200 | Write-Host }
    $u = @($l | Where-Object { -not $_.Known }).Count; $b = @($l | Where-Object { -not $_.Valid }).Count
    if ($b) { Write-Host "  $b setting(s) have an invalid number. Do not import this file." -ForegroundColor Red }
    if ($u) { Write-Host "  $u of $($l.Count) setting(s) are not in Amethyst's list of documented ones. Their effect is unknown to Amethyst; leave them out unless you know why you want them." -ForegroundColor Yellow }
    if (@($l | Where-Object Profile -in 'Base Profile', '_GLOBAL_DRIVER_PROFILE').Count) { Write-Host '  It changes the global profile, so every program is affected, not only one game.' -ForegroundColor Yellow }
    if (-not @((Get-AmHardware).Gpus | Where-Object Vendor -eq 'NVIDIA').Count) { Write-Host '  This PC has no NVIDIA graphics card. The file has no use here.' -ForegroundColor Yellow }
    Write-Host '  Nothing was changed. Before you import it, export your own profiles in NVIDIA Profile Inspector: that is the way back.'
}
