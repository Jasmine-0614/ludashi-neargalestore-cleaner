@echo off
title Ludashi / NearGaleStore Cleaner - Step 3 (Fix Browser & Verify)
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Requesting Administrator privileges...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0step3_fixbrowser_verify.ps1"
echo.
pause
