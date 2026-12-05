@echo off
rem ==========================================================================================
rem  Amethyst offline service rollback - for use when Windows no longer boots.
rem
rem  1. Boot into WinRE (interrupt boot 3 times, or boot install media > Repair your computer)
rem  2. Troubleshoot > Advanced options > Command Prompt
rem  3. Find the Windows drive (often D: inside WinRE):   dir D:\AmethystBackup
rem  4. Run:   D:\AmethystBackup\Restore-Offline.cmd
rem
rem  It puts every service/driver the playbook can change back to its ORIGINAL start type,
rem  using Original\services-offline.reg written by Backup.ps1 before any change was made.
rem  If this is not enough, use System Restore from the same WinRE menu
rem  (restore point "Amethyst before playbook ...").
rem ==========================================================================================
setlocal
set "BK=%~dp0"
set "WIN=%~d0"
set "REG=%BK%Original\services-offline.reg"

if not exist "%WIN%\Windows\System32\config\SYSTEM" (
    echo [FAILED] %WIN%\Windows\System32\config\SYSTEM not found. Run this script from the Windows drive's AmethystBackup folder.
    exit /b 1
)
if not exist "%REG%" (
    echo [FAILED] %REG% not found.
    exit /b 1
)

echo Loading offline SYSTEM hive from %WIN% ...
reg load HKLM\AME_OFFLINE_SYSTEM "%WIN%\Windows\System32\config\SYSTEM"
if errorlevel 1 (
    echo [FAILED] Could not load the SYSTEM hive. If Windows is running, use Restore.ps1 instead.
    exit /b 1
)

reg import "%REG%"
set "RC=%errorlevel%"
reg unload HKLM\AME_OFFLINE_SYSTEM

if not "%RC%"=="0" (
    echo [FAILED] reg import returned %RC%.
    exit /b %RC%
)
echo [OK] Service start types restored. Close this window and choose "Continue" to boot Windows.
exit /b 0
