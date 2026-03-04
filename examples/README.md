# Screenshot Capture Scripts for Windows

This directory contains scripts to capture screenshots and upload them to `frame.aucklandweb.com/frame`.

## Scripts

### `capture_better.bat` (New - Best for most users)
- **Compatibility**: Windows XP, 7, 8, 10, 11
- **Requirements**: Automatically uses best available method:
  - **PowerShell** (Windows 7+): No downloads needed
  - **NirCmd + curl**: ~500KB total if PowerShell unavailable
  - **ffmpeg**: If already installed (50MB+)
- **Usage**: Double-click the batch file
- **Features**:
  - Smart detection of available tools
  - Supports both JPEG (PowerShell/ffmpeg) and PNG (NirCmd)
  - Clear error messages and instructions
  - Server accepts both JPEG and PNG formats

### `capture_simple.bat` (Previous version)
- **Compatibility**: Windows XP, 7, 10, 11
- **Requirements**: One of:
  - `nircmd.exe` (180KB) + `curl.exe` (or PowerShell for upload)
  - `ffmpeg.exe` (50MB+) + `curl.exe`
  - PowerShell (Windows 7+) for both capture and upload
- **Usage**: Double-click the batch file

### `single_screenshot.ps1` (PowerShell - No extra downloads on Windows 7+)
- **Compatibility**: Windows 7+ with PowerShell 2.0+ and .NET
- **Requirements**: PowerShell only (no extra downloads if .NET installed)
- **Usage**: Run in PowerShell (may require execution policy adjustment)
- **Note**: Most Windows 7+ systems have .NET Framework installed

### `capture_and_upload.bat` (Legacy ffmpeg version)
- **Compatibility**: Windows 98, XP, 7, 10, 11
- **Requirements**: `ffmpeg.exe` and `curl.exe` in PATH or same directory
- **Usage**: Double-click the batch file
- **Note**: ffmpeg is ~50MB; consider `capture_simple.bat` for smaller footprint

## Setting Up Tools

### For `capture_simple.bat` (Recommended)
**Minimal setup (NirCmd + curl):**
1. Download tools:
   - **NirCmd** (180KB): https://www.nirsoft.net/utils/nircmd.html
   - **curl** (~300KB): https://curl.se/windows/ (choose "Without SSL" for older Windows)
2. Extract `nircmd.exe` and `curl.exe` into the same directory as `capture_simple.bat`
3. Double-click `capture_simple.bat`

**Alternative (PowerShell only - Windows 7+):**
1. No downloads needed if PowerShell and .NET are installed
2. Run `single_screenshot.ps1` or `capture_simple.bat` (will use PowerShell)

**Alternative (ffmpeg + curl):**
1. Download:
   - **ffmpeg** (50MB+): https://ffmpeg.org/download.html
   - **curl**: https://curl.se/windows/
2. Extract both executables to script directory
3. Run `capture_simple.bat` or `capture_and_upload.bat`

### For `single_screenshot.ps1` (Windows 7+)
1. Ensure PowerShell execution is allowed:
   ```powershell
   Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
   ```
2. Run script:
   ```powershell
   powershell -ExecutionPolicy Bypass -File single_screenshot.ps1
   ```

## Testing

To verify your setup:
```cmd
ffmpeg -version
curl --version
```

## Troubleshooting

### Windows XP/98 Issues
- Use older static builds of ffmpeg (e.g., Zeranoe builds)
- For curl, use the "Without SSL" version if HTTPS fails
- Ensure `gdigrab` is supported (Windows XP SP3+)

### Permission Issues
- Run as Administrator if screen capture is blocked
- Disable antivirus/firewall temporarily for testing

### Network Issues
- Verify `frame.aucklandweb.com` is accessible: `ping frame.aucklandweb.com`
- Check if HTTPS traffic is allowed (port 443)

## Alternative: Continuous Capture

For continuous screenshot capture (e.g., every 5 seconds), create a loop:

```batch
:loop
call capture_and_upload.bat
timeout /t 5 /nobreak >nul
goto loop
```

## Notes
- Screenshots are saved server-side as `001.jpg`, `002.jpg`, etc.
- The server accepts `Content-Type: image/jpeg`
- Maximum file size: 10 MB
- Images overwrite previous ones with same number (counter increments)