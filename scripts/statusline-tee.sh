#!/bin/sh
# Optional backup source for Claude Usage Meter.
# Claude Code sends JSON to its status line command after each reply; on Pro/Max it
# includes `rate_limits` (documented). This saves that JSON so the menu bar app can use it
# if the live usage check fails.
#
# Use as your status line command:   ~/.claude/usage-meter/statusline-tee.sh
# Already have a status line?        ~/.claude/usage-meter/statusline-tee.sh 'your existing command'
input="$(cat)"
dir="$HOME/.claude/usage-meter"
mkdir -p "$dir"
case "$input" in
  *'"rate_limits"'*)
    printf '%s' "$input" > "$dir/statusline.json.tmp" && mv "$dir/statusline.json.tmp" "$dir/statusline.json"
    ;;
esac
if [ -n "${1:-}" ]; then
  printf '%s' "$input" | sh -c "$1"
fi
