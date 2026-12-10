<#
    Amethyst power plan (v1.0.7), standalone.
    Same settings as Executables\pow.bat in the playbook:
      - creates the "Amethyst" plan (GUID 11111111-1111-1111-1111-111111111111) from High performance,
        or from Balanced on PCs that have no High performance plan; reuses it if it already exists
      - plugged in (AC) only: highest CPU clocks (100% min/max state, boost Aggressive, boost policy
        100%, EPP 0), no core parking, USB selective suspend / PCIe ASPM off, never sleep, disk and
        display never turn off, wake timers off. Battery (DC) settings stay at Windows defaults.
      - makes the plan active. Built-in plans are not deleted or changed.
    Undo: powercfg /setactive SCHEME_BALANCED   then   powercfg /delete 11111111-1111-1111-1111-111111111111
    Run in an elevated PowerShell:  powershell -ExecutionPolicy Bypass -File .\Apply-AmethystPowerPlan.ps1
#>
#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'

$Plan     = '11111111-1111-1111-1111-111111111111'
$HighPerf = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
$Balanced = '381b4222-f694-41f0-9685-ff5bb260df2e'

# --- create or reuse the plan ----------------------------------------------------------------
$existing = (powercfg.exe /list) -match $Plan
if (-not $existing) {
    powercfg.exe /duplicatescheme $HighPerf $Plan *> $null
    if ($LASTEXITCODE -ne 0) {
        Write-Host 'High performance plan not available, basing the plan on Balanced.'
        powercfg.exe /duplicatescheme $Balanced $Plan *> $null
        if ($LASTEXITCODE -ne 0) { Write-Host '[FAILED] Could not create the Amethyst power plan.' -ForegroundColor Red; exit 1 }
    }
    powercfg.exe /changename $Plan 'Amethyst' 'Amethyst performance plan (plugged in)' *> $null
    Write-Host '[CREATED] Amethyst power plan'
} else {
    Write-Host '[EXISTS] Amethyst power plan, updating its settings'
}

# --- AC settings: subgroup, setting, value -----------------------------------------------------
$settings = @(
    # Processor: fast ramp-up, no core parking, 100% minimum / maximum state
    @('SUB_PROCESSOR', 'PERFINCPOL', 2),
    @('SUB_PROCESSOR', 'PERFDECPOL', 1),
    @('SUB_PROCESSOR', 'PERFINCTHRESHOLD', 10),
    @('SUB_PROCESSOR', 'CPMINCORES', 100),
    @('SUB_PROCESSOR', 'PROCTHROTTLEMIN', 100),
    @('SUB_PROCESSOR', 'PROCTHROTTLEMAX', 100),
    # Highest clocks: boost Aggressive, boost policy 100%, EPP 0 for P-cores and E-cores
    @('SUB_PROCESSOR', 'PERFBOOSTMODE', 2),
    @('SUB_PROCESSOR', 'PERFBOOSTPOL', 100),
    @('SUB_PROCESSOR', 'PERFEPP', 0),
    @('SUB_PROCESSOR', 'PERFEPP1', 0),
    # USB selective suspend off, hub selective suspend timeout
    @('2a737441-1930-4402-8d77-b2bebba308a3', '48e6b7a6-50f5-4782-a5d4-53bb8f07e226', 0),
    @('2a737441-1930-4402-8d77-b2bebba308a3', '0853a681-27c8-4100-a2fd-82013e970683', 50),
    @('2a737441-1930-4402-8d77-b2bebba308a3', 'd4e98f31-5ffe-4ce1-be31-1b38b384c009', 0),
    # Display never turns off on AC
    @('SUB_VIDEO', 'VIDEOIDLE', 0),
    # Remaining settings from the original Amethyst plan
    @('fea3413e-7e05-4911-9a71-700331f1c294', '0e796bdb-100d-47d6-a2d5-f7d2daa51f51', 0),
    @('0012ee47-9041-4b5d-9b77-535fba8b1442', '6738e2c4-e8a5-4a42-b16a-e040e769756e', 1200),
    @('0012ee47-9041-4b5d-9b77-535fba8b1442', 'd3d55efd-c1ff-424e-9dc3-441be7833010', 2000),
    @('0012ee47-9041-4b5d-9b77-535fba8b1442', 'd639518a-e56d-4345-8af2-b9f32fb26109', 200),
    @('0012ee47-9041-4b5d-9b77-535fba8b1442', 'fc7372b6-ab2d-43ee-8797-15e9841f2cca', 0),
    @('0d7dbae2-4294-402a-ba8e-26777e8488cd', '309dce9b-bef4-4119-9921-a851fb12f0f4', 1),
    @('238c9fa8-0aad-41ed-83f4-97be242c8f20', '7bc4a2f9-d8fc-4469-b07b-33eb785aaca0', 120),
    @('2e601130-5351-4d9d-8e04-252966bad054', '3166bc41-7e98-4e03-b34e-ec0f5f2b218e', 4294967295),
    @('48672f38-7a9a-4bb2-8bf8-3d85be19de4e', '73cde64d-d720-4bb2-a860-c755afe77ef2', 50),
    @('48672f38-7a9a-4bb2-8bf8-3d85be19de4e', 'd6ba4903-386f-4c2c-8adb-5c21b3328d25', 100),
    @('54533251-82be-4824-96c1-47b60b740d00', '0cc5b647-c1df-4637-891a-dec35c318584', 100),
    @('54533251-82be-4824-96c1-47b60b740d00', '12a0ab44-fe28-4fa9-b3bd-4b64f44960a6', 20),
    @('54533251-82be-4824-96c1-47b60b740d00', '3b04d4fd-1cc7-4f23-ab1c-d1337819c4bb', 0),
    @('54533251-82be-4824-96c1-47b60b740d00', '40fbefc7-2e9d-4d25-a185-0cfd8574bac6', 2),
    @('54533251-82be-4824-96c1-47b60b740d00', '40fbefc7-2e9d-4d25-a185-0cfd8574bac7', 2),
    @('54533251-82be-4824-96c1-47b60b740d00', '447235c7-6a8d-4cc0-8e24-9eaf70b96e2b', 2),
    @('54533251-82be-4824-96c1-47b60b740d00', '7b224883-b3cc-4d79-819f-8374152cbe7c', 60),
    @('54533251-82be-4824-96c1-47b60b740d00', 'bf903d33-9d24-49d3-a468-e65e0325046a', 255),
    @('7516b95f-f776-4464-8c53-06167f40cc99', '8ec4b3a5-6868-48c2-be75-4f3044be88a7', 0),
    # PCI Express link state power management off
    @('SUB_PCIEXPRESS', 'ASPM', 0),
    # Never sleep / hibernate on AC, no hybrid sleep, no away mode, wake timers off
    @('SUB_SLEEP', 'STANDBYIDLE', 0),
    @('SUB_SLEEP', 'HIBERNATEIDLE', 0),
    @('SUB_SLEEP', 'HYBRIDSLEEP', 0),
    @('SUB_SLEEP', 'AWAYMODE', 0),
    @('SUB_SLEEP', 'RTCWAKE', 0),
    # Hard disk never turns off on AC
    @('SUB_DISK', 'DISKIDLE', 0),
    # Graphics preference: let applications decide
    @('SUB_GRAPHICS', 'GPUPREFERENCEPOLICY', 0)
)

$applied = 0; $skipped = 0
foreach ($s in $settings) {
    powercfg.exe /setacvalueindex $Plan $s[0] $s[1] $s[2] *> $null
    if ($LASTEXITCODE -eq 0) { $applied++; Write-Host ('[APPLIED] {0} {1} = {2}' -f $s[0], $s[1], $s[2]) }
    else { $skipped++; Write-Host ('[SKIPPED] {0} {1} not available on this system' -f $s[0], $s[1]) -ForegroundColor DarkGray }
}

# --- activate ---------------------------------------------------------------------------------
powercfg.exe /setactive $Plan
if ($LASTEXITCODE -ne 0) { Write-Host '[FAILED] Could not activate the Amethyst power plan.' -ForegroundColor Red; exit 1 }
Write-Host ("[DONE] Amethyst power plan active ({0} applied, {1} not available on this hardware)." -f $applied, $skipped) -ForegroundColor Green
exit 0
