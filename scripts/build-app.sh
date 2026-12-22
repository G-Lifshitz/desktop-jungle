#!/bin/bash
# Builds Desktop Jungle and wraps it in a .app bundle (needed for the
# permission prompts and for running as a menu bar-only app).
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
BIN="$(swift build -c release --show-bin-path)/DesktopJungle"
APP="build/Desktop Jungle.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN" "$APP/Contents/MacOS/DesktopJungle"
cp Resources/Info.plist "$APP/Contents/Info.plist"
# Ad-hoc signature with an explicit designated requirement. macOS ties
# permissions (Accessibility, Automation) to the designated requirement; a
# plain ad-hoc signature uses the build's hash, so every rebuild would lose
# its permissions. Pinning it to the bundle id keeps them across rebuilds.
# (Fine for local development; release builds need a Developer ID.)
codesign --force --sign - \
  --requirements '=designated => identifier "app.desktopjungle.DesktopJungle"' \
  "$APP"

echo "Built: $APP"
echo "Run:   open \"$APP\""
