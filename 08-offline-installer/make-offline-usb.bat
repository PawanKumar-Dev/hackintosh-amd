@echo off
REM ===================================================================
REM  make-offline-usb.bat -- lay the USB stick out for an OFFLINE
REM  macOS install (UnPlugged).
REM
REM  Run this ON THE RYZEN PC as Administrator, AFTER the 1401 app
REM  has written the stick.
REM
REM  You need to know the disk number of your USB stick:
REM     Disk Management (diskmgmt.msc) -> right-click the USB drive
REM     bottom bar -> Properties -> "Disk N"
REM
REM  Usage:  make-offline-usb.bat 2
REM ===================================================================
setlocal

set "PS1=%~dp0make-offline-usb.ps1"
if not exist "%PS1%" (
    echo.
    echo   make-offline-usb.ps1 not found next to this .bat file.
    echo.
    pause
    exit /b 1
)

if "%~1"=="" (
    echo.
    echo   Which disk number is your USB stick?
    echo.
    echo     1. Press Windows key, type "diskmgmt", Enter
    echo     2. Find your USB drive at the bottom
    echo     3. Right-click it -^> Properties -^> look at "Disk N"
    echo.
    set /p DISKNO=  Disk number: 
) else (
    set "DISKNO=%~1"
)

echo.
echo   Checking for Administrator rights...
net session >nul 2>&1
if errorlevel 1 (
    echo.
    echo   This needs Administrator. Right-click this .bat and
    echo   choose "Run as administrator".
    echo.
    pause
    exit /b 1
)

REM forward every extra argument after the disk number (-PayloadFolder, -KitFolder, ...)
set "REST=%2 %3 %4 %5 %6 %7 %8 %9"
powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -DiskNumber %DISKNO% %REST%
set "RC=%errorlevel%"

echo.
if not "%RC%"=="0" (
    echo   make-offline-usb finished with exit code %RC%.
    echo.
    pause
)
exit /b %RC%
