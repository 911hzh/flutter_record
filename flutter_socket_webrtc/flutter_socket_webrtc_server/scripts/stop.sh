#!/bin/sh

set -eu

ROOT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
PID_FILE="$ROOT_DIR/.server.pid"

if [ ! -f "$PID_FILE" ]; then
  echo "flutter_socket_webrtc_server is not running (.server.pid not found)"
  exit 0
fi

PID=$(tr -d '[:space:]' < "$PID_FILE")

if [ -z "$PID" ]; then
  echo "pid file is empty, removing it"
  rm -f "$PID_FILE"
  exit 0
fi

if ! kill -0 "$PID" 2>/dev/null; then
  echo "process $PID is not running, removing stale pid file"
  rm -f "$PID_FILE"
  exit 0
fi

kill "$PID"

COUNT=0
while kill -0 "$PID" 2>/dev/null; do
  COUNT=$((COUNT + 1))
  if [ "$COUNT" -ge 10 ]; then
    echo "process $PID did not exit in time, sending SIGKILL"
    kill -9 "$PID" 2>/dev/null || true
    break
  fi
  sleep 1
done

rm -f "$PID_FILE"
echo "flutter_socket_webrtc_server stopped"
