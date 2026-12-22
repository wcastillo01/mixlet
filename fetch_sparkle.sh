#!/bin/sh
# Downloads the Sparkle updater into vendor/ and checks it is the expected file.
set -e
cd "$(dirname "$0")"
SHA=f5328479d1cc4474e22ee872b4bba05f1db736490aedf9edfa50cf07f98a6c15
mkdir -p vendor/download
curl -fsSL -o vendor/download/sparkle.zip \
    https://github.com/sparkle-project/Sparkle/releases/download/2.11.0/Sparkle-for-Swift-Package-Manager.zip
echo "$SHA  vendor/download/sparkle.zip" | shasum -a 256 -c -
rm -rf vendor/Sparkle
unzip -q vendor/download/sparkle.zip -d vendor/Sparkle
