#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Import n8n workflows via REST API
# Imports sub-workflows first, then patches main workflow with their IDs
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
WORKFLOWS_DIR="$PROJECT_DIR/workflows"

source "$PROJECT_DIR/.env"

N8N_BASE="http://localhost:${N8N_PORT:-5678}"
N8N_API="$N8N_BASE/api/v1"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log()   { echo -e "${GREEN}[+]${NC} $1"; }
warn()  { echo -e "${YELLOW}[!]${NC} $1"; }
error() { echo -e "${RED}[x]${NC} $1"; }

# Track imported workflow IDs
declare -A WORKFLOW_IDS

import_workflow() {
  local file="$1"
  local filename
  filename=$(basename "$file" .json)
  local workflow_name
  workflow_name=$(jq -r '.name' "$file")

  # Check if workflow already exists (by name)
  local existing_id
  existing_id=$(curl -s "$N8N_API/workflows" \
    -H "Content-Type: application/json" | \
    jq -r ".data[]? | select(.name == \"$workflow_name\") | .id" 2>/dev/null || echo "")

  if [ -n "$existing_id" ]; then
    warn "Workflow '$workflow_name' already exists (id: $existing_id). Updating..."
    local response
    response=$(curl -s -w "\n%{http_code}" -X PUT "$N8N_API/workflows/$existing_id" \
      -H "Content-Type: application/json" \
      -d @"$file")
    local http_code
    http_code=$(echo "$response" | tail -n1)
    if [ "$http_code" = "200" ]; then
      log "Updated workflow '$workflow_name' (id: $existing_id)"
      WORKFLOW_IDS["$filename"]="$existing_id"
    else
      error "Failed to update '$workflow_name' (HTTP $http_code)"
    fi
    return 0
  fi

  local response
  response=$(curl -s -w "\n%{http_code}" -X POST "$N8N_API/workflows" \
    -H "Content-Type: application/json" \
    -d @"$file")

  local http_code
  http_code=$(echo "$response" | tail -n1)
  local body
  body=$(echo "$response" | head -n -1)

  if [ "$http_code" = "200" ] || [ "$http_code" = "201" ]; then
    local wf_id
    wf_id=$(echo "$body" | jq -r '.id // .data.id // "unknown"')
    WORKFLOW_IDS["$filename"]="$wf_id"
    log "Imported '$workflow_name' (id: $wf_id)"
  else
    error "Failed to import '$workflow_name' (HTTP $http_code)"
    echo "$body" | jq . 2>/dev/null || echo "$body"
    return 1
  fi
}

activate_workflow() {
  local wf_id="$1"
  local wf_name="$2"

  curl -s -X PATCH "$N8N_API/workflows/$wf_id" \
    -H "Content-Type: application/json" \
    -d '{"active": true}' > /dev/null

  log "Activated workflow '$wf_name' (id: $wf_id)"
}

echo ""
log "Importing workflows to n8n..."
echo ""

# --- Step 1: Import sub-workflows first ---
log "--- Importing sub-workflows ---"

for sub_wf in "$WORKFLOWS_DIR"/audio-pipeline.json \
              "$WORKFLOWS_DIR"/image-pipeline.json \
              "$WORKFLOWS_DIR"/file-pipeline.json \
              "$WORKFLOWS_DIR"/response-splitter.json; do
  if [ -f "$sub_wf" ]; then
    import_workflow "$sub_wf"
  fi
done

# Skip template files
log "Skipping _template-custom-tool.json (reference only)"

echo ""

# --- Step 2: Import main workflow ---
log "--- Importing main workflow ---"

MAIN_WF="$WORKFLOWS_DIR/main-chatbot.json"
if [ -f "$MAIN_WF" ]; then
  import_workflow "$MAIN_WF"
else
  error "main-chatbot.json not found!"
  exit 1
fi

echo ""

# --- Step 3: Activate all workflows ---
log "--- Activating workflows ---"

for filename in "${!WORKFLOW_IDS[@]}"; do
  wf_id="${WORKFLOW_IDS[$filename]}"
  activate_workflow "$wf_id" "$filename"
done

echo ""
log "All workflows imported and activated."
echo ""

# Print summary
log "Workflow IDs:"
for filename in "${!WORKFLOW_IDS[@]}"; do
  echo "  $filename: ${WORKFLOW_IDS[$filename]}"
done
