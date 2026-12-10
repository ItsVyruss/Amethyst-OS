@echo off
setlocal EnableExtensions
rem ===========================================================================================
rem  Amethyst power plan. Creates (or reuses) the "Amethyst" plan and makes it active.
rem  Fixes vs. the original pow.bat (which was not referenced by any task):
rem   - The built-in High performance / Power saver plans are NO LONGER deleted.
rem   - Falls back to Balanced when High performance is not present (Modern Standby laptops).
rem   - Settings are written to the Amethyst plan GUID explicitly (not "scheme_current"), each
rem     setting once, AC (plugged-in) only: battery behaviour is left at Windows defaults.
rem   - Core-parking minimum was being set to 100 then immediately back to 0; it is now 100.
rem   - Re-running is safe: the existing plan is reused instead of duplicated.
rem  The original active plan is saved by Backup.ps1 and re-activated by Restore.ps1.
rem ===========================================================================================
set "PLAN=11111111-1111-1111-1111-111111111111"
set "HIGHPERF=8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c"
set "BALANCED=381b4222-f694-41f0-9685-ff5bb260df2e"

powercfg /list | find /i "%PLAN%" >nul
if not errorlevel 1 goto :configure

powercfg /duplicatescheme %HIGHPERF% %PLAN% >nul 2>&1
if errorlevel 1 (
    echo High performance plan not available, basing the plan on Balanced.
    powercfg /duplicatescheme %BALANCED% %PLAN% >nul 2>&1
    if errorlevel 1 (
        echo [FAILED] Could not create the Amethyst power plan.
        exit /b 1
    )
)
powercfg /changename %PLAN% "Amethyst" "Amethyst performance plan (plugged in)" >nul

:configure
rem -- Processor: fast ramp-up, no core parking, 100%% minimum/maximum state
call :ac SUB_PROCESSOR PERFINCPOL 2
call :ac SUB_PROCESSOR PERFDECPOL 1
call :ac SUB_PROCESSOR PERFINCTHRESHOLD 10
call :ac SUB_PROCESSOR CPMINCORES 100
call :ac SUB_PROCESSOR PROCTHROTTLEMIN 100
call :ac SUB_PROCESSOR PROCTHROTTLEMAX 100
rem -- Highest clocks: turbo/boost "Aggressive" (2), boost policy 100%%, and Energy Performance
rem    Preference 0 = maximum performance for P-cores (PERFEPP) and E-cores (PERFEPP1). EPP is what
rem    Intel Speed Shift (HWP) and AMD CPPC actually follow; without it the CPU firmware still picks
rem    lower clocks even at 100%% minimum state. Plugged in (AC) only.
call :ac SUB_PROCESSOR PERFBOOSTMODE 2
call :ac SUB_PROCESSOR PERFBOOSTPOL 100
call :ac SUB_PROCESSOR PERFEPP 0
call :ac SUB_PROCESSOR PERFEPP1 0
rem -- USB selective suspend off, USB hub selective suspend timeout 0
call :ac 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0
call :ac 2a737441-1930-4402-8d77-b2bebba308a3 0853a681-27c8-4100-a2fd-82013e970683 50
call :ac 2a737441-1930-4402-8d77-b2bebba308a3 d4e98f31-5ffe-4ce1-be31-1b38b384c009 0
rem -- Display: never turn off on AC (as in the original script)
call :ac SUB_VIDEO VIDEOIDLE 0
rem -- Remaining settings carried over from the original script (final effective values).
rem    Settings a given CPU/platform does not expose are reported as SKIPPED.
call :ac fea3413e-7e05-4911-9a71-700331f1c294 0e796bdb-100d-47d6-a2d5-f7d2daa51f51 0
call :ac 0012ee47-9041-4b5d-9b77-535fba8b1442 6738e2c4-e8a5-4a42-b16a-e040e769756e 1200
call :ac 0012ee47-9041-4b5d-9b77-535fba8b1442 d3d55efd-c1ff-424e-9dc3-441be7833010 2000
call :ac 0012ee47-9041-4b5d-9b77-535fba8b1442 d639518a-e56d-4345-8af2-b9f32fb26109 200
call :ac 0012ee47-9041-4b5d-9b77-535fba8b1442 fc7372b6-ab2d-43ee-8797-15e9841f2cca 0
call :ac 0d7dbae2-4294-402a-ba8e-26777e8488cd 309dce9b-bef4-4119-9921-a851fb12f0f4 1
call :ac 238c9fa8-0aad-41ed-83f4-97be242c8f20 7bc4a2f9-d8fc-4469-b07b-33eb785aaca0 120
call :ac 2e601130-5351-4d9d-8e04-252966bad054 3166bc41-7e98-4e03-b34e-ec0f5f2b218e 4294967295
call :ac 48672f38-7a9a-4bb2-8bf8-3d85be19de4e 73cde64d-d720-4bb2-a860-c755afe77ef2 50
call :ac 48672f38-7a9a-4bb2-8bf8-3d85be19de4e d6ba4903-386f-4c2c-8adb-5c21b3328d25 100
rem    Core parking MAX cores: the original set 100 then 0 (0 = allow parking everything); 100 kept.
call :ac 54533251-82be-4824-96c1-47b60b740d00 0cc5b647-c1df-4637-891a-dec35c318584 100
call :ac 54533251-82be-4824-96c1-47b60b740d00 12a0ab44-fe28-4fa9-b3bd-4b64f44960a6 20
call :ac 54533251-82be-4824-96c1-47b60b740d00 3b04d4fd-1cc7-4f23-ab1c-d1337819c4bb 0
call :ac 54533251-82be-4824-96c1-47b60b740d00 40fbefc7-2e9d-4d25-a185-0cfd8574bac6 2
call :ac 54533251-82be-4824-96c1-47b60b740d00 40fbefc7-2e9d-4d25-a185-0cfd8574bac7 2
call :ac 54533251-82be-4824-96c1-47b60b740d00 447235c7-6a8d-4cc0-8e24-9eaf70b96e2b 2
call :ac 54533251-82be-4824-96c1-47b60b740d00 7b224883-b3cc-4d79-819f-8374152cbe7c 60
call :ac 54533251-82be-4824-96c1-47b60b740d00 bf903d33-9d24-49d3-a468-e65e0325046a 255
call :ac 7516b95f-f776-4464-8c53-06167f40cc99 8ec4b3a5-6868-48c2-be75-4f3044be88a7 0
rem -- PCI Express link state power management off
call :ac SUB_PCIEXPRESS ASPM 0
rem -- Sleep: never sleep / hibernate on AC, no hybrid sleep, no away mode, wake timers disabled
call :ac SUB_SLEEP STANDBYIDLE 0
call :ac SUB_SLEEP HIBERNATEIDLE 0
call :ac SUB_SLEEP HYBRIDSLEEP 0
call :ac SUB_SLEEP AWAYMODE 0
call :ac SUB_SLEEP RTCWAKE 0
rem -- Disk: never turn off hard disk on AC
call :ac SUB_DISK DISKIDLE 0
rem -- Graphics preference: let applications decide
call :ac SUB_GRAPHICS GPUPREFERENCEPOLICY 0

powercfg /setactive %PLAN%
if errorlevel 1 (
    echo [FAILED] Could not activate the Amethyst power plan.
    exit /b 1
)
echo [APPLIED] Amethyst power plan active.
exit /b 0

rem Settings that do not exist on this hardware/build are reported and skipped.
:ac
powercfg /setacvalueindex %PLAN% %1 %2 %3 >nul 2>&1
if errorlevel 1 (echo [SKIPPED] %1 %2 not available on this system) else (echo [APPLIED] %1 %2 = %3)
exit /b 0
