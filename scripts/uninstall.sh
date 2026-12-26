#!/bin/bash
# Quits and removes the app. Does not touch Claude Code or its sign-in.
set -euo pipefail
pkill -x ClaudeUsageMeter 2>/dev/null || true
rm -rf "$HOME/Applications/Claude Usage Meter.app"
echo "Removed. If you turned on 'Open at login', also remove it in System Settings > General > Login Items if it still shows."
