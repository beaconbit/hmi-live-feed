#!/bin/bash
# Start screenshot server as streamuser
# Run as root or with sudo privileges

set -e

STREAM_USER="streamuser"
STREAM_DIR="/opt/posting"
LOG_DIR="/var/log/streaming"
PID_DIR="/var/run/streaming"
SCREENSHOT_DIR="/opt/posting/screenshots"

# Create directories
mkdir -p "$LOG_DIR" "$PID_DIR" "$SCREENSHOT_DIR" /var/lib/streaming /opt/posting/analysis
chown "$STREAM_USER:$STREAM_USER" "$LOG_DIR" "$PID_DIR" "$SCREENSHOT_DIR" /var/lib/streaming /opt/posting/analysis

# Load API key from .env file if it exists
if [ -f "$STREAM_DIR/.env" ]; then
    echo "Loading environment variables from $STREAM_DIR/.env"
    # Use grep to extract OCR_SPACE_API_KEY value, handling comments and whitespace
    OCR_SPACE_API_KEY=$(grep -E '^OCR_SPACE_API_KEY=' "$STREAM_DIR/.env" | cut -d= -f2- | sed 's/^"//;s/"$//')
    if [ -n "$OCR_SPACE_API_KEY" ]; then
        export OCR_SPACE_API_KEY
        echo "OCR_SPACE_API_KEY loaded from .env"
    else
        echo "Warning: OCR_SPACE_API_KEY not found in .env file"
    fi
else
    echo "Warning: .env file not found at $STREAM_DIR/.env"
fi

echo "Starting screenshot server as user $STREAM_USER..."

# Kill any existing processes
"$STREAM_DIR/stop-streaming.sh" 2>/dev/null || true

# Start Go HTTP server (listens on port 1234)
echo "Starting screenshot server (port 1234)..."
sudo -u "$STREAM_USER" OCR_SPACE_API_KEY="$OCR_SPACE_API_KEY" "$STREAM_DIR/frame-server-new" > "$LOG_DIR/screenshot-server.log" 2>&1 &
echo $! > "$PID_DIR/screenshot-server.pid"

# Wait a moment for server to start
sleep 2

# Check status
echo ""
echo "=== Screenshot Server Status ==="
echo "Server PID: $(cat "$PID_DIR/screenshot-server.pid" 2>/dev/null || echo 'Not running')"
echo ""
echo "Logs:"
echo "  Screenshot server: $LOG_DIR/screenshot-server.log"
echo ""
echo "Access:"
echo "  Upload endpoint: http://localhost:1234/frame"
echo "  Screenshots saved to: $SCREENSHOT_DIR"
echo ""
echo "To stop server: $STREAM_DIR/stop-streaming.sh"
