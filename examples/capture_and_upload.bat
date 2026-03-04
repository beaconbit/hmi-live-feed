@echo off
REM capture_and_upload.bat - Capture a screenshot and upload to frame.aucklandweb.com
REM Works on Windows 98, XP, 7, 10, 11
REM Requires: ffmpeg.exe and curl.exe in PATH or same directory

setlocal enabledelayedexpansion

REM Set the target URL (HTTPS via Cloudflare)
set URL=https://frame.aucklandweb.com/frame

REM Check for ffmpeg (compatible with Windows 98)
ffmpeg -version >nul 2>nul
if errorlevel 1 (
    echo ffmpeg not found in PATH.
    echo Please download ffmpeg from https://ffmpeg.org/download.html
    echo Extract ffmpeg.exe and place it in this directory or add to PATH.
    goto :error
)

REM Check for curl
curl --version >nul 2>nul
if errorlevel 1 (
    echo curl not found in PATH.
    echo Please download curl from https://curl.se/windows/
    echo Extract curl.exe and place it in this directory or add to PATH.
    goto :error
)

REM Generate a temporary JPEG filename
REM Use random number if available (Windows 2000+), otherwise use time
set TMP_NAME=screenshot
if not "%RANDOM%"=="%RANDOM%" (
    set TMP_NAME=screenshot_%RANDOM%
) else (
    REM Fallback: use time with colons removed
    set TMP_TIME=%time::=%
    set TMP_TIME=%TMP_TIME: =%
    set TMP_NAME=screenshot_%TMP_TIME%
)
set TEMP_FILE=%TEMP%\%TMP_NAME%.jpg

echo Capturing screenshot...
REM Capture entire desktop using ffmpeg's gdigrab
REM -f gdigrab: Windows screen capture
REM -i desktop: capture entire desktop
REM -frames:v 1: capture only one frame
REM -q:v 2: quality factor (2-31, lower is better)
ffmpeg -f gdigrab -i desktop -frames:v 1 -q:v 2 "%TEMP_FILE%" -y

if %errorlevel% neq 0 (
    echo Failed to capture screenshot with ffmpeg.
    goto :error
)

REM Check if file was created
if not exist "%TEMP_FILE%" (
    echo Screenshot file not created.
    goto :error
)

echo Uploading screenshot...
REM Upload the JPEG file via curl
curl -X POST "%URL%" -H "Content-Type: image/jpeg" --data-binary "@%TEMP_FILE%"

if %errorlevel% neq 0 (
    echo Upload failed.
    goto :error
)

echo Screenshot uploaded successfully.

REM Clean up temporary file
del "%TEMP_FILE%" >nul 2>nul

exit /b 0

:error
echo.
echo Troubleshooting:
echo 1. Ensure ffmpeg and curl are available (try 'ffmpeg -version' and 'curl --version')
echo 2. On Windows XP/98, you may need to download static builds:
echo    - ffmpeg: https://ffmpeg.zeranoe.com/builds/ (choose "static")
echo    - curl: https://curl.se/windows/ (choose "Without SSL" for older Windows)
echo 3. Place ffmpeg.exe and curl.exe in this directory and run again.
echo.
pause
exit /b 1