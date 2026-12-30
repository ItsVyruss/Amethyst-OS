@echo off
rem Starts Amethyst.ps1 as administrator. Virtual machines only.
if not exist "%~dp0plan.json" (
	echo Extract the whole zip first, then start this file again.
	pause
	exit /b 1
)
powershell.exe -NoProfile -Command "Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile -NoExit -ExecutionPolicy Bypass -File \"%~dp0Amethyst.ps1\"'"
