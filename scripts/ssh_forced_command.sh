#!/usr/bin/env bash
set -euo pipefail
# n8n's SSH node prepends "cd <dir> ;" to the command. Strip that prefix,
# then parse the two expected arguments (client_id, artifact).
RAW="${SSH_ORIGINAL_COMMAND:-}"
RAW="${RAW#cd * ; }"
read -r CLIENT_ID ARTIFACT EXTRA <<< "$RAW" || true

# Least privilege: this key may only collect these artifacts from this client.
ALLOWED_CLIENT="C.3c3bbb15ad3ee0d4"
ALLOWED_ARTIFACTS=" Generic.Client.Info Linux.Sys.Users Linux.Sys.BashHistory Custom.Autopsy.HistoryFiles "

reject() {
  logger -t autopsy-wrapper "REJECTED: $1 (client='${CLIENT_ID:-}' artifact='${ARTIFACT:-}')"
  echo "rejected: $1" >&2
  exit 1
}

[[ -n "${EXTRA:-}" ]] && reject "unexpected extra arguments"
[[ "${CLIENT_ID:-}" == "$ALLOWED_CLIENT" ]] || reject "client not allowed"
[[ -n "${ARTIFACT:-}" && "$ALLOWED_ARTIFACTS" == *" $ARTIFACT "* ]] || reject "artifact not allowed"

exec /home/ubuntuai/project-autopsy/scripts/trigger_collection.sh "$CLIENT_ID" "$ARTIFACT"
