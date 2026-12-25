#!/bin/bash
# Builds Kudzu, puts it in Applications and opens it.
set -euo pipefail
cd "$(dirname "$0")/.."
KEEP_PERMISSIONS=1 ./scripts/build-app.sh
DEST="${INSTALL_DIR:-/Applications}/Kudzu.app"
# Quit a running copy first (DesktopJungle is its old name), so the new one is what opens.
if pkill -x Kudzu || pkill -x DesktopJungle; then sleep 1; fi
rm -rf "$DEST"
# The same app under its earlier name.
OLD="${INSTALL_DIR:-/Applications}/Desktop Jungle.app"
if [ "$(plutil -extract CFBundleIdentifier raw "$OLD/Contents/Info.plist" 2>/dev/null)" = app.desktopjungle.DesktopJungle ]; then rm -rf "$OLD"; fi
ditto "build/Kudzu.app" "$DEST"
open "$DEST"
echo "Installed: $DEST"
