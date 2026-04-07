#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Post-deploy validation / smoke test
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

# Ensure Docker Desktop (macOS) is in PATH
for _dp in /Applications/Docker.app/Contents/Resources/bin /usr/local/bin /opt/homebrew/bin; do
  [ -x "$_dp/docker" ] && { export PATH="$_dp:$PATH"; break; }
done

source "$PROJECT_DIR/.env"

N8N_BASE="http://localhost:${N8N_PORT:-5678}"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

PASS=0
FAIL=0

check() {
  local name="$1"
  local result="$2"

  if [ "$result" = "ok" ]; then
    echo -e "  ${GREEN}PASS${NC} $name"
    ((PASS++))
  else
    echo -e "  ${RED}FAIL${NC} $name ($result)"
    ((FAIL++))
  fi
}

echo ""
echo "--- Validation ---"
echo ""

# Check n8n is running
N8N_HEALTH=$(curl -s -o /dev/null -w "%{http_code}" "$N8N_BASE/healthz" 2>/dev/null || echo "000")
check "n8n is running" "$( [ "$N8N_HEALTH" = "200" ] && echo "ok" || echo "HTTP $N8N_HEALTH" )"

# Check workflows exist
WF_COUNT=$(curl -s "$N8N_BASE/api/v1/workflows" | jq '.data | length' 2>/dev/null || echo "0")
check "Workflows imported ($WF_COUNT found)" "$( [ "$WF_COUNT" -gt 0 ] && echo "ok" || echo "no workflows" )"

# Check active workflows
ACTIVE_COUNT=$(curl -s "$N8N_BASE/api/v1/workflows" | jq '[.data[] | select(.active == true)] | length' 2>/dev/null || echo "0")
check "Workflows active ($ACTIVE_COUNT active)" "$( [ "$ACTIVE_COUNT" -gt 0 ] && echo "ok" || echo "none active" )"

# Check credentials exist
CRED_COUNT=$(curl -s "$N8N_BASE/api/v1/credentials" | jq '.data | length' 2>/dev/null || echo "0")
check "Credentials configured ($CRED_COUNT found)" "$( [ "$CRED_COUNT" -ge 3 ] && echo "ok" || echo "expected >= 3" )"

# Check webhook is reachable
WEBHOOK_STATUS=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$N8N_BASE/webhook/whatsapp" \
  -H "Content-Type: application/json" \
  -d '{"test": true}' 2>/dev/null || echo "000")
check "Webhook endpoint reachable" "$( [ "$WEBHOOK_STATUS" != "000" ] && [ "$WEBHOOK_STATUS" != "404" ] && echo "ok" || echo "HTTP $WEBHOOK_STATUS" )"

# Check Redis connectivity
REDIS_OK=$(docker compose -f "$PROJECT_DIR/docker/docker-compose.yml" exec -T redis redis-cli ping 2>/dev/null || echo "FAIL")
check "Redis connectivity" "$( [ "$REDIS_OK" = "PONG" ] && echo "ok" || echo "$REDIS_OK" )"

# Check Postgres connectivity
PG_OK=$(docker compose -f "$PROJECT_DIR/docker/docker-compose.yml" exec -T postgres pg_isready -U "${POSTGRES_USER:-n8n}" 2>/dev/null && echo "ok" || echo "FAIL")
check "Postgres connectivity" "$( echo "$PG_OK" | grep -q "accepting" && echo "ok" || echo "$PG_OK" )"

# Check Evolution API connectivity
EVO_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "$EVOLUTION_API_URL" -H "apikey: $EVOLUTION_API_KEY" 2>/dev/null || echo "000")
check "Evolution API reachable" "$( [ "$EVO_STATUS" != "000" ] && echo "ok" || echo "unreachable" )"

echo ""
echo "Results: ${GREEN}$PASS passed${NC}, ${RED}$FAIL failed${NC}"
echo ""

[ "$FAIL" -eq 0 ] && exit 0 || exit 1
