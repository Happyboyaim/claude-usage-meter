#!/bin/bash
# Builds the app, copies it to ~/Applications and starts it.
set -euo pipefail
cd "$(dirname "$0")/.."

bash ./scripts/build-app.sh

DEST="$HOME/Applications"
mkdir -p "$DEST"
pkill -x ClaudeUsageMeter 2>/dev/null || true
rm -rf "$DEST/Claude Usage Meter.app"
cp -R "build/Claude Usage Meter.app" "$DEST/"
open "$DEST/Claude Usage Meter.app"

echo "Installed to $DEST/Claude Usage Meter.app and started it. Look for the two small 5h / Wk bars in your menu bar."
