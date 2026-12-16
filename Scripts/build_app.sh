#!/usr/bin/env bash
# Muyan: release build + .app bundle (arm64).
# Usage: bash Scripts/build_app.sh [dest_dir]
set -euo pipefail

cd "$(dirname "$0")/.."
DEST="${1:-/Applications}"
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

mkdir -p "$APP/Contents/Resources/zh-Hans.lproj" "$APP/Contents/Resources/en.lproj"
cat > "$APP/Contents/Resources/zh-Hans.lproj/InfoPlist.strings" <<'STRINGS'
"CFBundleDisplayName" = "幕演";
"CFBundleName" = "幕演";
"CFBundleTypeName" = "Markdown 幻灯片";
STRINGS
cat > "$APP/Contents/Resources/en.lproj/InfoPlist.strings" <<'STRINGS'
"CFBundleDisplayName" = "Muyan";
"CFBundleName" = "Muyan";
"CFBundleTypeName" = "Markdown Slides";
STRINGS

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleName</key><string>Muyan</string>
	<key>CFBundleDisplayName</key><string>Muyan</string>
	<key>LSHasLocalizedDisplayName</key><true/>
	<key>CFBundleDevelopmentRegion</key><string>en</string>
	<key>CFBundleLocalizations</key>
	<array>
		<string>zh-Hans</string>
		<string>en</string>
	</array>
	<key>CFBundleIdentifier</key><string>dev.muyan.app</string>
	<key>CFBundleIconFile</key><string>AppIcon</string>
	<key>CFBundleIconName</key><string>AppIcon</string>
	<key>CFBundleVersion</key><string>0.24.0</string>
	<key>CFBundleShortVersionString</key><string>0.24.0</string>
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
		<dict>
			<key>CFBundleTypeName</key><string>PDF 演示</string>
			<key>CFBundleTypeRole</key><string>Viewer</string>
			<key>LSHandlerRank</key><string>Alternate</string>
			<key>LSItemContentTypes</key>
			<array>
				<string>com.adobe.pdf</string>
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
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DEST/Muyan.app" >/dev/null 2>&1 || true
echo "OK: $DEST/Muyan.app"
