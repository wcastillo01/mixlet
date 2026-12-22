#!/bin/sh
# Builds "build/Volume Mixer.app". Requires Xcode or its command line tools.
set -e
cd "$(dirname "$0")"
APP="build/Volume Mixer.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp AppIcon.icns "$APP/Contents/Resources/"
xcrun swiftc -O -swift-version 5 -target "$(uname -m)-apple-macos14.4" \
    Sources/*.swift -o "$APP/Contents/MacOS/VolumeMixer"
cp Info.plist "$APP/Contents/Info.plist"
# A real signing identity lets macOS keep the audio permission across rebuilds.
IDENTITY=$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')
codesign --force --sign "${IDENTITY:--}" "$APP"
echo "Built $APP"
