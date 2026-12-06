@echo off
REM ===================================================================
REM  preflight.bat -- collect the facts the build needs, on Windows.
REM
REM  Run this ON THE RYZEN PC after copying the kit across.
REM  It only reads state; it changes nothing.
REM
REM  A full report is written to preflight-report.txt next to this file.
REM ===================================================================
setlocal

set "PS1=%~dp0preflight.ps1"

if not exist "%PS1%" (
    echo.
    echo   preflight.ps1 not found next to this .bat file.
    echo.
    pause
    exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%"
set "RC=%errorlevel%"

echo.
echo   Press any key to close.
pause >nul
exit /b %RC%
