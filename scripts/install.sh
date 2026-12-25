#!/bin/bash
# Builds Desktop Jungle, puts it in Applications and opens it.
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/build-app.sh
DEST="${INSTALL_DIR:-/Applications}/Desktop Jungle.app"
# Quit a running copy first (DesktopJungle is its old name), so the new one is what opens.
if pkill -x Kudzu || pkill -x DesktopJungle; then sleep 1; fi
rm -rf "$DEST"
ditto "build/Desktop Jungle.app" "$DEST"
open "$DEST"
echo "Installed: $DEST"
