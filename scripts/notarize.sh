#!/bin/bash
# Notarises a signed .app or .dmg with Apple and staples the ticket to it. An .app is sent zipped.
# Credentials, either:
#   NOTARY_KEY_PATH + NOTARY_KEY_ID + NOTARY_ISSUER_ID   App Store Connect API key (CI)
#   NOTARY_PROFILE                                       a notarytool keychain profile (default fermium-notary, local)
# Usage: scripts/notarize.sh build/App.app | dist/App.dmg
set -euo pipefail
TARGET="${1:?usage: notarize.sh <app or dmg>}"
if [[ -n "${NOTARY_KEY_PATH:-}" ]]; then
  AUTH=(--key "$NOTARY_KEY_PATH" --key-id "${NOTARY_KEY_ID:?}" --issuer "${NOTARY_ISSUER_ID:?}")
else
  AUTH=(--keychain-profile "${NOTARY_PROFILE:-fermium-notary}")
fi
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
SUBMIT="$TARGET"
if [[ -d "$TARGET" ]]; then
  SUBMIT="$WORK/$(basename "$TARGET" .app).zip"
  ditto -c -k --keepParent "$TARGET" "$SUBMIT"
fi
echo "notarising $(basename "$TARGET")..."
xcrun notarytool submit "$SUBMIT" "${AUTH[@]}" --wait --timeout 30m --output-format json > "$WORK/result.json" || true
STATUS="$(plutil -extract status raw -o - "$WORK/result.json" 2>/dev/null || echo unknown)"
ID="$(plutil -extract id raw -o - "$WORK/result.json" 2>/dev/null || echo)"
echo "notarisation $ID: $STATUS"
if [[ "$STATUS" != Accepted ]]; then
  cat "$WORK/result.json" >&2 || true
  [[ -n "$ID" ]] && xcrun notarytool log "$ID" "${AUTH[@]}" >&2 || true
  exit 1
fi
xcrun stapler staple "$TARGET"
xcrun stapler validate "$TARGET"
