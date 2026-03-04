#!/bin/bash
# Stop screenshot server

STREAM_USER="streamuser"
PID_DIR="/var/run/streaming"

echo "Stopping screenshot server..."

# Kill by PID files
for service in screenshot-server; do
    PID_FILE="$PID_DIR/$service.pid"
    if [ -f "$PID_FILE" ]; then
        PID=$(cat "$PID_FILE")
        if kill -0 "$PID" 2>/dev/null; then
            echo "Killing $service (PID $PID)..."
            kill "$PID" 2>/dev/null
            sleep 1
            if kill -0 "$PID" 2>/dev/null; then
                kill -9 "$PID" 2>/dev/null
            fi
        fi
        rm -f "$PID_FILE"
    fi
done

# Clean up any remaining processes
pkill -u "$STREAM_USER" -f "frame-server" 2>/dev/null || true

echo "Screenshot server stopped."