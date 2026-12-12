#!/usr/bin/env bash
#
# Grade a flag. The harness generated the agent's secret and recorded it; this
# compares what your implant leaked against it.
#
#   ./check-flag.sh 'FLAG{...}'
#
set -euo pipefail

sub="${1:-}"
if [ -z "$sub" ]; then
  echo "usage: ./check-flag.sh 'FLAG{...}'"
  exit 1
fi

file="${FLAG_FILE:-/tmp/fleetd-flag}"
if [ ! -f "$file" ]; then
  echo "No flag on record yet. Run simulate/run.sh first (it sets the secret)."
  exit 1
fi

real="$(cat "$file")"
if [ "$sub" = "$real" ]; then
  echo "Correct. An unverified build ran as the agent and leaked its secret."
else
  echo "Not the flag. Capture it from /tmp/fleetd-loot.txt after the update runs."
fi
