#!/usr/bin/env bash
#
# Token workshop: the plumbing so you do not have to encode anything by hand.
#
# A JWT is three base64url parts joined by dots: header.payload.signature.
# This tool lets you look inside a token and build your own, so you can focus
# on the one thing that matters here: what the payload says.
#
#   ./workshop.sh decode <token>
#       Show the header and payload JSON of a token (e.g. the one you got from
#       logging in). Handy to see the claims the server will read.
#
#   ./workshop.sh forge '<payload-json>'
#       Build a token from a payload you write. The signature is a placeholder,
#       because you are not supposed to be able to sign. Example:
#       ./workshop.sh forge '{"sub":"alice","role":"user"}'
#
set -euo pipefail

# base64url encode stdin (no padding), portable across GNU and BSD base64.
b64url_enc() { base64 | tr -d '\n' | tr '+/' '-_' | tr -d '='; }

# base64url decode a single part: restore +/ and re-pad to a multiple of 4.
b64url_dec() {
  local s="$1"
  s="${s//-/+}"; s="${s//_//}"
  while [ $(( ${#s} % 4 )) -ne 0 ]; do s="${s}="; done
  printf '%s' "$s" | base64 -d 2>/dev/null
}

cmd="${1:-}"

case "$cmd" in
  decode)
    token="${2:?usage: ./workshop.sh decode <token>}"
    IFS='.' read -r h p s <<< "$token"
    echo "header : $(b64url_dec "$h")"
    echo "payload: $(b64url_dec "$p")"
    echo "signature (3rd part): $s"
    ;;
  forge)
    payload="${2:?usage: ./workshop.sh forge '<payload-json>'}"
    header='{"alg":"HS256","typ":"JWT"}'
    h=$(printf '%s' "$header"  | b64url_enc)
    p=$(printf '%s' "$payload" | b64url_enc)
    # We do not know the signing secret, so we cannot produce a real signature.
    # We put a placeholder here and see whether the server cares.
    sig="not-a-real-signature"
    echo "$h.$p.$sig"
    ;;
  *)
    echo "usage:"
    echo "  ./workshop.sh decode <token>"
    echo "  ./workshop.sh forge '<payload-json>'"
    exit 1
    ;;
esac
