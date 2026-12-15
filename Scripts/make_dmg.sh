#!/usr/bin/env bash
# Build the .app, make a drag-to-Applications DMG, then install to /Applications.
# Usage: bash Scripts/make_dmg.sh
set -euo pipefail
cd "$(dirname "$0")/.."
PROJ="$(pwd)"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' /Applications/Muyan.app/Contents/Info.plist 2>/dev/null || echo 0.4.0)"

bash Scripts/build_app.sh /Applications

APP="$PROJ/build/Muyan.app"
STAGE="$PROJ/build/dmg-stage"
DMG="$PROJ/build/Muyan-${VERSION}-arm64.dmg"
rm -rf "$STAGE"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/Muyan.app"
ln -s /Applications "$STAGE/Applications"

rm -f "$DMG"
hdiutil create -volname "Muyan ${VERSION}" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
hdiutil verify "$DMG" >/dev/null
echo "DMG: $DMG"
ls -lh "$DMG"
