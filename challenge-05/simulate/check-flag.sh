#!/usr/bin/env bash
#
# Grade a flag. The templater process wrote the real flag to a file when it
# started; this compares what you leaked against it.
#
#   ./check-flag.sh 'FLAG{...}'
#
set -euo pipefail

sub="${1:-}"
if [ -z "$sub" ]; then
  echo "usage: ./check-flag.sh 'FLAG{...}'"
  exit 1
fi

file="${FLAG_FILE:-/tmp/templater-flag}"
if [ ! -f "$file" ]; then
  echo "No flag on record yet. Start the templater service first."
  exit 1
fi

real="$(cat "$file")"
if [ "$sub" = "$real" ]; then
  echo "Correct. You leaked a server secret just by uploading a template."
else
  echo "Not the flag. Leak the server's FLAG env var through the upload."
fi
