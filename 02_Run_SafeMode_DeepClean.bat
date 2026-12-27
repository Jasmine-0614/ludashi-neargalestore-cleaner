@echo off
setlocal
title Ludashi / NearGaleStore Cleaner - Step 2 (Safe Mode Deep Clean)

if "%~1"=="--elevated" goto :elevated
reg query "HKU\S-1-5-19" >nul 2>&1
if not errorlevel 1 goto :elevated

echo Requesting Administrator privileges...
set "_CLEANER_SELF=%~f0"
powershell -NoProfile -Command "Start-Process -FilePath $env:_CLEANER_SELF -ArgumentList '--elevated' -Verb RunAs"
exit /b

:elevated
set "_CLEANER_PS1=%~dp0step2_safemode_deepclean.ps1"
if exist "%_CLEANER_PS1%" goto :runps
echo [ERROR] step2_safemode_deepclean.ps1 not found in the same folder!
echo Please extract ALL files from the ZIP archive before running.
pause
exit /b 1

:runps
powershell -NoProfile -ExecutionPolicy Bypass -Command "$c=[IO.File]::ReadAllText($env:_CLEANER_PS1,[Text.Encoding]::UTF8).TrimStart([char]0xFEFF); & ([ScriptBlock]::Create($c))"
echo.
pause
