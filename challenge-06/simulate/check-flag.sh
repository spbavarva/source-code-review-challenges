#!/usr/bin/env bash
#
# Grade a flag. The server wrote the real flag to a file when it started; this
# compares what you captured against it.
#
#   ./check-flag.sh 'FLAG{...}'
#
set -euo pipefail

sub="${1:-}"
if [ -z "$sub" ]; then
  echo "usage: ./check-flag.sh 'FLAG{...}'"
  exit 1
fi

file="${FLAG_FILE:-/tmp/gatekeeper-flag}"
if [ ! -f "$file" ]; then
  echo "No flag on record yet. Start the server first (it generates the flag)."
  exit 1
fi

real="$(cat "$file")"
if [ "$sub" = "$real" ]; then
  echo "Correct. You read the admin panel without ever signing a token."
else
  echo "Not the flag. Get the admin panel at /account and copy the flag line."
fi
