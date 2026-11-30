#!/bin/bash
# Signs an app bundle, the inside first: Sparkle's helpers, the frameworks and Contents/Helpers, then the app with
# its entitlements.
# SIGN_IDENTITY unset or "-": ad hoc, for local builds. Otherwise a Developer ID Application identity (name or
# SHA-1), signed with the hardened runtime and a secure timestamp, as notarisation needs.
# Usage: scripts/sign-app.sh build/App.app [entitlements]   (default: Resources/<executable>.entitlements if any)
# Env:   SIGN_IDENTITY, SIGN_KEYCHAIN (optional, the keychain holding the identity)
set -euo pipefail
APP="${1:?usage: sign-app.sh <app> [entitlements]}"
ID="${SIGN_IDENTITY:--}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
EXE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")"
ENT="${2:-$ROOT/Resources/$EXE.entitlements}"
if [[ "$ID" == - ]]; then
  FLAGS=(--force --sign -)
else
  FLAGS=(--force --sign "$ID" --options runtime --timestamp)
  [[ -n "${SIGN_KEYCHAIN:-}" ]] && FLAGS+=(--keychain "$SIGN_KEYCHAIN")
fi
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
if [[ -d "$SPARKLE" ]]; then
  # As Sparkle documents: the Downloader keeps its own entitlements.
  B="$SPARKLE/Versions/B"
  codesign "${FLAGS[@]}" "$B/XPCServices/Installer.xpc"
  codesign "${FLAGS[@]}" --preserve-metadata=entitlements "$B/XPCServices/Downloader.xpc"
  codesign "${FLAGS[@]}" "$B/Autoupdate"
  codesign "${FLAGS[@]}" "$B/Updater.app"
fi
# Frameworks, and helper tools shipped in Contents/Helpers.
for part in "$APP"/Contents/Frameworks/*.framework "$APP"/Contents/Frameworks/*.dylib "$APP"/Contents/Helpers/*; do
  [[ -e "$part" ]] || continue
  codesign "${FLAGS[@]}" "$part"
done
if [[ -f "$ENT" ]]; then
  codesign "${FLAGS[@]}" --entitlements "$ENT" "$APP"
else
  codesign "${FLAGS[@]}" "$APP"
fi
codesign --verify --deep --strict "$APP"
