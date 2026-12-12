#!/usr/bin/env bash
#
# Local harness for Challenge-05.
#
# Starts the vulnerable templater service, then runs exploit.py to upload a
# malicious YAML template. Because the service parses it with an unsafe loader,
# the command in payload.yml runs on the server during parsing.
#
# Everything stays on localhost.
set -euo pipefail

# Wait until a local service answers on PORT (up to 15s). If it dies or never
# answers, show its log and stop, instead of guessing with a fixed sleep.
wait_for_port() {
  local port="$1" pid="$2" log="${3:-}"
  for _ in $(seq 1 30); do
    if (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null; then return 0; fi
    kill -0 "$pid" 2>/dev/null || break
    sleep 0.5
  done
  echo "!! the service on port $port did not start."
  [ -n "$log" ] && [ -f "$log" ] && { echo "--- its output ---"; cat "$log"; }
  exit 1
}

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP="$(cd "$HERE/../app" && pwd)"
WORK="$(mktemp -d)"

# Sandbox HOME into the throwaway dir so the lab never touches real dotfiles
# when run as a bare script outside Docker.
export HOME="$WORK/home"
mkdir -p "$HOME"
export TEMPLATE_DIR="$WORK/templates"

cleanup() {
  rm -rf "$WORK"
  rm -f /tmp/pwned.txt
  [ -n "${APP_PID:-}" ] && kill "$APP_PID" 2>/dev/null || true
}
trap cleanup EXIT

rm -f /tmp/pwned.txt

echo "==> starting the vulnerable templater service on 127.0.0.1:5000"
python3 "$APP/app.py" >"$WORK/app.log" 2>&1 &
APP_PID=$!
wait_for_port 5000 "$APP_PID" "$WORK/app.log"

python3 "$HERE/exploit.py"
