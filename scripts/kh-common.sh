#!/usr/bin/env bash
# Shared utilities for boomi-knowledgehub CLI tools; sourced, not executed directly.

set -euo pipefail

# Every site that expands a credential runs between these two.
_KH_XTRACE=0
_KH_XTRACE_DEPTH=0
xtrace_off() {
  if (( _KH_XTRACE_DEPTH == 0 )); then
    case $- in *x*) _KH_XTRACE=1 ;; *) _KH_XTRACE=0 ;; esac
  fi
  _KH_XTRACE_DEPTH=$(( _KH_XTRACE_DEPTH + 1 ))
  set +x
}
xtrace_on() {
  if (( _KH_XTRACE_DEPTH > 0 )); then
    _KH_XTRACE_DEPTH=$(( _KH_XTRACE_DEPTH - 1 ))
  fi
  if (( _KH_XTRACE_DEPTH == 0 && _KH_XTRACE )); then set -x; fi
}

# Response bodies and generated request bodies live here; the trap bounds their lifetime.
_KH_TMPDIR=$(mktemp -d)
trap 'rm -rf "$_KH_TMPDIR"' EXIT

# The leading ./ is required: a bare `source .env` searches $PATH before the current directory.
load_env() {
  if [[ ! -f .env ]]; then
    echo "ERROR: .env file not found in $(pwd)" >&2
    exit 1
  fi
  xtrace_off   # guards the .env load: sourcing it expands BOOMI_API_TOKEN
  source ./.env
  xtrace_on
  resolve_kh_urls
}

require_env() {
  local missing=() var
  xtrace_off   # guards the by-name test below, which expands credential values
  for var in "$@"; do
    [[ -z "${!var:-}" ]] && missing+=("$var")
  done
  xtrace_on
  if [[ ${#missing[@]} -gt 0 ]]; then
    echo "ERROR: Missing required environment variables: ${missing[*]}" >&2
    echo "Check your .env file." >&2
    exit 1
  fi
}

require_tools() {
  local missing=() t
  for t in "$@"; do command -v "$t" &>/dev/null || missing+=("$t"); done
  if [[ ${#missing[@]} -gt 0 ]]; then
    echo "ERROR: Missing required tools: ${missing[*]}" >&2
    exit 1
  fi
}

# Pass the full arg vector before load_env so --help works after the subcommand.
help_requested() {
  local arg
  for arg in "$@"; do
    case "$arg" in --help|-h) usage; exit 0 ;; esac
  done
}

# Guard a value-taking flag's argument. args: <flag-name> <value>
need_val() {
  [[ -n "${2:-}" ]] || { echo "ERROR: $1 needs a value" >&2; exit 1; }
}

# Ids become URL path segments.
check_id() {
  [[ "${2:-}" =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]] \
    || { echo "ERROR: $1 '${2:-}' is not a valid id (letters, digits, - and _ only)" >&2; exit 1; }
}

# Guard a positional id argument. args: <label> <value>
need_arg() {
  [[ -n "${2:-}" ]] || { echo "ERROR: need <$1>" >&2; exit 1; }
  check_id "$1" "$2"
}

# Positive integer, no leading zero.
is_pos_int() { [[ "${1:-}" =~ ^[1-9][0-9]*$ ]]; }

require_body_file() {
  need_val "$1" "${2:-}"
  [[ -f "$2" ]] || { echo "ERROR: $1 file not found: $2" >&2; exit 1; }
}

KH_USER_AGENT="boomi-companion/boomi-knowledgehub/$(cat "$(dirname "${BASH_SOURCE[0]}")/../VERSION" 2>/dev/null || echo unknown)"

# args: <variable-name> <value>
_strip_url() {
  local v="$2"
  case "$v" in
    [hH][tT][tT][pP][sS]://*) ;;
    *) echo "ERROR: $1 must start with https:// (got '$v')." >&2; exit 1 ;;
  esac
  while [[ "$v" == */ ]]; do v="${v%/}"; done
  printf '%s' "$v"
}

resolve_kh_urls() {
  require_env KH_MGMT_URL KH_RETRIEVE_URL BOOMI_API_URL
  KH_MGMT_URL=$(_strip_url KH_MGMT_URL "$KH_MGMT_URL")
  KH_RETRIEVE_URL=$(_strip_url KH_RETRIEVE_URL "$KH_RETRIEVE_URL")
  BOOMI_API_URL=$(_strip_url BOOMI_API_URL "$BOOMI_API_URL")
}

mgmt_url()     { echo "${KH_MGMT_URL}/api/v1/$1"; }
retrieve_url() { echo "${KH_RETRIEVE_URL}/api/v1/$1"; }
mgmt_root()    { echo "${KH_MGMT_URL}/$1"; }
retrieve_root() { echo "${KH_RETRIEVE_URL}/$1"; }

# Emits a curl config file on stdout for `curl -K -`, keeping credentials out of argv.
curl_cfg() {
  (( $# % 2 == 0 )) || { echo "ERROR: curl_cfg needs directive/value pairs" >&2; return 1; }
  local val
  while [[ $# -gt 1 ]]; do
    val="$2"
    val="${val//\\/\\\\}"
    val="${val//\"/\\\"}"
    printf '%s = "%s"\n' "$1" "$val"
    shift 2
  done
}

# Sets BOOMI_JWT from the Boomi platform token. Exits on failure.
mint_jwt() {
  require_env BOOMI_USERNAME BOOMI_ACCOUNT_ID BOOMI_API_TOKEN
  local tmp code rc host
  tmp=$(mktemp "$_KH_TMPDIR/jwt.XXXXXX")
  xtrace_off   # guards the platform-token basic auth and the minted JWT
  set +e
  code=$(curl_cfg user "BOOMI_TOKEN.${BOOMI_USERNAME}:${BOOMI_API_TOKEN}" \
    | curl -s --max-time 60 -A "$KH_USER_AGENT" -K - \
        -o "$tmp" -w "%{http_code}" \
        "${BOOMI_API_URL}/auth/jwt/generate/${BOOMI_ACCOUNT_ID}")
  rc=$?
  set -e
  BOOMI_JWT=$(cat "$tmp")
  rm -f "$tmp"
  if (( rc != 0 )) || [[ -z "$code" || "$code" == "000" ]]; then
    BOOMI_JWT=""
    xtrace_on
    host="${BOOMI_API_URL#*://}"; host="${host%%/*}"
    echo "ERROR: no HTTP response from ${host} while minting a JWT (curl exit ${rc}: $(_curl_reason "$rc")). Credentials were not checked." >&2
    exit 1
  fi
  # Rejects a body that would break the curl config.
  if [[ "$code" != 2* || -z "$BOOMI_JWT" || "$BOOMI_JWT" == *[[:space:]]* ]]; then
    BOOMI_JWT=""
    xtrace_on
    if [[ "$code" == 2* ]]; then
      echo "ERROR: ${BOOMI_API_URL} answered HTTP ${code} without a JWT. Check BOOMI_API_URL, and any proxy or sign-in page in the path." >&2
    elif [[ "$code" == "503" ]]; then
      echo "ERROR: ${BOOMI_API_URL} answered HTTP 503 while minting a JWT: the server is busy or the Platform API rate limit was exceeded. Wait a few seconds and retry." >&2
    else
      echo "ERROR: could not mint a JWT from ${BOOMI_API_URL} (HTTP ${code})." >&2
      echo "Check BOOMI_USERNAME, BOOMI_ACCOUNT_ID and BOOMI_API_TOKEN in .env, and that BOOMI_API_URL names the right environment." >&2
    fi
    exit 1
  fi
  xtrace_on
}

RESPONSE_BODY=""
RESPONSE_CODE=""

_kh_curl() {
  local tmp rc
  tmp=$(mktemp "$_KH_TMPDIR/response.XXXXXX")
  xtrace_off   # guards the Bearer header built below
  set +e
  RESPONSE_CODE=$( { [[ -z "${BOOMI_JWT:-}" ]] || curl_cfg header "Authorization: Bearer ${BOOMI_JWT}"; } \
    | curl -s --max-time 60 -A "$KH_USER_AGENT" -K - \
        -H "Content-Type: application/json" \
        -o "$tmp" -w "%{http_code}" "$@")
  rc=$?
  set -e
  xtrace_on
  RESPONSE_BODY=$(cat "$tmp")
  rm -f "$tmp"
  return $rc
}

# Sets RESPONSE_CODE / RESPONSE_BODY. Returns 1 only when no HTTP response arrived.
kh_api() {
  mint_jwt
  _kh_send "$@"
}

# kh_api against the Data Integration API, authenticated with BDI_API_TOKEN.
bdi_api() {
  require_env BDI_API_TOKEN
  local BOOMI_JWT
  xtrace_off   # guards the BDI token copy
  BOOMI_JWT="$BDI_API_TOKEN"
  xtrace_on
  _kh_send "$@"
}

# kh_api without a token, for endpoints that need none.
kh_api_public() {
  local BOOMI_JWT=""
  _kh_send "$@"
}

_kh_send() {
  local rc=0
  _kh_curl "$@" || rc=$?
  if (( rc != 0 )) || [[ -z "$RESPONSE_CODE" || "$RESPONSE_CODE" == "000" ]]; then
    local url="${!#}" host
    host="${url#*://}"; host="${host%%/*}"
    echo "ERROR: no HTTP response from ${host} (curl exit ${rc}: $(_curl_reason "$rc"))." >&2
    return 1
  fi
  return 0
}

_curl_reason() {
  case "$1" in
    6)  echo "the host name did not resolve; check the URL setting for that host, and DNS" ;;
    7)  echo "the connection was refused or the host is unreachable" ;;
    28) echo "no answer within 60s" ;;
    35) echo "the TLS handshake failed; a VPN or SSL-inspection client (Zscaler, Netskope) is usually in the path, or logged out" ;;
    60) echo "the server certificate was not trusted; usually SSL inspection re-signing traffic" ;;
    *)  echo "network error" ;;
  esac
}

# Prints the body on 2xx; prints status and body to stderr and returns 1 otherwise.
emit_or_fail() {
  if [[ "$RESPONSE_CODE" == 2* ]]; then
    printf '%s\n' "$RESPONSE_BODY"
    return 0
  fi
  echo "ERROR: $1 failed -- HTTP ${RESPONSE_CODE}" >&2
  printf '%s\n' "$RESPONSE_BODY" >&2
  return 1
}

# JSON string literal for an agent-supplied text value.
json_str() {
  local s="$1"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  s="${s//$'\n'/\\n}"
  s="${s//$'\r'/\\r}"
  s="${s//$'\t'/\\t}"
  if [[ "$s" == *[[:cntrl:]]* ]]; then
    local out="" c i
    for (( i = 0; i < ${#s}; i++ )); do
      c="${s:i:1}"
      if [[ "$c" == [[:cntrl:]] ]]; then out+=$(printf '\\u%04x' "'$c"); else out+="$c"; fi
    done
    s="$out"
  fi
  printf '"%s"' "$s"
}

# PATCH <path>/status with {"status": <value>}.
kh_set_status() {
  kh_api -X PATCH -d "{\"status\":$(json_str "$2")}" "$(mgmt_url "$1/status")"
}

# Pagination: listings page on limit/offset with a total.
PG_ALL="" PG_PAGE="" PG_ITEMS="" PG_MAX_PAGES=100 PG_SHIFT=0

pg_flag() {
  PG_SHIFT=0
  case "$1" in
    --all)       PG_ALL=1; PG_SHIFT=1 ;;
    --page)      need_val "$1" "${2:-}"; PG_PAGE="$2"; PG_SHIFT=2 ;;
    --items)     need_val "$1" "${2:-}"; PG_ITEMS="$2"; PG_SHIFT=2 ;;
    --max-pages) need_val "$1" "${2:-}"; PG_MAX_PAGES="$2"; PG_SHIFT=2 ;;
    *) return 1 ;;
  esac
  return 0
}

pg_validate() {
  [[ -n "$PG_ALL" && -n "$PG_PAGE" ]] && { echo "ERROR: --all and --page are mutually exclusive" >&2; exit 1; }
  local v
  for v in PG_PAGE PG_ITEMS PG_MAX_PAGES; do
    [[ -n "${!v}" ]] && ! is_pos_int "${!v}" && { echo "ERROR: ${v#PG_} must be a positive integer (1 or more, no leading zero)" >&2; exit 1; }
  done
  return 0
}

_kh_num() {
  printf '%s' "$1" | grep -oE "\"$2\"[[:space:]]*:[[:space:]]*[0-9]+" | head -1 \
    | sed -E 's/.*:[[:space:]]*([0-9]+).*/\1/' || true
}

# GET a listing. args: <url> [extra -G query args...]. --all emits a JSON array of page envelopes.
kh_paginate() {
  local url="$1"; shift
  local limit="${PG_ITEMS:-50}" offset=0 total count=0
  if [[ -n "$PG_ALL" ]]; then
    # Buffered: stdout gets the array only when every page succeeded.
    local pages=""
    while :; do
      kh_api -G "$@" --data-urlencode "limit=$limit" --data-urlencode "offset=$offset" "$url" || return 1
      [[ "$RESPONSE_CODE" == 2* ]] || { emit_or_fail "list" >/dev/null; return 1; }
      (( count > 0 )) && pages+=","
      pages+="$RESPONSE_BODY"
      count=$((count + 1))
      total=$(_kh_num "$RESPONSE_BODY" total); total="${total:-0}"
      offset=$((offset + limit))
      (( offset >= total )) && break
      if (( count >= PG_MAX_PAGES )); then
        printf '[%s]\n' "$pages"
        echo "WARNING: stopped at --max-pages=${PG_MAX_PAGES}; ${total} total items exist." >&2
        return 0
      fi
    done
    printf '[%s]\n' "$pages"
    return 0
  fi
  [[ -n "$PG_PAGE" ]] && offset=$(( (PG_PAGE - 1) * limit ))
  kh_api -G "$@" --data-urlencode "limit=$limit" --data-urlencode "offset=$offset" "$url" || return 1
  emit_or_fail "list" || return 1
  total=$(_kh_num "$RESPONSE_BODY" total); total="${total:-0}"
  if (( offset + limit < total )); then
    echo "NOTE: showing ${limit} of ${total} (offset ${offset}); more exist. Use --all, or --page N / --items N." >&2
  fi
  return 0
}

# Parse list flags: pagination plus a fixed set of --flag value filters mapped to query params.
# args: "<flag>=<param> ..." -- "$@". Sets LIST_Q.
LIST_Q=()
parse_list_flags() {
  local map="$1"; shift
  [[ "${1:-}" == "--" ]] && shift
  LIST_Q=()
  while [[ $# -gt 0 ]]; do
    if pg_flag "$1" "${2:-}"; then shift "$PG_SHIFT"; continue; fi
    local pair param=""
    for pair in $map; do
      [[ "${pair%%=*}" == "$1" ]] && param="${pair#*=}"
    done
    [[ -n "$param" ]] || { echo "ERROR: unexpected argument '$1'" >&2; exit 1; }
    need_val "$1" "${2:-}"
    LIST_Q+=(--data-urlencode "$param=$2")
    shift 2
  done
  pg_validate
}
