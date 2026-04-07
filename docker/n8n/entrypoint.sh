#!/bin/sh

# Load personality prompt from mounted file into environment variable
PERSONALITY_FILE="/home/node/personality.md"
if [ -f "$PERSONALITY_FILE" ]; then
  export CHATBOT_PERSONALITY_PROMPT="$(cat "$PERSONALITY_FILE")"
fi

# Start n8n
exec n8n "$@"
