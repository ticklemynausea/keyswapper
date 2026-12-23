#!/bin/bash
# Builds Keystickr.app into ./build using only the Swift toolchain (no Xcode project needed).

set -euo pipefail

cd "$(dirname "$0")/.."

APP="build/Keystickr.app"
VERSION="1.0"

swift build -c release
BIN="$(swift build -c release --show-bin-path)/Keystickr"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Keystickr"
cp Assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Keystickr</string>
  <key>CFBundleDisplayName</key><string>Keystickr</string>
  <key>CFBundleIdentifier</key><string>com.keystickr.Keystickr</string>
  <key>CFBundleExecutable</key><string>Keystickr</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${VERSION}</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

# Ad-hoc signature so macOS accepts the bundle (and its login item) locally.
codesign --force --sign - "$APP"

echo "Built $APP"
