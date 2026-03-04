Screenshot Server Setup
========================

This setup receives JPEG screenshots via HTTP POST from ffmpeg and saves them to disk with incremental numbering.

Components:
-----------
1. Go HTTP server (frame-server) - listens on HTTP port 1234, saves images to /opt/posting/screenshots/
2. Control scripts - start/stop the server

All processes run as user 'streamuser'.

Files:
------
/opt/posting/
├── main.go            # Go HTTP server source
├── frame-server       # Compiled server binary
├── start-streaming.sh # Start server
├── stop-streaming.sh  # Stop server
└── examples/          # Client scripts for Windows
    ├── capture_and_upload.bat
    ├── single_screenshot.ps1
    └── README.md

Logs: /var/log/streaming/
PIDs: /var/run/streaming/
Screenshots: /opt/posting/screenshots/
Counter: /var/lib/streaming/counter.txt

Usage:
------
Start server (as root or with sudo):
  cd /opt/posting
  ./start-streaming.sh

Stop server:
  cd /opt/posting
  ./stop-streaming.sh

Access:
-------
- Upload endpoint: http://localhost:1234/frame

Source screenshot command (Windows):
ffmpeg -f gdigrab -framerate 1 -i desktop -vcodec mjpeg -f image2pipe - | curl -X POST http://frame.aucklandweb.com/frame --data-binary @- -H "Content-Type: image/jpeg"

Note: Direct HTTP POST from ffmpeg is not supported. Use curl pipeline.
Server accepts both JPEG (image/jpeg) and PNG (image/png) formats.

Ready-to-use scripts are in /opt/posting/examples/:
- capture_better.bat (Best: auto-detects method, supports JPEG/PNG, Windows XP+)
- single_screenshot.ps1 (Windows 7+, PowerShell only, no extra downloads)
- capture_simple.bat (Windows XP/7/10/11, uses NirCmd+curl or PowerShell)
- capture_and_upload.bat (Windows 98/XP/7/10/11, requires ffmpeg+curl ~50MB)

Notes:
------
- Each image must have Content-Type: image/jpg or image/jpeg.
- Images are saved as 001.jpg, 002.jpg, etc.
- The counter persists across server restarts.
- Port 1234 must be free.