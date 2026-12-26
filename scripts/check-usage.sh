#!/bin/bash
# One-off check, before or after building: reads Claude Code's sign-in from your
# Keychain and prints Anthropic's usage response. The token is never printed.
set -euo pipefail

BLOB="$(/usr/bin/security find-generic-password -s 'Claude Code-credentials' -w 2>/dev/null || true)"
if [ -z "$BLOB" ] && [ -f "$HOME/.claude/.credentials.json" ]; then
  BLOB="$(cat "$HOME/.claude/.credentials.json")"
fi
if [ -z "$BLOB" ]; then
  echo "No Claude Code sign-in found. Run 'claude' in Terminal and sign in first." >&2
  exit 1
fi

TOKEN="$(printf '%s' "$BLOB" | /usr/bin/plutil -extract claudeAiOauth.accessToken raw -o - - 2>/dev/null || true)"
if [ -z "$TOKEN" ]; then
  echo "Found Claude Code's saved sign-in, but it has no Claude account login. Run 'claude' and use /login." >&2
  exit 1
fi

EXPIRES_MS="$(printf '%s' "$BLOB" | /usr/bin/plutil -extract claudeAiOauth.expiresAt raw -o - - 2>/dev/null || echo 0)"
NOW_MS=$(( $(date +%s) * 1000 ))
if [ "${EXPIRES_MS%.*}" -gt 0 ] 2>/dev/null && [ "${EXPIRES_MS%.*}" -lt "$NOW_MS" ]; then
  echo "Note: the saved token looks expired. Use Claude Code once to renew it." >&2
fi

# Header passed on stdin so the token doesn't appear in the process list.
printf 'Authorization: Bearer %s\n' "$TOKEN" | /usr/bin/curl -sS --max-time 20 \
  --proto '=https' --max-redirs 0 \
  -H @- \
  -H 'anthropic-beta: oauth-2025-04-20' \
  -H 'Accept: application/json' \
  -A 'claude-usage-meter/1.0' \
  -w '\nHTTP %{http_code}\n' \
  'https://api.anthropic.com/api/oauth/usage'
