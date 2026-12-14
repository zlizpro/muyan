#!/usr/bin/env bash
# SlideDeck: release build + .app bundle (arm64).
# Usage: bash Scripts/build_app.sh [dest_dir]
set -euo pipefail

cd "$(dirname "$0")/.."
DEST="${1:-$HOME/Applications}"
PROJ="$(pwd)"

echo "==> swift build -c release"
swift build -c release

BIN=".build/release/SlideDeck"
APP="$PROJ/build/SlideDeck.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$BIN" "$APP/Contents/MacOS/SlideDeck"
cp -R "$PROJ/Assets/SlideView" "$APP/Contents/Resources/SlideView"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleName</key><string>SlideDeck</string>
	<key>CFBundleDisplayName</key><string>SlideDeck</string>
	<key>CFBundleIdentifier</key><string>dev.slidedeck.app</string>
	<key>CFBundleVersion</key><string>0.1.0</string>
	<key>CFBundleShortVersionString</key><string>0.1.0</string>
	<key>CFBundleExecutable</key><string>SlideDeck</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>LSMinimumSystemVersion</key><string>14.0</string>
	<key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

echo "==> ad-hoc sign"
codesign --force --sign - "$APP"

if [ -n "${OPEN_APP:-}" ]; then
  echo "==> launch"
  open "$APP"
fi

echo "==> copy to $DEST"
mkdir -p "$DEST"
rm -rf "$DEST/SlideDeck.app"
cp -R "$APP" "$DEST/SlideDeck.app"
codesign --force --sign - "$DEST/SlideDeck.app"
echo "OK: $DEST/SlideDeck.app"
