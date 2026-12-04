#!/usr/bin/env bash
# Builds AirMouse.app into ./build. Requires Xcode Command Line Tools.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release

APP="build/AirMouse.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/AirMouse "$APP/Contents/MacOS/AirMouse"
cp Resources/Info.plist "$APP/Contents/Info.plist"

# Ad-hoc signature: enough for local use. Note that macOS ties the
# Accessibility permission to the signature, so after a rebuild you may
# need to remove and re-add AirMouse in Privacy & Security → Accessibility.
codesign --force --sign - "$APP"

echo "Built $APP"
echo "Run with: open $APP"
