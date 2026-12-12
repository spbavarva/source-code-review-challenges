#!/usr/bin/env bash
#
# Local harness for Challenge-06.
#
# Starts the gatekeeper API, then runs forge.sh to send a hand-forged admin
# token. Because the service never verifies the signature, the forged token is
# accepted and the caller gets admin access.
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
ROOT="$(cd "$HERE/.." && pwd)"

# Sandbox HOME so the lab never touches real dotfiles when run as a bare script.
export HOME="$(mktemp -d)"

OUT="$ROOT/app/out"
if [ ! -e "$OUT/Server.class" ]; then
  echo "==> compiling the gatekeeper service"
  mkdir -p "$OUT"
  javac -d "$OUT" "$ROOT/app/src"/*.java
fi

echo "==> starting the gatekeeper service on 127.0.0.1:8080"
java -cp "$OUT" Server >"$HOME/server.log" 2>&1 &
SRV_PID=$!
trap 'kill "$SRV_PID" 2>/dev/null || true' EXIT
wait_for_port 8080 "$SRV_PID" "$HOME/server.log"

bash "$HERE/forge.sh"
