#!/bin/sh

set -eu

ROOT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
PID_FILE="$ROOT_DIR/.server.pid"
LOG_FILE="$ROOT_DIR/server.log"
TCP_PORT=9001

follow_logs() {
  touch "$LOG_FILE"
  echo "following logs from $LOG_FILE"
  echo "press Ctrl-C to stop following logs; the service will keep running"
  tail -n 20 -f "$LOG_FILE"
}

if [ -f "$PID_FILE" ]; then
  PID=$(tr -d '[:space:]' < "$PID_FILE")
  if [ -n "$PID" ] && kill -0 "$PID" 2>/dev/null; then
    echo "flutter_socket_webrtc_server is already running (pid: $PID)"
    follow_logs
    exit 0
  fi
  echo "found stale pid file, removing it"
  rm -f "$PID_FILE"
fi

cd "$ROOT_DIR"
nohup node index.js >> "$LOG_FILE" 2>&1 &
PID=$!

COUNT=0
while [ "$COUNT" -lt 10 ]; do
  ACTUAL_PID=$(lsof -n -P -t -iTCP:"$TCP_PORT" -sTCP:LISTEN 2>/dev/null | awk 'NR==1 { print; exit }')
  if [ -n "${ACTUAL_PID:-}" ]; then
    echo "$ACTUAL_PID" > "$PID_FILE"
    echo "flutter_socket_webrtc_server started (pid: $ACTUAL_PID)"
    echo "log file: $LOG_FILE"
    follow_logs
    exit 0
  fi

  if ! kill -0 "$PID" 2>/dev/null; then
    echo "failed to start flutter_socket_webrtc_server"
    rm -f "$PID_FILE"
    exit 1
  fi

  COUNT=$((COUNT + 1))
  sleep 1
done

echo "failed to confirm flutter_socket_webrtc_server is listening on port $TCP_PORT"
rm -f "$PID_FILE"
exit 1
