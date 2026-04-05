#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Create n8n credentials via REST API
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

source "$PROJECT_DIR/.env"

N8N_BASE="http://localhost:${N8N_PORT:-5678}"
N8N_API="$N8N_BASE/api/v1"

RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

log()   { echo -e "${GREEN}[+]${NC} $1"; }
error() { echo -e "${RED}[x]${NC} $1"; }

create_credential() {
  local name="$1"
  local type="$2"
  local data="$3"

  # Check if credential already exists
  local existing
  existing=$(curl -s "$N8N_API/credentials" \
    -H "Content-Type: application/json" | jq -r ".data[]? | select(.name == \"$name\") | .id" 2>/dev/null || echo "")

  if [ -n "$existing" ]; then
    log "Credential '$name' already exists (id: $existing). Skipping."
    return 0
  fi

  local response
  response=$(curl -s -w "\n%{http_code}" -X POST "$N8N_API/credentials" \
    -H "Content-Type: application/json" \
    -d "{
      \"name\": \"$name\",
      \"type\": \"$type\",
      \"data\": $data
    }")

  local http_code
  http_code=$(echo "$response" | tail -n1)
  local body
  body=$(echo "$response" | head -n -1)

  if [ "$http_code" = "200" ] || [ "$http_code" = "201" ]; then
    local cred_id
    cred_id=$(echo "$body" | jq -r '.id // .data.id // "unknown"')
    log "Created credential '$name' (type: $type, id: $cred_id)"
  else
    error "Failed to create credential '$name' (HTTP $http_code)"
    echo "$body" | jq . 2>/dev/null || echo "$body"
    return 1
  fi
}

echo ""
log "Creating n8n credentials..."
echo ""

# OpenAI
create_credential "OpenAI" "openAiApi" \
  "{\"apiKey\": \"$OPENAI_API_KEY\"}"

# Redis
create_credential "Redis" "redis" \
  "{\"host\": \"redis\", \"port\": 6379, \"database\": 0}"

# Postgres (for chat memory)
create_credential "Postgres" "postgres" \
  "{\"host\": \"postgres\", \"port\": 5432, \"database\": \"${POSTGRES_DB:-n8n}\", \"user\": \"${POSTGRES_USER:-n8n}\", \"password\": \"$POSTGRES_PASSWORD\"}"

# Evolution API
create_credential "EvolutionAPI" "evolutionApi" \
  "{\"server\": \"$EVOLUTION_API_URL\", \"apikey\": \"$EVOLUTION_API_KEY\"}"

# Supabase (if configured)
if [ -n "${SUPABASE_URL:-}" ] && [ -n "${SUPABASE_SERVICE_KEY:-}" ]; then
  create_credential "Supabase" "supabaseApi" \
    "{\"host\": \"$SUPABASE_URL\", \"serviceRole\": \"$SUPABASE_SERVICE_KEY\"}"
fi

echo ""
log "Credentials setup complete."
