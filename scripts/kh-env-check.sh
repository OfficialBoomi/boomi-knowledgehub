#!/usr/bin/env bash
# Probe both Knowledge Hub services, then mint a token and make one authenticated read.

source "$(dirname "$0")/kh-common.sh"

usage() {
  cat <<'USAGE'
Usage: kh-env-check.sh [--help]

Checks the host keys in .env and probes /health on the Management and
Retrieval services (no token needed). Then checks the credential keys, mints a
JWT from the Boomi platform token, and makes one authenticated read (list
repositories, first item) to prove the token is accepted. Prints hosts and HTTP
codes; never prints a token.

Required .env keys: BOOMI_USERNAME, BOOMI_ACCOUNT_ID, BOOMI_API_TOKEN,
BOOMI_API_URL, KH_MGMT_URL, KH_RETRIEVE_URL.

Exits 0 only when every probe answers 2xx.
USAGE
}
help_requested "$@"
[[ $# -eq 0 ]] || { usage >&2; exit 1; }

load_env
require_tools curl

echo "Auth:       ${BOOMI_API_URL}"
echo "Management: ${KH_MGMT_URL}"
echo "Retrieve:   ${KH_RETRIEVE_URL}"

rc=0
probe() {
  local label="$1" call="$2" url="$3"
  if ! "$call" "$url"; then rc=1; echo "  ${label}: GET ${url} -> no response (see ERROR above)" >&2; return; fi
  echo "  ${label}: GET ${url} -> HTTP ${RESPONSE_CODE}"
  case "${call}:${RESPONSE_CODE}" in
    *:2*) ;;
    kh_api:401) rc=1
                echo "    401: the token was rejected. Ask the user to re-check BOOMI_API_TOKEN (a truncated paste is common)," >&2
                echo "    then that BOOMI_ACCOUNT_ID is the account the token belongs to, then BOOMI_API_URL." >&2 ;;
    kh_api:403) rc=1
                echo "    403: authenticated, but the user lacks a Knowledge Hub privilege (listing repositories needs KNOWLEDGE_HUB_REPO_READ). An administrator grants it in the Boomi platform, not in .env." >&2
                printf '    %s\n' "$RESPONSE_BODY" >&2 ;;
    *)          rc=1; printf '    %s\n' "$RESPONSE_BODY" >&2 ;;
  esac
}

probe "Management health" kh_api_public "$(mgmt_root health)"
probe "Retrieve health" kh_api_public "$(retrieve_root health)"
probe "Authenticated read" kh_api "$(mgmt_url "repositories?limit=1&offset=0")"
exit $rc
