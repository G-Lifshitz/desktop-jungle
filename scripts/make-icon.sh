#!/bin/bash
# Makes the app icon and the repo's preview picture from design/icon.png.
# Only needed when that changes.
set -euo pipefail
cd "$(dirname "$0")/.."
SET="$(mktemp -d)/AppIcon.iconset"; trap 'rm -rf "$(dirname "$SET")"' EXIT
mkdir "$SET"
swift scripts/make-icon.swift "$SET"
mv "$SET/social-preview.png" assets/social-preview.png
iconutil -c icns "$SET" -o Resources/AppIcon.icns
cp "$SET/icon_256x256.png" assets/icon.png
