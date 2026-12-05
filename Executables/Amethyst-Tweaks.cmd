@echo off
rem Amethyst tweak manager: select tweaks in a grid, then apply or undo them.
rem Right-click > Run as administrator.
net session >nul 2>&1
if errorlevel 1 (
    echo Please right-click this file and choose "Run as administrator".
    pause
    exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tweaks.ps1" -Mode Menu
pause
