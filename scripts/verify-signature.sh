#!/bin/bash
# Checks what Gatekeeper will check on a downloaded copy: a valid Developer ID signature with the hardened runtime,
# and a stapled notarisation ticket. Usage: scripts/verify-signature.sh <app or dmg>...
set -euo pipefail
for f in "$@"; do
  echo "== $(basename "$f")"
  if [[ -d "$f" ]]; then
    codesign --verify --deep --strict --verbose=2 "$f"
    codesign -dv "$f" 2>&1 | grep -E '^(Authority=Developer ID Application|TeamIdentifier|flags=.*runtime)'
    spctl -a -vv -t exec "$f"
  else
    codesign --verify --verbose=2 "$f"
    spctl -a -vv -t open --context context:primary-signature "$f"
  fi
  xcrun stapler validate "$f"
done
