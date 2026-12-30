@echo off
rem Opens the menu of Background.ps1 as administrator.
if not exist "%~dp0Background.ps1" echo Background.ps1 has to be in the same folder. & pause & exit /b 1
powershell.exe -NoProfile -Command "Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile -ExecutionPolicy Bypass -File \"%~dp0Background.ps1\"'"
