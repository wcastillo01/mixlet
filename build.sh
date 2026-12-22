#!/bin/sh
# Builds "build/Mixlet.app". Requires Xcode or its command line tools.
set -e
cd "$(dirname "$0")"
APP="build/Mixlet.app"
SPARKLE="vendor/Sparkle/Sparkle.xcframework/macos-arm64_x86_64"
[ -d "$SPARKLE" ] || sh fetch_sparkle.sh
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp AppIcon.icns "$APP/Contents/Resources/"
# Universal binary, so it runs on both Apple silicon and Intel Macs.
for ARCH in arm64 x86_64; do
    xcrun swiftc -O -swift-version 5 -target "$ARCH-apple-macos14.4" \
        -F "$SPARKLE" -framework Sparkle \
        -Xlinker -rpath -Xlinker @executable_path/../Frameworks \
        Sources/*.swift -o "build/Mixlet-$ARCH"
done
lipo -create build/Mixlet-arm64 build/Mixlet-x86_64 -output "$APP/Contents/MacOS/Mixlet"
rm build/Mixlet-arm64 build/Mixlet-x86_64
cp Info.plist "$APP/Contents/Info.plist"
# A real signing identity lets macOS keep the audio permission across rebuilds.
IDENTITY=$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')
# Embed the updater, then sign from the inside out.
mkdir -p "$APP/Contents/Frameworks"
ditto "$SPARKLE/Sparkle.framework" "$APP/Contents/Frameworks/Sparkle.framework"
FW="$APP/Contents/Frameworks/Sparkle.framework"
for ITEM in "$FW"/Versions/B/XPCServices/*.xpc "$FW/Versions/B/Autoupdate" \
    "$FW/Versions/B/Updater.app" "$FW" "$APP"; do
    codesign --force --sign "${IDENTITY:--}" "$ITEM"
done
echo "Built $APP"
