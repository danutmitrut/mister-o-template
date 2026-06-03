#!/usr/bin/env bash
# Leveled Telegram notifier. Reuses the existing .env credentials.
# Usage: notify.sh <info|warning|red> <message>
# Never fails hard: a notify problem must not take down the agent or supervisor.
set -uo pipefail

level="${1:-info}"
message="${2:-}"

ENV_FILE="${ENV_FILE:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/.env}"
CONFIG_FILE="${CONFIG_FILE:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/config.json}"
CURL_BIN="${CURL_BIN:-curl}"

case "$level" in
  info)    prefix="ℹ️" ;;
  warning) prefix="⚠️" ;;
  red)     prefix="🔴" ;;
  *)       prefix="ℹ️" ;;
esac

unset TELEGRAM_BOT_TOKEN TELEGRAM_ALLOWED_USER
# shellcheck disable=SC1090
[[ -f "$ENV_FILE" ]] && { set -a; source "$ENV_FILE"; set +a; }

token="${TELEGRAM_BOT_TOKEN:-}"
chat=""
if [[ -f "$CONFIG_FILE" ]]; then
  chat="$(jq -r '.supervisor.test_telegram_chat_id // empty' "$CONFIG_FILE" 2>/dev/null || true)"
fi
[[ -z "$chat" ]] && chat="${TELEGRAM_ALLOWED_USER:-}"

# If ENV_FILE is absent or lacks creds, token/chat stay empty and we skip
# silently (non-fatal by design). The stderr line below shows in supervisor logs.
if [[ -z "$token" || -z "$chat" ]]; then
  echo "notify: missing token or chat, skipping (level=$level)" >&2
  exit 0
fi

"$CURL_BIN" -s -X POST "https://api.telegram.org/bot${token}/sendMessage" \
  -d chat_id="${chat}" \
  -d text="${prefix} ${message}" >/dev/null 2>&1 || true
exit 0
