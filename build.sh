#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=bin/TigerCursor.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" bin/App.iconset
cp Info.plist "$app/Contents/"
cp LICENSE NOTICE.txt Resources/*.jpg "$app/Contents/Resources/"
xcrun clang -fobjc-arc -Wall -O2 -framework AppKit icon.m -o bin/icon
bin/icon
iconutil -c icns bin/App.iconset -o "$app/Contents/Resources/App.icns"
xcrun clang -arch arm64 -mmacosx-version-min=14.0 -fobjc-arc -O2 -Wall -framework AppKit -framework QuartzCore -framework ImageIO -framework UniformTypeIdentifiers src/*.m -o "$app/Contents/MacOS/TigerCursor"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict --deep "$app"
