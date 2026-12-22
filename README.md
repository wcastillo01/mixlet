# mixlet

A macOS menu bar app that sets the volume of each app separately.

- Per-app volume slider and mute, remembered between launches
- Double-click a slider knob to jump between 100% and 0%
- Click an app's icon to bring that app to the front

Requires macOS 14.4 or later. macOS asks for "System Audio Recording" permission; audio is never saved or sent anywhere.

## Install

Download `Mixlet.dmg` from [Releases](https://github.com/wcastillo01/mixlet/releases/latest) and drag Mixlet to Applications. The app is not notarized, so the first time, open System Settings > Privacy & Security and click "Open Anyway". Updates install automatically.

## Build

    sh build.sh

The app is written to `build/Mixlet.app`. `sh release.sh <version>` publishes an update.
