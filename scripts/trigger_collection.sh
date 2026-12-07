#!/usr/bin/env bash
# Project Autopsy — n8n-callable wrapper: trigger a Velociraptor collection
# Usage: trigger_collection.sh <client_id> <artifact>
# Returns JSON: {"status":"...","client_id":"...","artifact":"...","flow_id":"..."}
set -euo pipefail

CFG=/home/ubuntuai/velociraptor/api_client.yaml
CLIENT_ID="${1:-}"
ARTIFACT="${2:-Generic.Client.Info}"

if [ -z "$CLIENT_ID" ]; then
  echo '{"status":"error","message":"missing client_id"}'
  exit 1
fi

# Strict input validation: both values are pasted into a VQL string below,
# so reject anything that could break out of the quotes (VQL injection).
if [[ ! "$CLIENT_ID" =~ ^C\.[0-9a-f]{16}$ ]]; then
  echo '{"status":"error","message":"invalid client_id format"}'; exit 1
fi
if [[ ! "$ARTIFACT" =~ ^[A-Za-z0-9.]+$ ]]; then
  echo '{"status":"error","message":"invalid artifact name"}'; exit 1
fi

RESULT=$(/home/ubuntuai/.local/bin/pyvelociraptor --config "$CFG" \
  "SELECT collect_client(client_id='$CLIENT_ID', artifacts=['$ARTIFACT'], env=dict()).flow_id AS flow_id FROM scope()" 2>/dev/null)

FLOW_ID=$(echo "$RESULT" | grep -o "'flow_id': '[^']*'" | head -1 | sed "s/'flow_id': '//;s/'//")

if [ -z "$FLOW_ID" ]; then
  echo "{\"status\":\"error\",\"message\":\"no flow_id returned\",\"client_id\":\"$CLIENT_ID\"}"
  exit 1
fi

echo "{\"status\":\"ok\",\"client_id\":\"$CLIENT_ID\",\"artifact\":\"$ARTIFACT\",\"flow_id\":\"$FLOW_ID\"}"
