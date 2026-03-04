@echo off
REM capture_simple.bat - Simplest screenshot capture and upload for Windows
REM Works on Windows XP, 7, 10, 11 with minimal dependencies
REM Primary method: NirCmd (180KB) or PowerShell (.NET) if available

setlocal enabledelayedexpansion

REM Set the target URL
set URL=https://frame.aucklandweb.com/frame

REM Create temporary filename
set TEMP_FILE=C:\Users\peter\Documents\screenshot.jpg

echo Attempting to capture screenshot...

REM Method 1: NirCmd (recommended - 180KB, works on Windows 2000+)
if exist "nircmd.exe" (
    echo Using NirCmd...
    nircmd.exe savescreenshot fullscreen "%TEMP_FILE:.jpg=.png%" convertimage "%TEMP_FILE:.jpg=.png%" "%TEMP_FILE%" execmd del "%TEMP_FILE:.jpg=.png%"
    goto :check_file
)

REM No capture method found
echo.
echo ERROR: No screenshot capture method available.
echo.
echo Please download ONE of these tools:
echo.
echo 1. NIRCMD (Recommended - 180KB):
echo    Download: https://www.nirsoft.net/utils/nircmd.html
echo    Extract nircmd.exe to this directory
echo.
pause
exit /b 1

:check_file
if not exist "%TEMP_FILE%" (
    echo Screenshot file not created.
    pause
    exit /b 1
)

echo Screenshot captured: %TEMP_FILE%

REM Upload with available method
echo Uploading...

REM Try curl first
curl -X POST "%URL%" -H "Content-Type: image/jpeg" --data-binary "@%TEMP_FILE%"
goto :cleanup

echo.
echo ERROR: No upload method available.
echo.
echo Please download ONE of these:
echo.
echo 1. CURL (Recommended):
echo    Download: https://curl.se/windows/
echo    Extract curl.exe to this directory
echo.
pause
exit /b 1

:cleanup
echo.
echo Done.
pause

