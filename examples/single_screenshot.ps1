# single_screenshot.ps1
# Capture a screenshot using .NET and upload via curl or .NET WebClient
# Works on Windows 7+ with PowerShell 2.0+

param(
    [string]$Url = "https://frame.aucklandweb.com/frame",
    [int]$Quality = 90
)

# Function to capture screenshot using .NET
function Capture-Screenshot {
    param([string]$FilePath, [int]$Quality = 90)
    
    Add-Type -AssemblyName System.Drawing
    $screen = [System.Windows.Forms.SystemInformation]::VirtualScreen
    $bitmap = New-Object System.Drawing.Bitmap $screen.Width, $screen.Height
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.CopyFromScreen($screen.X, $screen.Y, 0, 0, $bitmap.Size)
    
    # Create encoder parameters for JPEG quality
    $encoderParams = New-Object System.Drawing.Imaging.EncoderParameters(1)
    $encoderParams.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter (
        [System.Drawing.Imaging.Encoder]::Quality, $Quality
    )
    
    # Get JPEG codec
    $jpegCodec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | 
        Where-Object { $_.MimeType -eq 'image/jpeg' }
    
    # Save image
    $bitmap.Save($FilePath, $jpegCodec, $encoderParams)
    $graphics.Dispose()
    $bitmap.Dispose()
    
    return $FilePath
}

# Main execution
try {
    Write-Host "Capturing screenshot..." -ForegroundColor Cyan
    
    # Create temporary file
    $timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
    $tempFile = Join-Path $env:TEMP "screenshot_$timestamp.jpg"
    
    # Capture screenshot
    Capture-Screenshot -FilePath $tempFile -Quality $Quality
    
    if (-not (Test-Path $tempFile)) {
        Write-Host "Failed to create screenshot file." -ForegroundColor Red
        exit 1
    }
    
    $fileSize = (Get-Item $tempFile).Length
    Write-Host "Screenshot saved: $tempFile ($fileSize bytes)" -ForegroundColor Green
    
    # Upload using available method
    Write-Host "Uploading screenshot..." -ForegroundColor Cyan
    
    # Method 1: Use curl if available
    $curlAvailable = Get-Command curl -ErrorAction SilentlyContinue
    if ($curlAvailable) {
        Write-Host "Using curl..." -ForegroundColor Gray
        curl -X POST $Url -H "Content-Type: image/jpeg" --data-binary "@$tempFile" --fail --silent --show-error
        if ($LASTEXITCODE -eq 0) {
            Write-Host "Upload successful via curl." -ForegroundColor Green
        } else {
            Write-Host "curl upload failed, trying .NET method..." -ForegroundColor Yellow
            throw "curl failed"
        }
    } else {
        # Method 2: Use .NET WebClient
        Write-Host "Using .NET WebClient..." -ForegroundColor Gray
        $webClient = New-Object System.Net.WebClient
        $webClient.Headers.Add("Content-Type", "image/jpeg")
        $response = $webClient.UploadData($Url, "POST", [System.IO.File]::ReadAllBytes($tempFile))
        Write-Host "Upload successful via .NET WebClient." -ForegroundColor Green
        $webClient.Dispose()
    }
    
    # Clean up
    Remove-Item $tempFile -Force -ErrorAction SilentlyContinue
    Write-Host "Cleanup complete." -ForegroundColor Gray
    
} catch {
    Write-Host "Error: $_" -ForegroundColor Red
    Write-Host "`nTroubleshooting:" -ForegroundColor Yellow
    Write-Host "1. Ensure you have .NET Framework installed" -ForegroundColor Gray
    Write-Host "2. For PowerShell, run: Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned" -ForegroundColor Gray
    Write-Host "3. Install curl for better compatibility: https://curl.se/windows/" -ForegroundColor Gray
    Write-Host "4. Check network connectivity to $Url" -ForegroundColor Gray
    exit 1
}