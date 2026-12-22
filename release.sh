#!/bin/sh
# Publishes a new version to GitHub; installed copies pick it up by themselves.
# Usage: sh release.sh 1.1
set -e
cd "$(dirname "$0")"
VERSION="$1"
[ -n "$VERSION" ] || { echo "usage: sh release.sh <version>"; exit 1; }
/usr/libexec/PlistBuddy -c "Print :SUPublicEDKey" Info.plist >/dev/null 2>&1 ||
    { echo "No update key yet: run vendor/Sparkle/bin/generate_keys and add it to Info.plist"; exit 1; }
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" \
    -c "Set :CFBundleVersion $VERSION" Info.plist
sh make_dmg.sh
rm -rf build/release
mkdir -p build/release
ditto -c -k --keepParent build/Mixlet.app "build/release/Mixlet-$VERSION.zip"
vendor/Sparkle/bin/generate_appcast \
    --download-url-prefix "https://github.com/wcastillo01/mixlet/releases/download/v$VERSION/" \
    build/release
gh release create "v$VERSION" "build/release/Mixlet-$VERSION.zip" build/release/appcast.xml \
    build/Mixlet.dmg --repo wcastillo01/mixlet --title "Mixlet $VERSION" \
    --notes "Download Mixlet.dmg to install. Installed copies update automatically."
echo "Released. Commit the version change in Info.plist."
