#!/usr/bin/env bash
# Muyan: release build + .app bundle (arm64).
# Usage: bash Scripts/build_app.sh [dest_dir]
set -euo pipefail

cd "$(dirname "$0")/.."
DEST="${1:-$HOME/Applications}"
PROJ="$(pwd)"

echo "==> swift build -c release"
swift build -c release

BIN=".build/release/Muyan"
APP="$PROJ/build/Muyan.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$BIN" "$APP/Contents/MacOS/Muyan"
cp -R "$PROJ/Assets/SlideView" "$APP/Contents/Resources/SlideView"
cp "$PROJ/THIRD_PARTY_NOTICES.md" "$APP/Contents/Resources/THIRD_PARTY_NOTICES.md"
cp "$PROJ/sample/slides.md" "$APP/Contents/Resources/ExampleSlides.md"
cp "$PROJ/Assets/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleName</key><string>幕演</string>
	<key>CFBundleDisplayName</key><string>幕演</string>
	<key>CFBundleIdentifier</key><string>dev.muyan.app</string>
	<key>CFBundleIconFile</key><string>AppIcon</string>
	<key>CFBundleIconName</key><string>AppIcon</string>
	<key>CFBundleVersion</key><string>0.4.0</string>
	<key>CFBundleShortVersionString</key><string>0.4.0</string>
	<key>CFBundleExecutable</key><string>Muyan</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>LSMinimumSystemVersion</key><string>14.0</string>
	<key>NSHighResolutionCapable</key><true/>
	<key>CFBundleDocumentTypes</key>
	<array>
		<dict>
			<key>CFBundleTypeName</key><string>Markdown 幻灯片</string>
			<key>CFBundleTypeRole</key><string>Viewer</string>
			<key>LSHandlerRank</key><string>Alternate</string>
			<key>LSItemContentTypes</key>
			<array>
				<string>net.daringfireball.markdown</string>
				<string>public.plain-text</string>
			</array>
		</dict>
	</array>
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
rm -rf "$DEST/Muyan.app"
cp -R "$APP" "$DEST/Muyan.app"
codesign --force --sign - "$DEST/Muyan.app"
echo "OK: $DEST/Muyan.app"
