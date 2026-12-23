#!/bin/bash
# Builds build/Blue Awake.app for Apple silicon and Intel. Needs only Apple's command line tools.
# For one kind of Mac only: ARCHS=arm64 ./build.sh
set -euo pipefail
cd "$(dirname "$0")"

VERSION="1.0.0"
APP="build/Blue Awake.app"

rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

parts=()
for arch in ${ARCHS:-arm64 x86_64}; do
  swiftc -O -swift-version 5 -target "$arch-apple-macos13.0" Sources/*.swift -o "build/$arch"
  parts+=("build/$arch")
done
lipo -create "${parts[@]}" -output "$APP/Contents/MacOS/Blue Awake"
rm "${parts[@]}"

cp icon/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Blue Awake</string>
  <key>CFBundleDisplayName</key><string>Blue Awake</string>
  <key>CFBundleIdentifier</key><string>com.blaubeermus.awake</string>
  <key>CFBundleExecutable</key><string>Blue Awake</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
echo "Built $APP $VERSION"
