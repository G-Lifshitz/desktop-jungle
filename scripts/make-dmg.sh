#!/bin/bash
# Makes a disk image to share: works on Apple silicon and Intel Macs.
set -euo pipefail
cd "$(dirname "$0")/.."
UNIVERSAL=1 ./scripts/build-app.sh
VERSION="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
DMG="build/Desktop-Jungle-$VERSION.dmg"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
ditto "build/Desktop Jungle.app" "$TMP/Desktop Jungle.app"
ln -s /Applications "$TMP/Applications"
hdiutil create -quiet -ov -volname "Desktop Jungle" -srcfolder "$TMP" -format UDZO "$DMG"
echo "Built: $DMG"
