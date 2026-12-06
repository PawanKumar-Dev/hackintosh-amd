@echo off
REM ===================================================================
REM  prepare-offline-stick.bat -- do the whole Windows-side preparation
REM  of the offline macOS installer, in the right order.
REM
REM  Run this ON THE RYZEN PC as Administrator, AFTER the 1401 app
REM  has written the external drive.
REM
REM  Usage:  prepare-offline-stick.bat 2
REM           (2 = the disk number of your external drive)
REM
REM  It does, in order:
REM    1. finish-efi.bat --wifi <letter>   (USB map, SSDT, Realtek WiFi driver)
REM    2. make-offline-usb.bat <disk>      (FAT32 + ExFAT, older recovery)
REM    3. download-macos-files.bat         (~15.7 GB of macOS, one time)
REM
REM  Find your disk number: diskmgmt.msc -> right-click the drive at the
REM  bottom -> Properties -> "Disk N".
REM ===================================================================
setlocal

set "DISK=%~1"
if "%DISK%"=="" (
    echo.
    echo   Which disk number is your external drive?
    echo     1. Press Windows key, type "diskmgmt", Enter
    echo     2. Find your drive at the bottom of the window
    echo     3. Right-click it -^> Properties -^> look at "Disk N"
    echo.
    set /p DISK=  Disk number: 
)

net session >nul 2>&1
if errorlevel 1 (
    echo.
    echo   This needs Administrator. Right-click this .bat and
    echo   choose "Run as administrator".
    echo.
    pause
    exit /b 1
)

REM --- resolve the disk number to a drive letter -----------------------------
set "LETTER="
for /f "usebackq delims=" %%L in (`powershell -NoProfile -Command "Get-Partition -DiskNumber %DISK% -ErrorAction SilentlyContinue ^| Where-Object { $_.DriveLetter } ^| Select-Object -First 1 ^| ForEach-Object { $_.DriveLetter }"`) do set "LETTER=%%L"

if "%LETTER%"=="" (
    echo.
    echo   Could not find a volume on disk %DISK%.
    echo   Is the drive plugged in and does it have a letter?
    echo.
    pause
    exit /b 1
)
set "LETTER=%LETTER%:\"
echo.
echo   Disk %DISK% is drive %LETTER%
echo.

REM --- 1. EFI + WiFi driver --------------------------------------------------
echo   ==========================================================
echo    STEP 1 of 3   finish-efi.bat --wifi %LETTER%
echo   ==========================================================
cd /d "%~dp0..\06-tools"
call finish-efi.bat --wifi "%LETTER%"
if errorlevel 1 (
    echo.
    echo   finish-efi failed. Fix the problems it listed and run this again.
    echo.
    pause
    exit /b 1
)

REM --- 2. two-partition layout ---------------------------------------------
echo.
echo   ==========================================================
echo    STEP 2 of 3   make-offline-usb.bat %DISK%
echo   ==========================================================
cd /d "%~dp0"
call make-offline-usb.bat %DISK%
if errorlevel 1 (
    echo.
    echo   make-offline-usb failed. Fix the problem it listed and run this again.
    echo.
    pause
    exit /b 1
)

REM --- 3. the payload --------------------------------------------------------
echo.
echo   ==========================================================
echo    STEP 3 of 3   download-macos-files.bat
echo   ==========================================================
cd /d "%~dp0"
call download-macos-files.bat
exit /b %errorlevel%
