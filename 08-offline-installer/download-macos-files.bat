@echo off
REM ===================================================================
REM  download-macos-files.bat -- download the macOS payload onto the
REM  UNPLUGGED volume of your offline-installer drive.
REM
REM  Run this ON THE RYZEN PC, AFTER make-offline-usb.bat.
REM
REM  It uses fetch-macos-payload.py, which needs nothing but the Python
REM  standard library (no pip install, no requests), resumes an
REM  interrupted download, and verifies every file's size against
REM  Apple's own Content-Length.
REM
REM  Needs about 15.7 GB of free space on the UNPLUGGED volume.
REM ===================================================================
setlocal

set "TOOLS=%~dp0"

echo.
echo   Looking for the UNPLUGGED volume...
set "TARGET="
for /f "usebackq delims=" %%V in (`powershell -NoProfile -Command "Get-Volume ^| Where-Object { $_.FileSystemLabel -eq 'UNPLUGGED' } ^| ForEach-Object { $_.DriveLetter }"`) do set "TARGET=%%V:"

if "%TARGET%"=="" (
    echo.
    echo   No volume labelled UNPLUGGED was found.
    echo   Run make-offline-usb.bat first.
    echo.
    pause
    exit /b 1
)

echo   Found it: %TARGET%\
powershell -NoProfile -Command "Get-Volume -DriveLetter '%TARGET:~0,1%' | Format-List DriveLetter,FileSystemLabel,@{n='FreeGB';e={[math]::Round($_.SizeRemaining/1GB,1)}},@{n='SizeGB';e={[math]::Round($_.Size/1GB,1)}}"
echo.

where py >nul 2>nul
if not errorlevel 1 (
    py -3 "%TOOLS%fetch-macos-payload.py" "%TARGET%"
    set "RC=%errorlevel%"
    goto done
)

where python >nul 2>nul
if not errorlevel 1 (
    python "%TOOLS%fetch-macos-payload.py" "%TARGET%"
    set "RC=%errorlevel%"
    goto done
)

echo.
echo   Python 3 was not found. Install it from https://www.python.org/downloads/
echo   and tick "Add python.exe to PATH", then run this again.
echo.
pause
exit /b 1

:done
echo.
if not "%RC%"=="0" (
    echo   The download did not finish. Run this again - it resumes where
    echo   it stopped, it does not start over.
) else (
    echo   Done. The macOS payload is now on %TARGET%\
    echo.
    echo   It sits in the volume ROOT on purpose - UnPlugged.command looks for
    echo   InstallAssistant.pkg next to itself, so it finds it with no prompt.
    echo.
    echo   Next: boot the drive from the Ryzen PC, open Terminal in the
    echo   macOS recovery environment, and run:
    echo.
    echo       %TARGET%\UnPlugged.command
    echo.
)
echo.
pause
exit /b %RC%
