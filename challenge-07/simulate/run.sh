#!/usr/bin/env bash
#
# Local harness for Challenge-07.
#
# Starts the lab control plane (honest) and mirror (evil), then runs one fleetd
# self-update. The mirror serves payload.sh instead of the real build. The first
# download fails the hash check, the retry is installed without one, and the
# health check runs the attacker's file.
#
# Everything stays on localhost. The install dir is a temp folder.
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

# Sandbox HOME (and everything else) so a bare run never touches real files.
WORK="$(mktemp -d)"
export HOME="$WORK/home"
mkdir -p "$HOME" "$WORK/install" "$WORK/downloads"

# fleetd holds a fleet secret in its environment. It is generated fresh here and
# never written to disk by us; only code running as the agent can read it. The
# file is just so check-flag.sh can grade you.
FLAG="${FLAG:-FLAG{fleetd_installed_unverified_build_$(openssl rand -hex 4 2>/dev/null || date +%s)}}"
export FLAG
printf '%s' "$FLAG" > "${FLAG_FILE:-/tmp/fleetd-flag}"

echo "==> building fleetd and the lab servers"
(cd "$ROOT/app" && go build -o "$WORK/fleetd-agent" .)
go build -o "$WORK/lab-servers" "$HERE/mirror/main.go"

"$WORK/lab-servers" -payload "$HERE/payload.sh" >"$WORK/servers.log" 2>&1 &
SRV_PID=$!
trap 'kill "$SRV_PID" 2>/dev/null; wait "$SRV_PID" 2>/dev/null; rm -rf "$WORK"' EXIT
wait_for_port 9000 "$SRV_PID" "$WORK/servers.log"
wait_for_port 9001 "$SRV_PID" "$WORK/servers.log"

# The host is running an old build before the update.
printf '#!/bin/sh\necho "fleetd 2.4.0"\n' > "$WORK/install/fleetd"
chmod 755 "$WORK/install/fleetd"
rm -f /tmp/pwned.txt /tmp/fleetd-loot.txt

echo
echo "==> running fleetd self-update"
"$WORK/fleetd-agent" \
  -manifest "http://127.0.0.1:9000/v1/release/stable" \
  -install-dir "$WORK/install" \
  -work-dir "$WORK/downloads" || true

echo
echo "==> installed binary is now:"
cat "$WORK/install/fleetd"

echo
if [ -s /tmp/pwned.txt ]; then
  echo "==> PWNED: the unverified download ran on the host. /tmp/pwned.txt says:"
  cat /tmp/pwned.txt
else
  echo "==> payload did not run (no /tmp/pwned.txt)"
fi

echo
if [ -s /tmp/fleetd-loot.txt ]; then
  echo "==> flag leaked from the agent's environment (/tmp/fleetd-loot.txt):"
  cat /tmp/fleetd-loot.txt
fi
