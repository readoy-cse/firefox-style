@echo off
setlocal
title Firefox Style - Apply
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\apply.ps1" %*
set "RC=%ERRORLEVEL%"
echo.
if "%~1"=="" pause
exit /b %RC%
