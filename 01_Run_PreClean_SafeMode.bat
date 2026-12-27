@echo off
title Ludashi / NearGaleStore Cleaner - Step 1 (Normal Mode)
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Requesting Administrator privileges...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0step1_unlock_and_safemode.ps1"
echo.
pause
