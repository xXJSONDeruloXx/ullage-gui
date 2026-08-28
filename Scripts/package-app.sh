#!/bin/sh
set -eu

ROOT=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
ULLAGE_ROOT=${ULLAGE_ROOT:-"$ROOT/../ullage"}
BUILD_DIR="$ROOT/.build/release"
APP_DIR="$ROOT/dist/Ullage GUI.app"
CONTENTS="$APP_DIR/Contents"

[ -x "$ULLAGE_ROOT/bin/ullagectl" ] || {
	printf 'Ullage CLI not found or not executable: %s/bin/ullagectl\n' "$ULLAGE_ROOT" >&2
	exit 2
}

mkdir -p "$ROOT/dist"
swift build -c release --package-path "$ROOT"
rm -rf "$APP_DIR"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources"
cp "$BUILD_DIR/UllageGUI" "$CONTENTS/MacOS/UllageGUI"
chmod +x "$CONTENTS/MacOS/UllageGUI"
mkdir -p "$CONTENTS/Resources/ullage"
cp -R "$ULLAGE_ROOT/bin" "$CONTENTS/Resources/ullage/"

cat > "$CONTENTS/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDisplayName</key>
	<string>Ullage GUI</string>
	<key>CFBundleExecutable</key>
	<string>UllageGUI</string>
	<key>CFBundleIdentifier</key>
	<string>com.ullage.gui</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>Ullage GUI</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>0.1.0</string>
	<key>CFBundleVersion</key>
	<string>1</string>
	<key>LSMinimumSystemVersion</key>
	<string>13.0</string>
	<key>NSHighResolutionCapable</key>
	<true/>
</dict>
</plist>
PLIST

printf 'Packaged %s\n' "$APP_DIR"
