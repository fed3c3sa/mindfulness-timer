#!/usr/bin/env bash
# Builds "build/Mindfulness Timer.app" (sandboxed, like the Mac App Store build).
# SIGN_IDENTITY: a codesigning identity (e.g. "Apple Development: …"); ad-hoc ("-") when unset.
set -euo pipefail
cd "$(dirname "$0")/.."

APP="build/Mindfulness Timer.app"
IDENTITY="${SIGN_IDENTITY:--}"

swift build -c release --product MindfulnessTimer
BIN_DIR="$(swift build -c release --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/MindfulnessTimer" "$APP/Contents/MacOS/MindfulnessTimer"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp -R Resources/*.lproj "$APP/Contents/Resources/"
codesign --force --sign "$IDENTITY" --timestamp=none --entitlements Resources/MindfulnessTimer.entitlements "$APP"
echo "Built $APP"
