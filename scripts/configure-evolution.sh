#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Configure Evolution API: Create instance + Set webhook
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

source "$PROJECT_DIR/.env"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log()   { echo -e "${GREEN}[+]${NC} $1"; }
warn()  { echo -e "${YELLOW}[!]${NC} $1"; }
error() { echo -e "${RED}[x]${NC} $1"; }

EVO_URL="${EVOLUTION_API_URL}"
EVO_KEY="${EVOLUTION_API_KEY}"
INSTANCE="${EVOLUTION_INSTANCE_NAME}"
WEBHOOK_URL="${N8N_WEBHOOK_URL%/}/webhook/whatsapp"

echo ""
echo "============================================"
echo "  Evolution API Configuration"
echo "============================================"
echo ""
log "Instance: $INSTANCE"
log "Evolution API: $EVO_URL"
log "Webhook target: $WEBHOOK_URL"
echo ""

# --- Step 1: Check if instance exists ---
log "Checking existing instances..."
INSTANCES=$(curl -s "$EVO_URL/instance/fetchInstances" \
  -H "apikey: $EVO_KEY" 2>/dev/null || echo "[]")

EXISTING=$(echo "$INSTANCES" | jq -r ".[]? | select(.instance.instanceName == \"$INSTANCE\") | .instance.instanceName" 2>/dev/null || echo "")

if [ -n "$EXISTING" ]; then
  warn "Instance '$INSTANCE' already exists."
else
  # --- Step 2: Create instance ---
  log "Creating instance '$INSTANCE'..."

  CREATE_RESPONSE=$(curl -s -X POST "$EVO_URL/instance/create" \
    -H "apikey: $EVO_KEY" \
    -H "Content-Type: application/json" \
    -d "{
      \"instanceName\": \"$INSTANCE\",
      \"integration\": \"WHATSAPP-BAILEYS\",
      \"qrcode\": true,
      \"rejectCall\": true,
      \"msgCall\": \"Sorry, I can't take calls right now. Please send a text message.\",
      \"webhookByEvents\": false,
      \"webhookBase64\": true,
      \"websocketEnabled\": false
    }")

  if echo "$CREATE_RESPONSE" | jq -e '.instance' > /dev/null 2>&1; then
    log "Instance created successfully."
  else
    error "Failed to create instance."
    echo "$CREATE_RESPONSE" | jq . 2>/dev/null || echo "$CREATE_RESPONSE"
    exit 1
  fi
fi

# --- Step 3: Set webhook ---
log "Configuring webhook..."

WEBHOOK_RESPONSE=$(curl -s -X POST "$EVO_URL/webhook/set/$INSTANCE" \
  -H "apikey: $EVO_KEY" \
  -H "Content-Type: application/json" \
  -d "{
    \"webhook\": {
      \"enabled\": true,
      \"url\": \"$WEBHOOK_URL\",
      \"webhookByEvents\": false,
      \"webhookBase64\": true,
      \"events\": [
        \"MESSAGES_UPSERT\"
      ]
    }
  }")

if echo "$WEBHOOK_RESPONSE" | jq -e '.webhook' > /dev/null 2>&1; then
  log "Webhook configured: $WEBHOOK_URL"
else
  warn "Webhook configuration response:"
  echo "$WEBHOOK_RESPONSE" | jq . 2>/dev/null || echo "$WEBHOOK_RESPONSE"
fi

# --- Step 4: Get QR Code ---
echo ""
echo "============================================"
echo "  Connect WhatsApp"
echo "============================================"
echo ""

log "Fetching QR code for instance '$INSTANCE'..."

QR_RESPONSE=$(curl -s "$EVO_URL/instance/connect/$INSTANCE" \
  -H "apikey: $EVO_KEY" 2>/dev/null)

QR_CODE=$(echo "$QR_RESPONSE" | jq -r '.code // .qrcode.code // empty' 2>/dev/null)
QR_BASE64=$(echo "$QR_RESPONSE" | jq -r '.base64 // .qrcode.base64 // empty' 2>/dev/null)

if [ -n "$QR_CODE" ]; then
  echo ""
  echo -e "${BLUE}Scan this QR code with WhatsApp:${NC}"
  echo ""
  # Try to display QR in terminal if qrencode is available
  if command -v qrencode >/dev/null 2>&1; then
    echo "$QR_CODE" | qrencode -t ANSIUTF8
  else
    echo "QR Code string: $QR_CODE"
    echo ""
    echo "Install qrencode to display QR in terminal: brew install qrencode / apt install qrencode"
  fi
  echo ""
  echo "Or open the Evolution API dashboard to scan the QR code."
elif [ -n "$QR_BASE64" ]; then
  log "QR code generated. Open Evolution API dashboard to scan it."
else
  STATUS=$(echo "$QR_RESPONSE" | jq -r '.instance.state // "unknown"' 2>/dev/null)
  if [ "$STATUS" = "open" ]; then
    log "Instance is already connected to WhatsApp!"
  else
    warn "Could not retrieve QR code. Instance state: $STATUS"
    warn "Try connecting via the Evolution API dashboard."
  fi
fi

echo ""
log "Evolution API configuration complete."
echo ""
