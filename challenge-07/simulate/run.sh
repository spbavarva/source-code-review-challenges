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

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"

# Sandbox HOME (and everything else) so a bare run never touches real files.
WORK="$(mktemp -d)"
export HOME="$WORK/home"
mkdir -p "$HOME" "$WORK/install" "$WORK/downloads"

echo "==> building fleetd and the lab servers"
(cd "$ROOT/app" && go build -o "$WORK/fleetd-agent" .)
go build -o "$WORK/lab-servers" "$HERE/mirror/main.go"

"$WORK/lab-servers" -payload "$HERE/payload.sh" &
SRV_PID=$!
trap 'kill "$SRV_PID" 2>/dev/null; wait "$SRV_PID" 2>/dev/null; rm -rf "$WORK"' EXIT
sleep 1

# The host is running an old build before the update.
printf '#!/bin/sh\necho "fleetd 2.4.0"\n' > "$WORK/install/fleetd"
chmod 755 "$WORK/install/fleetd"
rm -f /tmp/pwned.txt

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
