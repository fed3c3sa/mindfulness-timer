#!/usr/bin/env bash
# Builds the app, copies it to /Applications (or INSTALL_DIR) and starts it.
set -euo pipefail
cd "$(dirname "$0")/.."

DEST="${INSTALL_DIR:-/Applications}"

./scripts/build-app.sh
pkill -x MindfulnessTimer 2>/dev/null && sleep 1 || true
rm -rf "$DEST/Mindfulness Timer.app"
ditto "build/Mindfulness Timer.app" "$DEST/Mindfulness Timer.app"
open "$DEST/Mindfulness Timer.app"
echo "Installed $DEST/Mindfulness Timer.app"
