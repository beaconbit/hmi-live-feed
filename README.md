# Screenshot Capture Server

Receives JPEG screenshots via HTTP POST from `ffmpeg` and saves them to disk with incremental numbering.

## Architecture

```
ffmpeg (Windows/Linux)
    └── MJPEG image pipe → curl POST → HTTP server (port 1234)
                                          └── Save as incremental JPEG files in /opt/posting/screenshots/
```

## Components

### 1. Go HTTP Server (`frame-server`)
- Listens on HTTP port `1234`
- Accepts POST requests to `/frame` with Content-Type `image/jpeg`
- Saves each image with sequential numbering (`001.jpg`, `002.jpg`, ...)
- Maintains counter in `/var/lib/streaming/counter.txt`

### 2. Control Scripts
- `start‑streaming.sh` – Starts the screenshot server as `streamuser`
- `stop‑streaming.sh` – Stops the screenshot server

## Toolchain

- **Go** – HTTP server runtime
- **ffmpeg** – Screen capture and JPEG encoding
- **curl** – HTTP client for sending images

## Quick Start

```bash
cd /opt/posting
./start‑streaming.sh
```

Server will listen on `http://localhost:1234/frame`. It is also accessible via `http://frame.aucklandweb.com/frame` through Caddy proxy.

## Sending Screenshots (Windows)

### Quick Command (ffmpeg + curl pipeline)
```bash
# Capture screen and send JPEG frames via curl (recommended)
ffmpeg -f gdigrab -framerate 1 -i desktop -vcodec mjpeg -f image2pipe - | curl -X POST http://frame.aucklandweb.com/frame --data-binary @- -H "Content-Type: image/jpeg"
```

### Ready-to-Use Scripts
For convenience, use the scripts in the `examples/` directory:

| Script | Description | Compatibility | Download Size |
|--------|-------------|---------------|---------------|
| `capture_better.bat` | **Best**: Auto-detects best method, supports JPEG/PNG | Windows XP, 7, 8, 10, 11 | 0KB (PowerShell) or ~500KB |
| `single_screenshot.ps1` | PowerShell script using .NET only | Windows 7+ with PowerShell | 0KB (if .NET installed) |
| `capture_simple.bat` | Uses NirCmd (180KB) or PowerShell | Windows XP, 7, 10, 11 | ~500KB total |
| `capture_and_upload.bat` | Uses ffmpeg + curl | Windows 98, XP, 7, 10, 11 | ~50MB total |

**For simplest setup (Windows 7+):** Use `capture_better.bat` - no downloads needed if PowerShell works.

**For Windows XP:** Use `capture_better.bat` with NirCmd + curl (~500KB total).

**Note:** Server now accepts both JPEG (`image/jpeg`) and PNG (`image/png`) formats.

**Note:** Direct HTTP POST from ffmpeg is not supported due to protocol limitations. Use the curl pipeline or provided scripts.

## Control Scripts

| Script | Purpose |
|--------|---------|
| `start‑streaming.sh` | Starts screenshot server |
| `stop‑streaming.sh`  | Stops screenshot server |

## Logs & PIDs

- Logs: `/var/log/streaming/screenshot-server.log`
- PID files: `/var/run/streaming/screenshot-server.pid`
- Screenshots: `/opt/posting/screenshots/`
- Counter: `/var/lib/streaming/counter.txt`

## Notes

- The server runs as the `streamuser` system account.
- Port `1234` must be free.
- Each image must be a valid JPEG file (Content-Type: `image/jpg` or `image/jpeg`).
- Images are saved with three‑digit zero‑padded numbering.# hmi-live-feed
