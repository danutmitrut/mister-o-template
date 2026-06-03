#!/bin/bash
# Check for new Telegram messages from the allowed user
# Usage: bash .claude/skills/telegram-bot/check-telegram.sh

BOT_TOKEN="${TELEGRAM_BOT_TOKEN}"
ALLOWED_USER="${TELEGRAM_ALLOWED_USER}"  # Your Telegram user ID - set in ~/.zshrc
OFFSET_FILE="$HOME/.claude-telegram-offset"

if [ -z "$BOT_TOKEN" ]; then
  echo "ERROR: TELEGRAM_BOT_TOKEN not set. Add to ~/.zshrc:"
  echo '  export TELEGRAM_BOT_TOKEN="your_token_here"'
  exit 1
fi

if [ -z "$ALLOWED_USER" ]; then
  echo "ERROR: TELEGRAM_ALLOWED_USER not set. Add to ~/.zshrc:"
  echo '  export TELEGRAM_ALLOWED_USER="your_telegram_user_id"'
  echo 'To find your ID, send a message to your bot and run:'
  echo "  curl -s \"https://api.telegram.org/bot\${TELEGRAM_BOT_TOKEN}/getUpdates\" | jq '.result[0].message.from.id'"
  exit 1
fi

# Read last processed offset
OFFSET=$(cat "$OFFSET_FILE" 2>/dev/null || echo "0")

# Fetch new updates from Telegram.
# --max-time caps the whole request: server-side timeout=5 is the long-poll wait,
# but without a client cap a stalled TCP connection hangs forever and holds Telegram's
# single getUpdates slot, deafening comms for every later tick (observed: 55-min stall, 2026-05-24).
RESPONSE=$(curl -s --max-time 15 "https://api.telegram.org/bot${BOT_TOKEN}/getUpdates?offset=${OFFSET}&timeout=5")

# A timed-out / failed poll yields empty output: treat as "no messages this tick" and exit
# cleanly without touching the offset, so the next tick simply retries.
if [ -z "$RESPONSE" ]; then
  exit 0
fi

# Check for API errors
if echo "$RESPONSE" | jq -e '.ok == false' > /dev/null 2>&1; then
  echo "ERROR: Telegram API returned error:"
  echo "$RESPONSE" | jq -r '.description'
  exit 1
fi

# Filter to only messages from the allowed user
MESSAGES=$(echo "$RESPONSE" | jq --arg uid "$ALLOWED_USER" '[.result[] | select(.message.from.id == ($uid | tonumber))]')

# Update offset to acknowledge all received updates (including filtered ones)
NEW_OFFSET=$(echo "$RESPONSE" | jq '.result[-1].update_id + 1 // empty')
if [ -n "$NEW_OFFSET" ]; then
  echo "$NEW_OFFSET" > "$OFFSET_FILE"
fi

# Output only if there are messages from the allowed user
MSG_COUNT=$(echo "$MESSAGES" | jq 'length')
if [ "$MSG_COUNT" -gt 0 ]; then
  echo "$MESSAGES" | jq -c '.[]' | while IFS= read -r msg; do
    HAS_PHOTO=$(echo "$msg" | jq -r 'if .message.photo then "yes" else "no" end')
    HAS_DOC=$(echo "$msg" | jq -r 'if .message.document then "yes" else "no" end')

    if [ "$HAS_PHOTO" = "yes" ]; then
      # Get highest resolution photo (last in array)
      FILE_ID=$(echo "$msg" | jq -r '.message.photo[-1].file_id')
      CAPTION=$(echo "$msg" | jq -r '.message.caption // ""')

      # Get download path from Telegram
      FILE_INFO=$(curl -s --max-time 20 "https://api.telegram.org/bot${BOT_TOKEN}/getFile?file_id=${FILE_ID}")
      FILE_PATH=$(echo "$FILE_INFO" | jq -r '.result.file_path')

      # Download to /tmp
      LOCAL_PATH="/tmp/telegram-photo-$(date +%s).jpg"
      curl -s --max-time 60 "https://api.telegram.org/file/bot${BOT_TOKEN}/${FILE_PATH}" -o "$LOCAL_PATH"

      echo "$msg" | jq -c --arg path "$LOCAL_PATH" --arg cap "$CAPTION" '{
        chat_id: .message.chat.id,
        from: .message.from.first_name,
        text: $cap,
        image_path: $path,
        date: .message.date
      }'
    elif [ "$HAS_DOC" = "yes" ]; then
      # Document / file attachment (.md, .pdf, .txt, .docx, etc.)
      FILE_ID=$(echo "$msg" | jq -r '.message.document.file_id')
      DOC_NAME=$(echo "$msg" | jq -r '.message.document.file_name // "document"')
      CAPTION=$(echo "$msg" | jq -r '.message.caption // ""')

      # Get download path from Telegram
      FILE_INFO=$(curl -s --max-time 20 "https://api.telegram.org/bot${BOT_TOKEN}/getFile?file_id=${FILE_ID}")
      FILE_PATH=$(echo "$FILE_INFO" | jq -r '.result.file_path')

      # Sanitize name (keep extension), timestamp prefix avoids collisions
      SAFE_NAME=$(echo "$DOC_NAME" | sed 's/[^A-Za-z0-9._-]/-/g')
      LOCAL_PATH="/tmp/telegram-doc-$(date +%s)-${SAFE_NAME}"
      curl -s --max-time 60 "https://api.telegram.org/file/bot${BOT_TOKEN}/${FILE_PATH}" -o "$LOCAL_PATH"

      echo "$msg" | jq -c --arg path "$LOCAL_PATH" --arg cap "$CAPTION" --arg dn "$DOC_NAME" '{
        chat_id: .message.chat.id,
        from: .message.from.first_name,
        text: $cap,
        document_path: $path,
        document_name: $dn,
        date: .message.date
      }'
    else
      # Text, or an unsupported non-text type (voice/video/audio/sticker).
      # Never emit a bare null text: surface a clear marker so the message is not silently lost.
      echo "$msg" | jq -c '{
        chat_id: .message.chat.id,
        from: .message.from.first_name,
        text: (.message.text // (
          if .message.voice then "(mesaj vocal Telegram - botul nu accepta inca voce, cere suport voce)"
          elif .message.video then "(video Telegram - neacceptat inca de bot)"
          elif .message.video_note then "(video note Telegram - neacceptat inca de bot)"
          elif .message.audio then "(audio Telegram - neacceptat inca de bot)"
          elif .message.sticker then "(sticker Telegram - fara continut text)"
          else "(mesaj non-text necunoscut - neacceptat de bot)" end)),
        date: .message.date
      }'
    fi
  done
fi
