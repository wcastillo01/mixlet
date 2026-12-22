#!/bin/sh
# Builds "build/Mixlet.dmg", the file to send to friends.
set -e
cd "$(dirname "$0")"
sh build.sh
STAGE=$(mktemp -d)
ditto build/Mixlet.app "$STAGE/Mixlet.app"
ln -s /Applications "$STAGE/Applications"
cat > "$STAGE/Read me first.txt" <<'TEXT'
Installing Mixlet (needs macOS 14.4 or later)

1. Drag Mixlet onto the Applications folder.
2. Open Mixlet from Applications. macOS will block it the first time,
   because it is not notarized by Apple. Click "Done".
3. Open System Settings > Privacy & Security, scroll down,
   and click "Open Anyway". You only do this once.
4. Click "Allow" when asked about recording system audio. Mixlet needs
   this to change app volumes. Nothing is saved or sent anywhere.

Mixlet lives in the menu bar at the top of the screen (the slider icon).
TEXT
rm -f build/Mixlet.dmg
hdiutil create -quiet -volname Mixlet -srcfolder "$STAGE" -format UDZO build/Mixlet.dmg
rm -rf "$STAGE"
echo "Built build/Mixlet.dmg"
