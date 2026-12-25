#!/bin/bash
# Makes a disk image to share: works on Apple silicon and Intel Macs.
set -euo pipefail
cd "$(dirname "$0")/.."
KEEP_PERMISSIONS=0 UNIVERSAL=1 ./scripts/build-app.sh
VERSION="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
DMG="build/Kudzu-$VERSION.dmg"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
ditto "build/Kudzu.app" "$TMP/Kudzu.app"
ln -s /Applications "$TMP/Applications"
hdiutil create -quiet -ov -volname "Kudzu" -srcfolder "$TMP" -format UDZO "$DMG"
echo "Built: $DMG"
