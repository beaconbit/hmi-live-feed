@echo off
REM capture_simple.bat - Simplest screenshot capture and upload for Windows
REM Works on Windows XP, 7, 10, 11 with minimal dependencies
REM Primary method: NirCmd (180KB) or PowerShell (.NET) if available

setlocal enabledelayedexpansion

REM Set the target URL
set URL=https://frame.aucklandweb.com/frame

REM Create temporary filename
set TEMP_FILE=%TEMP%\screenshot.jpg

echo Attempting to capture screenshot...

REM Method 1: NirCmd (recommended - 180KB, works on Windows 2000+)
if exist "nircmd.exe" (
    echo Using NirCmd...
    nircmd.exe savescreenshot "%TEMP_FILE%"
    goto :check_file
)

REM Method 2: PowerShell (Windows 7+ with .NET)
powershell -command "& {Add-Type -AssemblyName System.Drawing; $b = New-Object System.Drawing.Bitmap([System.Windows.Forms.SystemInformation]::VirtualScreen.Width, [System.Windows.Forms.SystemInformation]::VirtualScreen.Height); $g = [System.Drawing.Graphics]::FromImage($b); $g.CopyFromScreen([System.Windows.Forms.SystemInformation]::VirtualScreen.X, [System.Windows.Forms.SystemInformation]::VirtualScreen.Y, 0, 0, $b.Size); $b.Save('%TEMP_FILE%', [System.Drawing.Imaging.ImageFormat]::Jpeg); $g.Dispose(); $b.Dispose()}" >nul 2>nul
if %errorlevel% equ 0 (
    goto :check_file
)

REM Method 3: ffmpeg (if user already has it)
ffmpeg -f gdigrab -i desktop -frames:v 1 -q:v 2 "%TEMP_FILE%" -y >nul 2>nul
if %errorlevel% equ 0 (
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
echo 2. FFMPEG (50MB+):
echo    Download: https://ffmpeg.org/download.html
echo    Extract ffmpeg.exe to this directory or add to PATH
echo.
echo Then run this script again.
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
curl --version >nul 2>nul
if %errorlevel% equ 0 (
    curl -X POST "%URL%" -H "Content-Type: image/jpeg" --data-binary "@%TEMP_FILE%"
    goto :cleanup
)

REM Try PowerShell WebClient
powershell -command "& {$wc = New-Object System.Net.WebClient; $wc.Headers.Add('Content-Type', 'image/jpeg'); $wc.UploadFile('%URL%', 'POST', '%TEMP_FILE%'); $wc.Dispose()}" >nul 2>nul
if %errorlevel% equ 0 (
    echo Uploaded via PowerShell.
    goto :cleanup
)

echo.
echo ERROR: No upload method available.
echo.
echo Please download ONE of these:
echo.
echo 1. CURL (Recommended):
echo    Download: https://curl.se/windows/
echo    Extract curl.exe to this directory
echo.
echo 2. Or ensure PowerShell/.NET is available (Windows 7+)
echo.
pause
exit /b 1

:cleanup
del "%TEMP_FILE%" >nul 2>nul
echo.
echo Done.
pause