@echo off
REM ===================================================================
REM  seed-app-cache.bat -- put a 1401 dependency cache on this PC so
REM  the 1401 app can run with NO internet connection.
REM
REM  Usage:  seed-app-cache.bat <folder that contains history.json>
REM
REM  Where the cache comes from: a machine where the 1401 app has
REM  already run once with a network. On Windows the app keeps it at:
REM
REM     %LOCALAPPDATA%\NullMoth\1401\OCK_Files
REM
REM  Copy that whole folder to a USB stick (or a shared folder), carry
REM  it to the Ryzen PC, and run this script there.
REM
REM  The app checks each cached file against the SHA-256 it expects and
REM  skips the download when it matches - so once the cache is seeded
REM  and valid, the app no longer needs the network for its dependencies.
REM ===================================================================
setlocal

set "SRC=%~1"
if "%SRC%"=="" (
    echo.
    echo   Usage:  seed-app-cache.bat ^<folder containing history.json^>
    echo.
    echo   The folder is the 1401 dependency cache, normally at:
    echo     %%LOCALAPPDATA%%\NullMoth\1401\OCK_Files
    echo.
    pause
    exit /b 1
)

if not exist "%SRC%\history.json" (
    echo.
    echo   ERROR: no history.json in "%SRC%"
    echo   That does not look like a 1401 dependency cache.
    echo.
    pause
    exit /b 1
)

set "DST=%LOCALAPPDATA%\NullMoth\1401\OCK_Files"

echo.
echo   Copying the cache into place:
echo     from  %SRC%
echo     to    %DST%
echo.

if not exist "%DST%" mkdir "%DST%"
xcopy "%SRC%\*" "%DST%\" /E /I /Y /Q /T >nul
if errorlevel 1 (
    echo   ERROR: the copy failed.
    echo.
    pause
    exit /b 1
)

echo   Done. The 1401 app should now find its dependencies already
echo   downloaded and skip the network for them.
echo.
echo   Note: the app still needs the network the first time it runs
echo   on a machine if the cache is incomplete or a file does not match
echo   its expected SHA-256. Watch for "already downloaded" in its
echo   output - that is the confirmation it worked.
echo.
pause
exit /b 0
