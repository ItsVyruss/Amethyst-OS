@echo off
rem The pinned taskbar shortcut (User Pinned\TaskBar\Microsoft Edge.lnk) is NOT deleted here: without it Explorer
rem shows the pin as a blank icon. The tweak fix-taskbar-pins removes shortcut and pin together (components.yml).

for /f "usebackq tokens=2 delims=\" %%a in (`reg query "HKEY_USERS" ^| findstr /r /x /c:"HKEY_USERS\\S-.*" /c:"HKEY_USERS\\AME_UserHive_[^_]*"`) do (
	reg query "HKU\%%a" | findstr /c:"Volatile Environment" /c:"AME_UserHive_" > nul 2>&1
	if not errorlevel 1 (
		for /f "usebackq tokens=2* delims= " %%b in (`reg query "HKU\%%a\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders" /v "AppData" 2^>^&1 ^| findstr /r /x /c:".*AppData[ ]*REG_SZ[ ].*"`) do (
			echo del "%%c\Microsoft\Internet Explorer\Quick Launch\Microsoft Edge.lnk" /q /f
			del "%%c\Microsoft\Internet Explorer\Quick Launch\Microsoft Edge.lnk" /q /f
		)
	)
)

for /f "usebackq tokens=2 delims=\" %%a in (`reg query "HKEY_USERS" ^| findstr /r /x /c:"HKEY_USERS\\S-.*" /c:"HKEY_USERS\\AME_UserHive_[^_]*"`) do (
	reg query "HKU\%%a" | findstr /c:"Volatile Environment" /c:"AME_UserHive_" > nul 2>&1
	if not errorlevel 1 (
		CALL :USERREG "%%a"
	)
)

rem The WebView2 runtime's uninstall entry ("Microsoft EdgeWebView") also matches the Edge pattern; it is kept.
for /f "usebackq delims=" %%e in (`reg query "HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall" ^| findstr /i /r /c:"Microsoft[ ]*Edge" /c:"msedge" ^| findstr /v /i /c:"WebView"`) do reg delete "%%e" /f

for /f "usebackq delims=" %%a in (`dir /b /a:d "%SystemDrive%\Users" ^| findstr /v /i /x /c:"Public" /c:"Default User" /c:"All Users"`) do (
	echo del /q /f "%SystemDrive%\Users\%%a\Desktop\Microsoft Edge.lnk"
	del /q /f "%SystemDrive%\Users\%%a\Desktop\Microsoft Edge.lnk"

	rem AppData\Local\Microsoft\EdgeWebView is kept: it holds per-user WebView2 runtime data used by apps.

	rem Keep the bookmarks: they exist only in this folder when the user never signed in to Edge.
	for /f "usebackq delims=" %%p in (`dir /b /a:d "%SystemDrive%\Users\%%a\AppData\Local\Microsoft\Edge\User Data" 2^>nul`) do (
		if exist "%SystemDrive%\Users\%%a\AppData\Local\Microsoft\Edge\User Data\%%p\Bookmarks" (
			mkdir "%SystemDrive%\AmethystBackup\EdgeBookmarks\%%a\%%p" 2>nul
			icacls "%SystemDrive%\AmethystBackup\EdgeBookmarks" /inheritance:r /grant:r *S-1-5-32-544:^(OI^)^(CI^)F *S-1-5-18:^(OI^)^(CI^)F /Q >nul
			copy /y "%SystemDrive%\Users\%%a\AppData\Local\Microsoft\Edge\User Data\%%p\Bookmarks" "%SystemDrive%\AmethystBackup\EdgeBookmarks\%%a\%%p\Bookmarks"
		)
	)
	echo rmdir /q /s "%SystemDrive%\Users\%%a\AppData\Local\Microsoft\Edge"
	rmdir /q /s "%SystemDrive%\Users\%%a\AppData\Local\Microsoft\Edge"

	echo rmdir /q /s "%SystemDrive%\Users\%%a\AppData\Local\Microsoft\EdgeUpdate"
	rmdir /q /s "%SystemDrive%\Users\%%a\AppData\Local\Microsoft\EdgeUpdate"
	
	echo rmdir /q /s "%SystemDrive%\Users\%%a\AppData\Local\Microsoft\EdgeCore"
	rmdir /q /s "%SystemDrive%\Users\%%a\AppData\Local\Microsoft\EdgeCore"

	echo del /q /f "%SYSTEMDRIVE%\Users\%%a\Desktop\Microsoft Edge.lnk"
	del /q /f "%SYSTEMDRIVE%\Users\%%a\Desktop\Microsoft Edge.lnk"
	echo del /q /f "%SYSTEMDRIVE%\Users\%%a\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Accessories\Internet Explorer.lnk"
	del /q /f "%SYSTEMDRIVE%\Users\%%a\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Accessories\Internet Explorer.lnk"
)

rem MicrosoftEdgeUpdateTaskMachine* tasks are kept: they keep the WebView2 runtime updated.
for /f "usebackq tokens=1* delims=\" %%A in (`schtasks /query /fo list ^| findstr /c:"\MicrosoftEdge" ^| findstr /v /i /c:"MicrosoftEdgeUpdate"`) do (
	schtasks /delete /tn "%%B" /f
)

exit /b 0

:USERREG
for /f "usebackq tokens=1 delims= " %%e in (`reg query "HKU\%~1\SOFTWARE\Microsoft\Windows\CurrentVersion\Run" ^| findstr /i /c:"MicrosoftEdge" /c:"msedge"`) do (
	echo reg delete "HKU\%~1\SOFTWARE\Microsoft\Windows\CurrentVersion\Run" /v "%%e" /f
	reg delete "HKU\%~1\SOFTWARE\Microsoft\Windows\CurrentVersion\Run" /v "%%e" /f
)