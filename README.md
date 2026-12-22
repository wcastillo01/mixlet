# mixlet

A macOS menu bar app that sets the volume of each app separately (the app is currently named "Volume Mixer").

- Per-app volume slider and mute, remembered between launches
- Double-click a slider knob to jump between 100% and 0%
- Click an app's icon to bring that app to the front

Requires macOS 14.4 or later. macOS asks for "System Audio Recording" permission; audio is never saved or sent anywhere.

## Build

    sh build.sh

The app is written to `build/Volume Mixer.app`.
