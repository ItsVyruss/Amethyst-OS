@echo off

for /f "usebackq tokens=2 delims=\" %%e in (`reg query "HKEY_USERS" ^| findstr /r /x /c:"HKEY_USERS\\S-.*" /c:"HKEY_USERS\\AME_UserHive_[^_]*"`) do (
	REM If the "Volatile Environment" key exists, that means it is a proper user. Built in accounts/SIDs do not have this key.
	reg query "HKU\%%e" | findstr /c:"Volatile Environment" /c:"AME_UserHive_" > nul 2>&1
	if not errorlevel 1 (
		call :USERREG "%%e"
	)
)

taskkill /f /im "OneDriveStandaloneUpdater.exe"
taskkill /f /im "Microsoft.SharePoint.exe"
taskkill /f /im "OneDriveSetup.exe"
taskkill /f /im "OneDrive.exe"
taskkill /f /im "FileCoAuth.exe"

for /f "usebackq delims=" %%a in (`dir /b /a:d "%SystemDrive%\Users"`) do (
	echo rmdir /q /s "%SystemDrive%\Users\%%a\AppData\Local\Microsoft\OneDrive"
	rmdir /q /s "%SystemDrive%\Users\%%a\AppData\Local\Microsoft\OneDrive"

	echo del /q /f "%SystemDrive%\Users\%%a\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\OneDrive.lnk"
	del /q /f "%SystemDrive%\Users\%%a\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\OneDrive.lnk"
)

for /f "usebackq delims=" %%a in (`dir /b /a:d "%SystemDrive%\Users"`) do call :MOVEUSER "%%a"

for /f "usebackq delims=" %%e in (`reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\SyncRootManager" ^| findstr /i /c:"OneDrive"`) do echo reg delete "%%e" /f & reg delete "%%e" /f

for /f "usebackq tokens=1* delims=\" %%A in (`schtasks /query /fo list ^| findstr /c:"\OneDrive Reporting Task" /c:"\OneDrive Standalone Update Task"`) do (
	schtasks /delete /tn "%%B" /f
)

exit /b 0

:USERREG
for /f "usebackq delims=" %%e in (`reg query "HKU\%~1\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\BannerStore" ^| findstr /i /c:"OneDrive"`) do (
	echo reg delete "%%e" /f
	reg delete "%%e" /f
)
for /f "usebackq delims=" %%e in (`reg query "HKU\%~1\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers\Handlers" ^| findstr /i /c:"OneDrive"`) do (
	echo reg delete "%%e" /f
	reg delete "%%e" /f
)
for /f "usebackq delims=" %%e in (`reg query "HKU\%~1\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths" ^| findstr /i /c:"OneDrive"`) do (
	echo reg delete "%%e" /f
	reg delete "%%e" /f
)
for /f "usebackq delims=" %%e in (`reg query "HKU\%~1\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall" ^| findstr /i /c:"OneDrive"`) do (
	echo reg delete "%%e" /f
	reg delete "%%e" /f
)
exit /b 0

:MOVEUSER
rem Moves one user's files out of %USERPROFILE%\OneDrive back to the local folders that
rem components.yml points the shell folders to. Never overwrites (move /-Y answered No) and only
rem removes folders that ended up empty.
set "U=%SystemDrive%\Users\%~1"
if not exist "%U%\Desktop" mkdir "%U%\Desktop"
if not exist "%U%\Documents" mkdir "%U%\Documents"
if not exist "%U%\Pictures" mkdir "%U%\Pictures"
if not exist "%U%\Videos" mkdir "%U%\Videos"
if not exist "%U%\Music" mkdir "%U%\Music"
if not exist "%U%\OneDrive" exit /b 0

rem SAFETY (2026-12-05 audit): cloud-only OneDrive placeholders (attributes Offline 0x1000,
rem RecallOnOpen 0x40000, RecallOnDataAccess 0x400000) hold no local data. Moved out of the sync
rem root after OneDrive is removed, they can never be opened. If any exist, or the check fails,
rem this user's OneDrive folder is left untouched: local files stay in %USERPROFILE%\OneDrive and
rem the cloud copies are not affected.
set "AME_OD=%U%\OneDrive"
set "CLOUD=ERR"
for /f %%n in ('powershell -NoProfile -ExecutionPolicy Bypass -Command "@(Get-ChildItem -LiteralPath $env:AME_OD -Recurse -Force -File -ErrorAction SilentlyContinue | Where-Object { ([int64]$_.Attributes -band 0x441000) -ne 0 }).Count"') do set "CLOUD=%%n"
if not "%CLOUD%"=="0" (
	echo [SKIPPED] %U%\OneDrive kept as is: %CLOUD% cloud-only file^(s^), or the check failed. Download them from onedrive.com and move them yourself.
	>> "%SystemDrive%\AmethystBackup\Amethyst-Apply.log" echo [SKIPPED] [OneDrive] %U%\OneDrive kept as is: %CLOUD% cloud-only file^(s^), or the check failed
	exit /b 0
)

if exist "%U%\OneDrive\Desktop" (for /f "usebackq delims=" %%b in (`dir /b /a:-s "%U%\OneDrive\Desktop"`) do (echo No|move /-Y "%U%\OneDrive\Desktop\%%b" "%U%\Desktop"))
if exist "%U%\OneDrive\Documents" (for /f "usebackq delims=" %%b in (`dir /b /a:-s "%U%\OneDrive\Documents"`) do (echo No|move /-Y "%U%\OneDrive\Documents\%%b" "%U%\Documents"))
if exist "%U%\OneDrive\Pictures" (for /f "usebackq delims=" %%b in (`dir /b /a:-s "%U%\OneDrive\Pictures"`) do (echo No|move /-Y "%U%\OneDrive\Pictures\%%b" "%U%\Pictures"))
if exist "%U%\OneDrive\Videos" (for /f "usebackq delims=" %%b in (`dir /b /a:-s "%U%\OneDrive\Videos"`) do (echo No|move /-Y "%U%\OneDrive\Videos\%%b" "%U%\Videos"))
if exist "%U%\OneDrive\Music" (for /f "usebackq delims=" %%b in (`dir /b /a:-s "%U%\OneDrive\Music"`) do (echo No|move /-Y "%U%\OneDrive\Music\%%b" "%U%\Music"))

if exist "%U%\OneDrive\Desktop" dir /b /a:-s "%U%\OneDrive\Desktop" | findstr /R /c:"." > NUL 2>&1 || rmdir /q /s "%U%\OneDrive\Desktop"
if exist "%U%\OneDrive\Documents" dir /b /a:-s "%U%\OneDrive\Documents" | findstr /R /c:"." > NUL 2>&1 || rmdir /q /s "%U%\OneDrive\Documents"
if exist "%U%\OneDrive\Pictures" dir /b /a:-s "%U%\OneDrive\Pictures" | findstr /R /c:"." > NUL 2>&1 || rmdir /q /s "%U%\OneDrive\Pictures"
if exist "%U%\OneDrive\Videos" dir /b /a:-s "%U%\OneDrive\Videos" | findstr /R /c:"." > NUL 2>&1 || rmdir /q /s "%U%\OneDrive\Videos"
if exist "%U%\OneDrive\Music" dir /b /a:-s "%U%\OneDrive\Music" | findstr /R /c:"." > NUL 2>&1 || rmdir /q /s "%U%\OneDrive\Music"

del /q /f "%U%\OneDrive\Personal Vault.lnk"

for /f "usebackq delims=" %%b in (`dir /b /a:-s "%U%\OneDrive" ^| findstr /V /X /c:"Desktop" /c:"Documents" /c:"Pictures" /c:"Videos" /c:"Music"`) do (
	if not exist "%U%\Desktop\OneDriveFiles" mkdir "%U%\Desktop\OneDriveFiles"
	echo No|move /-Y "%U%\OneDrive\%%b" "%U%\Desktop\OneDriveFiles"
)
dir /b /a:-s "%U%\OneDrive" | findstr /R /c:"." > NUL 2>&1 || rmdir /q /s "%U%\OneDrive"
exit /b 0
