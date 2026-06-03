#!/usr/bin/env bash
set -Eeuo pipefail
trap 't_summary; exit 1' ERR
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${DIR}/../scripts/lib/test-helpers.sh"
SH="${DIR}/../scripts/notify.sh"

tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
envf="${tmp}/.env"; printf 'TELEGRAM_BOT_TOKEN="TOK123"\nTELEGRAM_ALLOWED_USER="555"\n' > "$envf"
cfg="${tmp}/config.json"

# Fake curl records its args.
fakecurl="${tmp}/curl"; cap="${tmp}/curl_args"
cat > "$fakecurl" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$@" > "${cap}"
EOF
chmod +x "$fakecurl"

# Case A: no test chat id -> uses allowed user 555, info prefix.
printf '{}' > "$cfg"
CURL_BIN="$fakecurl" ENV_FILE="$envf" CONFIG_FILE="$cfg" bash "$SH" info "hello"
args="$(cat "$cap")"
assert_contains "$args" "https://api.telegram.org/botTOK123/sendMessage" "url has token"
assert_contains "$args" "chat_id=555" "uses allowed user when no test chat"
assert_contains "$args" "ℹ️ hello" "info prefix applied"

# Case B: test chat id set -> overrides recipient, red prefix.
printf '{"supervisor":{"test_telegram_chat_id":"999"}}' > "$cfg"
CURL_BIN="$fakecurl" ENV_FILE="$envf" CONFIG_FILE="$cfg" bash "$SH" red "down"
args="$(cat "$cap")"
assert_contains "$args" "chat_id=999" "test chat id overrides recipient"
assert_contains "$args" "🔴 down" "red prefix applied"

# Case D: warning prefix.
CURL_BIN="$fakecurl" ENV_FILE="$envf" CONFIG_FILE="$cfg" bash "$SH" warning "degraded"
args="$(cat "$cap")"
assert_contains "$args" "⚠️ degraded" "warning prefix applied"

# Case C: missing token -> exits 0, does not call curl (no crash on the agent).
: > "$cap"
printf 'TELEGRAM_ALLOWED_USER="555"\n' > "${tmp}/.env2"
assert_rc 0 "missing token is non-fatal" env CURL_BIN="$fakecurl" ENV_FILE="${tmp}/.env2" CONFIG_FILE="$cfg" bash "$SH" info "x"
assert_eq "" "$(cat "$cap")" "curl not called when token missing"

t_summary
