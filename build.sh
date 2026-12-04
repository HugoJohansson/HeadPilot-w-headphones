#!/usr/bin/env bash
# Builds build/AirMouse.app (Apple Silicon + Intel) and build/AirMouse.zip.
# Needs only the Xcode Command Line Tools.
set -euo pipefail
cd "$(dirname "$0")"

APP=build/AirMouse.app
rm -rf build
mkdir -p "$APP/Contents/MacOS"
cp Resources/Info.plist "$APP/Contents/"
for arch in arm64 x86_64; do
    swiftc -O -target "$arch-apple-macos14" Sources/*.swift -o "build/AirMouse-$arch"
done
lipo -create build/AirMouse-arm64 build/AirMouse-x86_64 -output "$APP/Contents/MacOS/AirMouse"
rm build/AirMouse-arm64 build/AirMouse-x86_64

# Ad-hoc signature, enough for your own Mac. A rebuild changes it, so macOS may
# ask for Accessibility again (remove and re-add AirMouse in the list).
codesign --force --sign - "$APP"
ditto -c -k --keepParent "$APP" build/AirMouse.zip

echo "Built $APP and build/AirMouse.zip. Start it with: open $APP"
