# Power plan.
#   -Mode Default  (option 'max-performance-power' not ticked): Windows' own plan. If the Amethyst plan of
#                  an earlier build is active, the plan used before Amethyst (else Balanced) is activated,
#                  and the Amethyst plan is deleted. Any other plan you chose is left alone.
#   -Mode Max      (option ticked): creates and activates the "Amethyst" plan, plugged in (AC) only.
#
# Why Balanced is the default since v1.1.0:
#   - Balanced boosts to the same maximum clocks under load; it lets idle cores rest, which leaves
#     more thermal and power headroom for the cores that are boosting.
#   - Ryzen CPUs with 3D V-Cache on one of two chiplets need core parking to keep games on the right
#     chiplet. High performance plans turn parking off.
#   - The old plan also turned OFF "require a password on wake", never switched the display off and set
#     about 20 undocumented values. The plan is always rebuilt here, so none of that is left.
param([Parameter(Mandatory)][ValidateSet('Default', 'Max')][string]$Mode, [switch]$DryRun)

. "$PSScriptRoot\Common.ps1"
$script:AmComponent = "Power:$Mode"
$ErrorActionPreference = 'Continue'

$plan     = '11111111-1111-1111-1111-111111111111'
$highPerf = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
$balanced = '381b4222-f694-41f0-9685-ff5bb260df2e'

function Test-AmPlan([string]$Guid) { return [bool](((& powercfg.exe /list) -join ' ') -match [regex]::Escape($Guid)) }
function Test-AmPlanActive([string]$Guid) { return [bool](((& powercfg.exe /getactivescheme) -join ' ') -match [regex]::Escape($Guid)) }

# Leaves and deletes the Amethyst plan. $true when it is gone.
function Remove-AmPlan {
    if (-not (Test-AmPlan $plan)) { return $true }
    if (Test-AmPlanActive $plan) {
        $target = $balanced
        $f = Join-Path $script:AmOriginalDir 'power-active.txt'
        if (Test-Path $f) {
            $g = ([string](Get-Content $f -Raw)).Trim()
            if ($g -match '^[0-9a-fA-F-]{36}$' -and $g -ne $plan -and (Test-AmPlan $g)) { $target = $g }
        }
        if ($DryRun) { Write-AmLog APPLIED "[dry run] would activate plan $target and delete the Amethyst plan"; return $false }
        & powercfg.exe /setactive $target 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) { Write-AmLog FAILED "Could not activate power plan $target"; return $false }
        Write-AmLog APPLIED "Power plan $target activated"
    }
    if ($DryRun) { Write-AmLog APPLIED '[dry run] would delete the Amethyst plan'; return $false }
    & powercfg.exe /delete $plan 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { Write-AmLog FAILED 'Could not delete the old Amethyst power plan'; return $false }
    Write-AmLog APPLIED 'Old Amethyst power plan deleted'
    return $true
}

if ($Mode -eq 'Max') {
    $cpu = [string](Get-CimInstance -ClassName Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1).Name
    if ($cpu -match '(7900|7950|9900|9950)X3D|(7945|9955)HX3D') {
        Write-AmLog SKIPPED "$($cpu.Trim()): this CPU needs core parking to run games on its 3D V-Cache cores; Windows' own plan is used instead"
        $Mode = 'Default'
    }
}

if ($Mode -eq 'Default') {
    if (-not (Test-AmPlan $plan)) { Write-AmLog ALREADY 'No Amethyst power plan; your current plan is not changed' }
    else { [void](Remove-AmPlan) }
    exit (Complete-AmRun)
}

# ---- Max: always built new, so values of earlier versions cannot survive ------------------------------
if (-not (Remove-AmPlan)) { exit (Complete-AmRun) }
if ($DryRun) { Write-AmLog APPLIED '[dry run] would create and activate the Amethyst plan'; exit (Complete-AmRun) }
$base = 'High performance'
& powercfg.exe /duplicatescheme $highPerf $plan 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) {
    $base = 'Balanced'   # Modern Standby PCs have no High performance plan
    & powercfg.exe /duplicatescheme $balanced $plan 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { Write-AmLog FAILED 'Could not create the Amethyst power plan'; exit (Complete-AmRun) }
}
& powercfg.exe /changename $plan 'Amethyst' 'Maximum clocks while plugged in' 2>&1 | Out-Null

$settings = @(
    @('SUB_PROCESSOR', 'PROCTHROTTLEMIN', 100, 'minimum processor state 100%'),
    @('SUB_PROCESSOR', 'PROCTHROTTLEMAX', 100, 'maximum processor state 100%'),
    @('SUB_PROCESSOR', 'PERFBOOSTMODE', 2, 'boost mode: Aggressive'),
    @('SUB_PROCESSOR', 'PERFEPP', 0, 'energy preference: performance'),
    @('SUB_PROCESSOR', 'PERFEPP1', 0, 'energy preference, efficiency cores'),
    @('SUB_PCIEXPRESS', 'ASPM', 0, 'PCI Express link power saving off'),
    @('2a737441-1930-4402-8d77-b2bebba308a3', '48e6b7a6-50f5-4782-a5d4-53bb8f07e226', 0, 'USB selective suspend off')
)
foreach ($s in $settings) {
    & powercfg.exe /setacvalueindex $plan $s[0] $s[1] $s[2] 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) { Write-AmLog APPLIED $s[3] } else { Write-AmLog SKIPPED "$($s[3]) - not available on this hardware" }
}
& powercfg.exe /setactive $plan 2>&1 | Out-Null
if ($LASTEXITCODE -eq 0) { Write-AmLog APPLIED "Amethyst power plan active (based on $base; battery settings unchanged)" }
else { Write-AmLog FAILED 'Could not activate the Amethyst power plan' }
exit (Complete-AmRun)
