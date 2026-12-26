#!/bin/bash
# Builds build/Claude Usage Meter.app from the Swift package.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

APP="build/Claude Usage Meter.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/ClaudeUsageMeter" "$APP/Contents/MacOS/ClaudeUsageMeter"
cp Resources/Info.plist "$APP/Contents/Info.plist"

# Ad-hoc signature (no Apple developer account needed). Lets macOS run it locally.
codesign --force --sign - "$APP"

echo "Built: $(pwd)/$APP"
