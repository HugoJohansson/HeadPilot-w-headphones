#!/usr/bin/env bash
# Builds build/AirMouse.app. Needs only the Xcode Command Line Tools.
set -euo pipefail
cd "$(dirname "$0")"

APP=build/AirMouse.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp Resources/Info.plist "$APP/Contents/"
swiftc -O -target "$(uname -m)-apple-macos14" Sources/*.swift -o "$APP/Contents/MacOS/AirMouse"

# Ad-hoc signature, enough for your own Mac. A rebuild changes it, so macOS may
# ask for Accessibility again (remove and re-add AirMouse in the list).
codesign --force --sign - "$APP"

echo "Built $APP. Start it with: open $APP"
