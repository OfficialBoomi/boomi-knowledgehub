#!/usr/bin/env bash
# Bootstrap the BDI knowledge_hub connection from this workspace's .env.

# The request body carries the platform token; this script can't be safely traced.
set +x

source "$(dirname "$0")/kh-common.sh"

usage() {
  cat <<'USAGE'
Usage: kh-connection.sh bootstrap <connection-name>

Creates a knowledge_hub connection in the BDI environment named by BDI_ACCOUNT_ID /
BDI_ENVIRONMENT_ID, filled from this workspace's BOOMI_ACCOUNT_ID, BOOMI_USERNAME and
BOOMI_API_TOKEN, and prints the new connection id. A flow writing through it reaches
knowledge bases in this workspace's Boomi account.

Reads BDI_API_URL, BDI_API_TOKEN, BDI_ACCOUNT_ID and BDI_ENVIRONMENT_ID from .env as well.
Never prints the response body, which can carry the token; on failure, prints only
its error message fields.
USAGE
}
[[ -z "${1:-}" ]] && { usage; exit 0; }
help_requested "$@"

sub="$1"; shift
case "$sub" in
  bootstrap) ;;
  *) usage >&2; exit 1 ;;
esac

[[ -n "${1:-}" ]] || { echo "ERROR: need <connection-name>" >&2; exit 1; }
name="$1"; shift
[[ $# -eq 0 ]] || { echo "ERROR: unexpected argument '$1'" >&2; exit 1; }

load_env; require_tools curl
require_env BOOMI_ACCOUNT_ID BOOMI_USERNAME BOOMI_API_TOKEN \
            BDI_API_URL BDI_API_TOKEN BDI_ACCOUNT_ID BDI_ENVIRONMENT_ID
check_id BDI_ACCOUNT_ID "$BDI_ACCOUNT_ID"
check_id BDI_ENVIRONMENT_ID "$BDI_ENVIRONMENT_ID"
BDI_API_URL=$(_strip_url BDI_API_URL "$BDI_API_URL")

body="$(mktemp "$_KH_TMPDIR/body.XXXXXX")"
cat > "$body" <<JSON
{
  "connection_name": $(json_str "$name"),
  "connection_type": "knowledge_hub",
  "kh_account_id": $(json_str "$BOOMI_ACCOUNT_ID"),
  "kh_username": $(json_str "$BOOMI_USERNAME"),
  "kh_api_key": $(json_str "$BOOMI_API_TOKEN")
}
JSON

url="${BDI_API_URL}/v1/accounts/${BDI_ACCOUNT_ID}/environments/${BDI_ENVIRONMENT_ID}/connections"
if ! bdi_api -X POST --data-binary @"$body" "$url"; then
  echo "  The connection may have been created anyway. List the environment's connections" >&2
  echo "  for one named '${name}' before retrying, to avoid a duplicate." >&2
  exit 1
fi
rm -f "$body"

if [[ "$RESPONSE_CODE" != 2* ]]; then
  echo "ERROR: create knowledge_hub connection failed -- HTTP ${RESPONSE_CODE}" >&2
  printf '%s' "$RESPONSE_BODY" | grep -oE '"(msg|detail|message)"[[:space:]]*:[[:space:]]*"[^"]*"' >&2 || true
  exit 1
fi

id=$(printf '%s' "$RESPONSE_BODY" | grep -oE '"cross_id"[[:space:]]*:[[:space:]]*"[^"]+"' | head -1 \
  | sed -E 's/.*"([^"]+)"$/\1/' || true)
[[ -n "$id" ]] || { echo "ERROR: connection created (HTTP ${RESPONSE_CODE}) but no cross_id in the response" >&2; exit 1; }
echo "$id"
