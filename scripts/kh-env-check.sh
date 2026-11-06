#!/usr/bin/env bash
# Verify .env, mint a Knowledge Hub token, and reach both Knowledge Hub services.

source "$(dirname "$0")/kh-common.sh"

usage() {
  cat <<'USAGE'
Usage: kh-env-check.sh [--help]

Checks the .env keys, mints a Knowledge Hub token from the Boomi platform
token, and probes /health on the Management and Retrieval services. Then makes
one authenticated read (list repositories, first item) to prove the token is
accepted. Prints hosts and HTTP codes; never prints a token.

Required .env keys: BOOMI_USERNAME, BOOMI_ACCOUNT_ID, BOOMI_API_TOKEN.
Optional: KH_MGMT_URL, KH_RETRIEVE_URL, KH_AUTH_URL (default to production;
set all three for another environment), KH_JWT, KH_TIMEOUT.

Exits 0 only when every probe answers 2xx.
USAGE
}
help_requested "$@"
[[ $# -eq 0 ]] || { usage >&2; exit 1; }

load_env
require_tools curl

echo "Auth:       ${KH_AUTH_URL}"
echo "Management: ${KH_MGMT_URL}"
echo "Retrieve:   ${KH_RETRIEVE_URL}"

rc=0
probe() {
  local label="$1" url="$2"
  if ! kh_api "$url"; then rc=1; echo "  ${label}: GET ${url} -> no response (see ERROR above)" >&2; return; fi
  echo "  ${label}: GET ${url} -> HTTP ${RESPONSE_CODE}"
  case "$RESPONSE_CODE" in
    2*) ;;
    401) rc=1
         echo "    401: the token was rejected. Ask the user to re-check BOOMI_API_TOKEN (a truncated paste is common)," >&2
         echo "    then that BOOMI_ACCOUNT_ID is the account the token belongs to, then KH_AUTH_URL if set." >&2 ;;
    403) rc=1
         echo "    403: authenticated, but the user lacks Knowledge Hub access or role. That is granted in the Boomi platform, not in .env." >&2
         printf '    %s\n' "$RESPONSE_BODY" >&2 ;;
    *)   rc=1; printf '    %s\n' "$RESPONSE_BODY" >&2 ;;
  esac
}

probe "Management health" "$(mgmt_root health)"
probe "Retrieve health" "$(retrieve_root health)"
probe "Authenticated read" "$(mgmt_url "repositories?limit=1&offset=0")"
exit $rc
