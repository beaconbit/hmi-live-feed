@echo off
REM capture_better.bat - Better screenshot capture for Windows
REM Automatically uses best available method
REM Server now accepts both JPEG and PNG

setlocal enabledelayedexpansion

set URL=https://frame.aucklandweb.com/frame
set TEMP_DIR=%TEMP%
set RAND=%RANDOM%

echo ========================================
echo Screenshot Capture Tool
echo ========================================

REM Method 1: PowerShell (Windows 7+ - NO DOWNLOADS NEEDED)
echo.
echo Trying PowerShell (Windows 7+)...
powershell -command "exit 0" >nul 2>nul
if %errorlevel% equ 0 (
    echo PowerShell is available.
    set TEMP_FILE=%TEMP_DIR%\screenshot_%RAND%.jpg
    echo Capturing with PowerShell...
    powershell -command "& {Add-Type -AssemblyName System.Drawing; $b = New-Object System.Drawing.Bitmap([System.Windows.Forms.SystemInformation]::VirtualScreen.Width, [System.Windows.Forms.SystemInformation]::VirtualScreen.Height); $g = [System.Drawing.Graphics]::FromImage($b); $g.CopyFromScreen([System.Windows.Forms.SystemInformation]::VirtualScreen.X, [System.Windows.Forms.SystemInformation]::VirtualScreen.Y, 0, 0, $b.Size); $b.Save('%TEMP_FILE%', [System.Drawing.Imaging.ImageFormat]::Jpeg); $g.Dispose(); $b.Dispose(); Write-Host 'Screenshot saved'}"
    
    if exist "%TEMP_FILE%" (
        echo Uploading JPEG...
        call :upload "%TEMP_FILE%" "image/jpeg"
        goto :end
    )
)

REM Method 2: NirCmd (if downloaded - 180KB)
echo.
echo Trying NirCmd...
if exist "nircmd.exe" (
    echo NirCmd found.
    set TEMP_FILE=%TEMP_DIR%\screenshot_%RAND%.png
    echo Capturing with NirCmd...
    nircmd.exe savescreenshot fullscreen "%TEMP_FILE%"
    
    if exist "%TEMP_FILE%" (
        echo Uploading PNG...
        call :upload "%TEMP_FILE%" "image/png"
        goto :end
    )
)

REM Method 3: ffmpeg (if already installed)
echo.
echo Trying ffmpeg...
ffmpeg -version >nul 2>nul
if %errorlevel% equ 0 (
    echo ffmpeg found.
    set TEMP_FILE=%TEMP_DIR%\screenshot_%RAND%.jpg
    echo Capturing with ffmpeg...
    ffmpeg -f gdigrab -i desktop -frames:v 1 -q:v 2 "%TEMP_FILE%" -y
    
    if exist "%TEMP_FILE%" (
        echo Uploading JPEG...
        call :upload "%TEMP_FILE%" "image/jpeg"
        goto :end
    )
)

REM No automatic method found
echo.
echo ========================================
echo NO AUTOMATIC CAPTURE METHOD FOUND
echo ========================================
echo.
echo Please use ONE of these options:
echo.
echo OPTION 1: PowerShell (Windows 7+)
echo   - No downloads needed if PowerShell works
echo   - Run manually: powershell -File single_screenshot.ps1
echo.
echo OPTION 2: NirCmd + curl (Recommended - ~500KB total)
echo   1. Download NirCmd (180KB): https://www.nirsoft.net/utils/nircmd.html
echo   2. Download curl (~300KB): https://curl.se/windows/
echo   3. Extract nircmd.exe and curl.exe to this folder
echo   4. Run this script again
echo.
echo OPTION 3: Manual method
echo   1. Press 'Print Screen' key
echo   2. Open Paint (mspaint.exe)
echo   3. Press Ctrl+V to paste
echo   4. Save as JPEG to: %TEMP_DIR%\screenshot.jpg
echo   5. Upload manually using instructions below
echo.
goto :upload_help

:upload
set FILE=%~1
set CONTENT_TYPE=%~2

echo Uploading %FILE% as %CONTENT_TYPE%...

REM Try curl first
curl --version >nul 2>nul
if %errorlevel% equ 0 (
    curl -X POST "%URL%" -H "Content-Type: %CONTENT_TYPE%" --data-binary "@%FILE%"
    if %errorlevel% equ 0 (
        echo Upload successful via curl.
        del "%FILE%" >nul 2>nul
        goto :end
    )
)

REM Try PowerShell WebClient
powershell -command "exit 0" >nul 2>nul
if %errorlevel% equ 0 (
    echo Trying PowerShell upload...
    powershell -command "& {$wc = New-Object System.Net.WebClient; $wc.Headers.Add('Content-Type', '%CONTENT_TYPE%'); try {$wc.UploadFile('%URL%', 'POST', '%FILE%'); Write-Host 'Upload successful via PowerShell'} catch {Write-Host 'PowerShell upload failed: ' $_.Exception.Message; exit 1}}"
    if %errorlevel% equ 0 (
        del "%FILE%" >nul 2>nul
        goto :end
    )
)

echo Upload failed. Keeping file: %FILE%
goto :upload_help

:upload_help
echo.
echo ========================================
echo MANUAL UPLOAD REQUIRED
echo ========================================
echo.
echo 1. Open browser to: https://reqbin.com/post-online
echo 2. Set method to POST
echo 3. URL: %URL%
echo 4. Content-Type: %CONTENT_TYPE%
echo 5. Upload file: %FILE%
echo.
echo OR use curl manually:
echo curl -X POST "%URL%" -H "Content-Type: %CONTENT_TYPE%" --data-binary "@%FILE%"
echo.
pause
exit /b 1

:end
echo.
echo ========================================
echo Done! Screenshot uploaded successfully.
echo ========================================
echo.
pause
exit /b 0