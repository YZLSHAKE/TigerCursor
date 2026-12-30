#!/bin/bash
# Build the native client against the matching official 2.4.1 engine.
set -euo pipefail
cd "$(dirname "$0")/../.."
source macos/Scripts/common.sh
base=${1:?Pass the path of a clean PawCursor 2.4.1.app}
test "$(plutil -extract CFBundleIdentifier raw "$base/Contents/Info.plist")" = com.miniongk.pawcursor
lipo "$base/Contents/MacOS/PawCursor" -verify_arch arm64
app="$PWD/bin/TigerCursor.app"
test "$(plutil -extract CFBundleShortVersionString raw "$base/Contents/Info.plist")" = 2.4.1
codesign --verify --deep --strict "$base"
mkdir -p bin
rm -rf "$app"
ditto "$base" "$app"
exe="$app/Contents/MacOS"
info="$app/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string local.pawcursor.tiger "$info"
for key in CFBundleName CFBundleDisplayName; do plutil -replace "$key" -string TigerCursor "$info"; done
plutil -replace CFBundleShortVersionString -string 0.1.1 "$info"
plutil -replace CFBundleVersion -string 2 "$info"
if [[ -f macos/Resources/Tiger.png ]]; then
    cp macos/Resources/Tiger.png "$app/Contents/Resources/"
elif [[ -f "$app/Contents/Resources/Tiger.png" ]]; then
    echo "Old optional atlas found. Build in a clean directory." >&2
    exit 1
fi
mkdir -p "$app/Contents/Resources/Notices"
cp LICENSE NOTICE.txt "$app/Contents/Resources/Notices/"
xcrun clang -DPAW_PACKS -fobjc-arc -fblocks -O2 -Wall -Wextra -Wno-unused-parameter \
    -Werror=return-type -fvisibility=hidden -arch arm64 -mmacosx-version-min=14.0 -dynamiclib \
    -install_name '@rpath/libPawApp.dylib' macos/Native/*.m \
    -framework Foundation -framework AppKit -framework CoreGraphics -framework QuartzCore -framework Carbon \
    -framework AVFoundation -framework ImageIO -framework UniformTypeIdentifiers -framework ScreenCaptureKit \
    -o "$exe/libPawApp.dylib"
sign_app "$app"
