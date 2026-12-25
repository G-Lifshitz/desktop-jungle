#!/bin/bash
# Builds Kudzu and wraps it in a .app bundle (needed for the
# permission prompts and for running as a menu bar-only app).
# UNIVERSAL=1 builds for both Apple silicon and Intel.
set -euo pipefail
cd "$(dirname "$0")/.."

# One at a time and joined afterwards: Xcode 16 can't build both at once.
ARCHS=("$(uname -m)")
if [ "${UNIVERSAL:-}" = 1 ]; then ARCHS=(arm64 x86_64); fi
BINS=()
for ARCH in "${ARCHS[@]}"; do
  swift build -c release --arch "$ARCH"
  BINS+=("$(swift build -c release --arch "$ARCH" --show-bin-path)/Kudzu")
done
APP="build/Kudzu.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create "${BINS[@]}" -output "$APP/Contents/MacOS/Kudzu"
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
