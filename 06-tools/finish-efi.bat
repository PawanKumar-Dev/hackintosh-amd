@echo off
REM ===================================================================
REM  finish-efi.bat -- stage and verify the USB stick EFI
REM
REM  Run this on the RYZEN PC after the 1401 app has written the stick.
REM  Usage:  double-click this file, or run it from a command prompt:
REM           finish-efi.bat D:\
REM
REM  It finds Python 3 by itself. If Python is missing it tells you
REM  where to get it and stops.
REM ===================================================================
setlocal

set "SCRIPT=%~dp0finish-efi.py"

if not exist "%SCRIPT%" (
    echo.
    echo   finish-efi.py not found next to this .bat file.
    echo   Keep finish-efi.bat and finish-efi.py in the same folder.
    echo.
    pause
    exit /b 1
)

py -3 --version >nul 2>&1
if not errorlevel 1 goto usepy

python --version >nul 2>&1
if not errorlevel 1 goto usepython

echo.
echo   Python 3 was not found on this PC.
echo.
echo   Install it from  https://www.python.org/downloads/
echo   and tick "Add python.exe to PATH" during setup.
echo.
echo   Then run this file again.
echo.
pause
exit /b 1

:usepy
py -3 "%SCRIPT%" %*
exit /b %errorlevel%

:usepython
python "%SCRIPT%" %*
exit /b %errorlevel%
