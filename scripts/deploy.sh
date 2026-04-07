#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# WhatsApp Chatbot Factory - Deploy
# Starts the Docker stack and bootstraps everything
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
DOCKER_DIR="$PROJECT_DIR/docker"

# Ensure Docker Desktop (macOS) is in PATH
for _dp in /Applications/Docker.app/Contents/Resources/bin /usr/local/bin /opt/homebrew/bin; do
  [ -x "$_dp/docker" ] && { export PATH="$_dp:$PATH"; break; }
done

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log()   { echo -e "${GREEN}[+]${NC} $1"; }
warn()  { echo -e "${YELLOW}[!]${NC} $1"; }
error() { echo -e "${RED}[x]${NC} $1"; exit 1; }

# Check .env exists
[ -f "$PROJECT_DIR/.env" ] || error ".env not found. Run ./scripts/setup.sh first."

source "$PROJECT_DIR/.env"

echo ""
echo "============================================"
echo "  WhatsApp Chatbot Factory - Deploy"
echo "============================================"
echo ""

# --- Step 1: Build and start Docker stack ---
log "Building and starting Docker services..."

cd "$DOCKER_DIR"

# Symlink .env if not present
[ -f "$DOCKER_DIR/.env" ] || ln -sf "$PROJECT_DIR/.env" "$DOCKER_DIR/.env"

docker compose build --quiet
docker compose up -d

echo ""

# --- Step 2: Wait for services to be healthy ---
log "Waiting for services to be healthy..."

# Wait for Postgres
echo -n "  Postgres: "
for i in $(seq 1 30); do
  if docker compose exec -T postgres pg_isready -U "${POSTGRES_USER:-n8n}" > /dev/null 2>&1; then
    echo -e "${GREEN}ready${NC}"
    break
  fi
  echo -n "."
  sleep 2
done

# Wait for Redis
echo -n "  Redis: "
for i in $(seq 1 20); do
  if docker compose exec -T redis redis-cli ping 2>/dev/null | grep -q PONG; then
    echo -e "${GREEN}ready${NC}"
    break
  fi
  echo -n "."
  sleep 1
done

# Wait for n8n
echo -n "  n8n: "
for i in $(seq 1 60); do
  if curl -s "http://localhost:${N8N_PORT:-5678}/healthz" > /dev/null 2>&1; then
    echo -e "${GREEN}ready${NC}"
    break
  fi
  if [ "$i" -eq 60 ]; then
    echo -e "${RED}timeout${NC}"
    error "n8n failed to start. Check: docker compose -f docker/docker-compose.yml logs n8n"
  fi
  echo -n "."
  sleep 2
done

echo ""

# --- Step 3: Create credentials ---
log "Setting up n8n credentials..."
bash "$SCRIPT_DIR/create-credentials.sh"

# --- Step 4: Import workflows ---
log "Importing workflows..."
bash "$SCRIPT_DIR/import-workflows.sh"

# --- Step 5: Configure Evolution API ---
log "Configuring Evolution API..."
bash "$SCRIPT_DIR/configure-evolution.sh"

# --- Step 6: Run validation ---
if [ -f "$SCRIPT_DIR/validate.sh" ]; then
  log "Running validation..."
  bash "$SCRIPT_DIR/validate.sh" || warn "Some validations failed. Check above for details."
fi

echo ""
echo "============================================"
echo "  Deployment Complete!"
echo "============================================"
echo ""
log "n8n Dashboard: http://localhost:${N8N_PORT:-5678}"
log "Webhook URL:   ${N8N_WEBHOOK_URL%/}/webhook/whatsapp"
log "Instance:      ${EVOLUTION_INSTANCE_NAME}"
echo ""
log "Next steps:"
echo "  1. Scan the QR code above to connect WhatsApp"
echo "  2. Send a message to your WhatsApp number"
echo "  3. Get a funny response from your comedian bot!"
echo ""
log "Customize your bot:"
echo "  - Edit config/personality.md to change the bot's personality"
echo "  - Edit .env to toggle features (voice, images, files)"
echo "  - See docs/ADDING-TOOLS.md to add custom AI tools"
echo ""
