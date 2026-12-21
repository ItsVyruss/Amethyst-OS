<#
    Amethyst power plan (v1.1.0), standalone. Same settings as the playbook option "Maximum clocks while
    plugged in" (Executables\Power.ps1). Optional: Windows' own Balanced plan reaches the same boost clocks,
    and most games run equally fast on it. This plan costs more power, heat and fan noise.
      - Builds the "Amethyst" plan (GUID 11111111-1111-1111-1111-111111111111) new from High performance, or
        from Balanced on PCs without that plan. An existing Amethyst plan is replaced: the one from v1.0.8
        and earlier also turned off the password prompt on wake.
      - Plugged in (AC) only: 100% minimum/maximum processor state, boost mode Aggressive, energy preference
        "performance", USB selective suspend and PCIe link power saving off.
      - Stops on Ryzen CPUs with 3D V-Cache on one of two chiplets: they need core parking for games.
    Undo: powercfg /setactive SCHEME_BALANCED   then   powercfg /delete 11111111-1111-1111-1111-111111111111
    Run in an elevated PowerShell:  powershell -ExecutionPolicy Bypass -File .\Apply-AmethystPowerPlan.ps1
#>
#Requires -RunAsAdministrator
$ErrorActionPreference = 'Continue'

$plan     = '11111111-1111-1111-1111-111111111111'
$highPerf = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
$balanced = '381b4222-f694-41f0-9685-ff5bb260df2e'

$cpu = [string](Get-CimInstance -ClassName Win32_Processor | Select-Object -First 1).Name
if ($cpu -match '(7900|7950|9900|9950)X3D|(7945|9955)HX3D') {
    Write-Host "[SKIPPED] $($cpu.Trim()) needs core parking to run games on its 3D V-Cache cores. Use Windows' Balanced plan." -ForegroundColor Yellow
    exit 0
}

# --- replace an existing Amethyst plan (the active plan cannot be deleted, so leave it first) ---
if (((powercfg.exe /list) -join ' ') -match $plan) {
    if (((powercfg.exe /getactivescheme) -join ' ') -match $plan) { powercfg.exe /setactive $balanced }
    powercfg.exe /delete $plan
    if ($LASTEXITCODE -ne 0) { Write-Host '[FAILED] Could not remove the existing Amethyst power plan.' -ForegroundColor Red; exit 1 }
}
powercfg.exe /duplicatescheme $highPerf $plan *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host 'High performance plan not available, basing the plan on Balanced.'
    powercfg.exe /duplicatescheme $balanced $plan *> $null
    if ($LASTEXITCODE -ne 0) { Write-Host '[FAILED] Could not create the Amethyst power plan.' -ForegroundColor Red; exit 1 }
}
powercfg.exe /changename $plan 'Amethyst' 'Maximum clocks while plugged in' *> $null

# --- AC settings: subgroup, setting, value ---
$settings = @(
    @('SUB_PROCESSOR', 'PROCTHROTTLEMIN', 100),
    @('SUB_PROCESSOR', 'PROCTHROTTLEMAX', 100),
    @('SUB_PROCESSOR', 'PERFBOOSTMODE', 2),
    @('SUB_PROCESSOR', 'PERFEPP', 0),
    @('SUB_PROCESSOR', 'PERFEPP1', 0),
    @('SUB_PCIEXPRESS', 'ASPM', 0),
    @('2a737441-1930-4402-8d77-b2bebba308a3', '48e6b7a6-50f5-4782-a5d4-53bb8f07e226', 0)   # USB selective suspend
)
foreach ($s in $settings) {
    powercfg.exe /setacvalueindex $plan $s[0] $s[1] $s[2] *> $null
    if ($LASTEXITCODE -eq 0) { Write-Host ('[APPLIED] {0} {1} = {2}' -f $s[0], $s[1], $s[2]) }
    else { Write-Host ('[SKIPPED] {0} {1} not available on this system' -f $s[0], $s[1]) -ForegroundColor DarkGray }
}

powercfg.exe /setactive $plan
if ($LASTEXITCODE -ne 0) { Write-Host '[FAILED] Could not activate the Amethyst power plan.' -ForegroundColor Red; exit 1 }
Write-Host '[DONE] Amethyst power plan active. Battery settings are unchanged.' -ForegroundColor Green
exit 0
