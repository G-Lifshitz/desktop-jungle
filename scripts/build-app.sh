#!/bin/bash
# Builds Desktop Jungle and wraps it in a .app bundle (needed for the
# permission prompts and for running as a menu bar-only app).
# UNIVERSAL=1 builds for both Apple silicon and Intel; that needs Xcode.
set -euo pipefail
cd "$(dirname "$0")/.."

FLAGS=(-c release)
if [ "${UNIVERSAL:-}" = 1 ]; then FLAGS+=(--arch arm64 --arch x86_64); fi
swift build "${FLAGS[@]}"
BIN="$(swift build "${FLAGS[@]}" --show-bin-path)/DesktopJungle"
APP="build/Desktop Jungle.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/DesktopJungle"
# Debug symbols hold the paths of the folder it was built in, which include
# your user name. Leave them out, so they don't end up in a shared copy.
strip -S -x "$APP/Contents/MacOS/DesktopJungle"
if grep -aqF "$HOME" "$APP/Contents/MacOS/DesktopJungle"; then
  echo "The app still contains your home folder's path; not finishing." >&2
  exit 1
fi
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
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
