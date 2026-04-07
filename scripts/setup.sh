#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# WhatsApp Chatbot Factory - Interactive Setup
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
ENV_FILE="$PROJECT_DIR/.env"
ENV_EXAMPLE="$PROJECT_DIR/.env.example"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log()   { echo -e "${GREEN}[+]${NC} $1"; }
warn()  { echo -e "${YELLOW}[!]${NC} $1"; }
error() { echo -e "${RED}[x]${NC} $1"; exit 1; }
ask()   { echo -ne "${BLUE}[?]${NC} $1: "; }

echo ""
echo "============================================"
echo "  WhatsApp Chatbot Factory - Setup"
echo "============================================"
echo ""

# --- Prerequisites ---
log "Checking prerequisites..."

# Docker Desktop on macOS may not be in PATH — check common locations
if ! command -v docker >/dev/null 2>&1; then
  for docker_path in /Applications/Docker.app/Contents/Resources/bin /usr/local/bin /opt/homebrew/bin; do
    if [ -x "$docker_path/docker" ]; then
      export PATH="$docker_path:$PATH"
      warn "Added $docker_path to PATH for Docker."
      break
    fi
  done
fi

command -v docker >/dev/null 2>&1 || error "Docker is not installed. Install it from https://docs.docker.com/get-docker/"
command -v curl >/dev/null 2>&1 || error "curl is not installed."
command -v jq >/dev/null 2>&1 || error "jq is not installed. Install it: brew install jq / apt install jq"

# Check docker compose (v2)
if docker compose version >/dev/null 2>&1; then
  log "Docker Compose v2 detected."
else
  error "Docker Compose v2 is required. Update Docker Desktop or install docker-compose-plugin."
fi

log "All prerequisites met."
echo ""

# --- Generate or load .env ---
if [ -f "$ENV_FILE" ]; then
  warn ".env file already exists. Loading existing values."
  source "$ENV_FILE"
else
  log "Creating .env from template..."
  cp "$ENV_EXAMPLE" "$ENV_FILE"
fi

# --- Interactive configuration ---
echo "--- Project Configuration ---"
echo ""

ask "Project name (letters, numbers, hyphens only)"
read -r PROJECT_NAME
PROJECT_NAME="${PROJECT_NAME:-my-chatbot}"

ask "Timezone (e.g., America/Bogota, UTC)"
read -r TIMEZONE
TIMEZONE="${TIMEZONE:-America/Bogota}"

echo ""
echo "--- External Services ---"
echo ""

ask "OpenAI API Key (sk-...)"
read -r OPENAI_API_KEY
[ -z "$OPENAI_API_KEY" ] && error "OpenAI API Key is required."

ask "OpenAI Model (default: gpt-4o)"
read -r OPENAI_MODEL
OPENAI_MODEL="${OPENAI_MODEL:-gpt-4o}"

ask "Evolution API URL (e.g., https://evo.mydomain.com)"
read -r EVOLUTION_API_URL
[ -z "$EVOLUTION_API_URL" ] && error "Evolution API URL is required."

ask "Evolution API Global Key"
read -r EVOLUTION_API_KEY
[ -z "$EVOLUTION_API_KEY" ] && error "Evolution API Key is required."

ask "WhatsApp Instance Name (e.g., my-chatbot)"
read -r EVOLUTION_INSTANCE_NAME
EVOLUTION_INSTANCE_NAME="${EVOLUTION_INSTANCE_NAME:-$PROJECT_NAME}"

ask "n8n Public Webhook URL (e.g., https://n8n.mydomain.com)"
read -r N8N_WEBHOOK_URL
[ -z "$N8N_WEBHOOK_URL" ] && error "n8n Webhook URL is required."

ask "n8n Port (default: 5678)"
read -r N8N_PORT
N8N_PORT="${N8N_PORT:-5678}"

echo ""
echo "--- Supabase (for conversation saving) ---"
echo ""

ask "Supabase URL (leave empty to disable conversation saving)"
read -r SUPABASE_URL

SUPABASE_SERVICE_KEY=""
CHATBOT_ENABLE_CONVERSATION_SAVING="false"
if [ -n "$SUPABASE_URL" ]; then
  ask "Supabase Service Key"
  read -r SUPABASE_SERVICE_KEY
  CHATBOT_ENABLE_CONVERSATION_SAVING="true"
fi

echo ""
echo "--- Feature Flags ---"
echo ""

ask "Enable voice messages? (y/N)"
read -r ENABLE_VOICE
CHATBOT_ENABLE_VOICE=$( [[ "$ENABLE_VOICE" =~ ^[Yy] ]] && echo "true" || echo "false" )

ask "Enable image analysis? (y/N)"
read -r ENABLE_IMAGES
CHATBOT_ENABLE_IMAGES=$( [[ "$ENABLE_IMAGES" =~ ^[Yy] ]] && echo "true" || echo "false" )

ask "Enable file processing? (y/N)"
read -r ENABLE_FILES
CHATBOT_ENABLE_FILES=$( [[ "$ENABLE_FILES" =~ ^[Yy] ]] && echo "true" || echo "false" )

# --- Generate secrets ---
log "Generating secrets..."
N8N_ENCRYPTION_KEY=$(openssl rand -hex 32)
POSTGRES_PASSWORD=$(openssl rand -hex 24)

# --- Personality prompt ---
# The prompt lives in config/personality.md and is mounted into the container.
# We store a single-line reference in .env; the docker-compose mounts the file.
PERSONALITY_FILE="$PROJECT_DIR/config/personality.md"
if [ ! -f "$PERSONALITY_FILE" ]; then
  warn "config/personality.md not found. Creating default."
  echo "You are a helpful and funny chatbot assistant." > "$PERSONALITY_FILE"
fi
log "Personality prompt: config/personality.md (edit this file to change the bot's personality)"

# --- Write .env ---
log "Writing .env file..."

cat > "$ENV_FILE" << ENVEOF
# =============================================================================
# WhatsApp Chatbot Factory - Generated by setup.sh
# Generated: $(date -u +"%Y-%m-%dT%H:%M:%SZ")
# IMPORTANT: All values are quoted to prevent accidental command execution.
# =============================================================================

# === PROJECT ===
PROJECT_NAME="${PROJECT_NAME}"
COMPOSE_PROJECT_NAME="${PROJECT_NAME}"
TIMEZONE="${TIMEZONE}"

# === n8n ===
N8N_ENCRYPTION_KEY="${N8N_ENCRYPTION_KEY}"
N8N_HOST="localhost"
N8N_PORT="${N8N_PORT}"
N8N_PROTOCOL="https"
N8N_WEBHOOK_URL="${N8N_WEBHOOK_URL}"

# === OPENAI ===
OPENAI_API_KEY="${OPENAI_API_KEY}"
OPENAI_MODEL="${OPENAI_MODEL}"

# === EVOLUTION API ===
EVOLUTION_API_URL="${EVOLUTION_API_URL}"
EVOLUTION_API_KEY="${EVOLUTION_API_KEY}"
EVOLUTION_INSTANCE_NAME="${EVOLUTION_INSTANCE_NAME}"

# === REDIS ===
REDIS_HOST="redis"
REDIS_PORT="6379"

# === POSTGRES ===
POSTGRES_HOST="postgres"
POSTGRES_PORT="5432"
POSTGRES_DB="n8n"
POSTGRES_USER="n8n"
POSTGRES_PASSWORD="${POSTGRES_PASSWORD}"

# === SUPABASE ===
SUPABASE_URL="${SUPABASE_URL}"
SUPABASE_SERVICE_KEY="${SUPABASE_SERVICE_KEY}"

# === CHATBOT BEHAVIOR ===
# Personality prompt is loaded from config/personality.md (mounted in container)
CHATBOT_BATCH_WAIT_SECONDS="10"
CHATBOT_MAX_RESPONSE_PARTS="3"
CHATBOT_ENABLE_VOICE="${CHATBOT_ENABLE_VOICE}"
CHATBOT_ENABLE_IMAGES="${CHATBOT_ENABLE_IMAGES}"
CHATBOT_ENABLE_FILES="${CHATBOT_ENABLE_FILES}"
CHATBOT_ENABLE_CONVERSATION_SAVING="${CHATBOT_ENABLE_CONVERSATION_SAVING}"

# === ANTI-DETECTION ===
CHATBOT_TYPING_WPM="180"
CHATBOT_TYPING_JITTER_PERCENT="25"
CHATBOT_READ_RECEIPT_DELAY_MS="1500"
CHATBOT_COMPOSING_ENABLED="true"
CHATBOT_PRE_PROCESSING_DELAY_MAX_MS="5000"
CHATBOT_HOURLY_MESSAGE_LIMIT="60"
CHATBOT_PRESENCE_MANAGEMENT="true"
ENVEOF

chmod 600 "$ENV_FILE"
log ".env file created and secured (chmod 600)."

echo ""
echo "============================================"
echo "  Setup Complete!"
echo "============================================"
echo ""
log "Project: ${PROJECT_NAME}"
log "n8n URL: ${N8N_WEBHOOK_URL}"
log "Instance: ${EVOLUTION_INSTANCE_NAME}"
log "Voice: ${CHATBOT_ENABLE_VOICE} | Images: ${CHATBOT_ENABLE_IMAGES} | Files: ${CHATBOT_ENABLE_FILES}"
echo ""
log "Next step: Run ./scripts/deploy.sh to start the stack."
echo ""
