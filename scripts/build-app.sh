#!/bin/bash
# Builds a universal (Apple Silicon + Intel) KeySwapper.app and KeySwapper.zip into ./build,
# using only the Swift toolchain (no Xcode project needed).
#
# Signs with SIGN_IDENTITY, by default a local self-signed certificate created on first use
# (see make-signing-cert.sh). A stable identity keeps the Input Monitoring permission across
# rebuilds; SIGN_IDENTITY=- signs ad hoc instead.

set -euo pipefail

cd "$(dirname "$0")/.."

APP="build/KeySwapper.app"
ZIP="build/KeySwapper.zip"
DEFAULT_IDENTITY="KeySwapper Local Signing"
SIGN_IDENTITY="${SIGN_IDENTITY:-$DEFAULT_IDENTITY}"
VERSION="1.0"
# Distinct per build, so every build is identifiable (and gets its own code signature).
BUILD="$(date +%Y%m%d%H%M%S)"

if [ "$SIGN_IDENTITY" = "$DEFAULT_IDENTITY" ]; then
  ./scripts/make-signing-cert.sh "$DEFAULT_IDENTITY"
fi

BINARIES=()
for arch in arm64 x86_64; do
  triple="$arch-apple-macosx13.0"
  swift build -c release --triple "$triple"
  BINARIES+=("$(swift build -c release --triple "$triple" --show-bin-path)/KeySwapper")
done

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create "${BINARIES[@]}" -output "$APP/Contents/MacOS/KeySwapper"
cp Assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>KeySwapper</string>
  <key>CFBundleDisplayName</key><string>KeySwapper</string>
  <key>CFBundleIdentifier</key><string>com.keyswapper.KeySwapper</string>
  <key>CFBundleExecutable</key><string>KeySwapper</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${BUILD}</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

# The hardened runtime stops other processes from injecting code that would inherit the Input
# Monitoring permission. It does not change the designated requirement the permission is tied to.
codesign --force --options runtime --sign "$SIGN_IDENTITY" "$APP"

# ditto keeps the bundle's signature and metadata intact, unlike plain zip.
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"

echo "Built $APP ($(lipo -archs "$APP/Contents/MacOS/KeySwapper")), signed with \"$SIGN_IDENTITY\""
echo "Built $ZIP"
