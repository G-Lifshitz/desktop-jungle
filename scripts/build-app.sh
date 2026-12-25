#!/bin/bash
# Builds Kudzu and wraps it in a .app bundle (needed for the
# permission prompts and for running as a menu bar-only app).
# UNIVERSAL=1 builds for both Apple silicon and Intel; that needs Xcode.
set -euo pipefail
cd "$(dirname "$0")/.."

FLAGS=(-c release)
if [ "${UNIVERSAL:-}" = 1 ]; then FLAGS+=(--arch arm64 --arch x86_64); fi
swift build "${FLAGS[@]}"
BIN="$(swift build "${FLAGS[@]}" --show-bin-path)/Kudzu"
APP="build/Kudzu.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Kudzu"
# Debug symbols hold the paths of the folder it was built in, which include
# your user name. Leave them out, so they don't end up in a shared copy.
strip -S -x "$APP/Contents/MacOS/Kudzu"
if grep -aqF "$HOME" "$APP/Contents/MacOS/Kudzu"; then
  echo "The app still contains your home folder's path; not finishing." >&2
  exit 1
fi
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
# macOS ties permissions (Accessibility) to a signature. A plain one changes with
# every build, so each update has to be allowed again. With KEEP_PERMISSIONS=1 it
# goes by the bundle id alone, which survives rebuilds but which any other app could
# claim too. That's for your own builds; never share one.
SIGN=(--force --sign -)
if [ "${KEEP_PERMISSIONS:-}" = 1 ]; then SIGN+=(--requirements '=designated => identifier "app.desktopjungle.DesktopJungle"'); fi
codesign "${SIGN[@]}" "$APP"

echo "Built: $APP"
echo "Run:   open \"$APP\""
