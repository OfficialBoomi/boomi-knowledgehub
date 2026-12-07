#!/usr/bin/env bash
# Knowledge Hub retrieval search.

source "$(dirname "$0")/kh-common.sh"

usage() {
  cat <<'USAGE'
Usage: kh-retrieve.sh search --kb <kb-id> (--query <text> [options] | --body <file.json>)

  --top-k N                     1-100; overrides the knowledge base's default_top_k
  --mode semantic|lexical|hybrid
  --filters <json>              metadata filter object
  --body <file.json>            send a complete request body instead of the flags

The knowledge base must be enabled (published). Each call embeds the query and
counts toward retrieval usage. Request grammar: references/retrieval.md.
Emits the raw API response on stdout.
USAGE
}
[[ -z "${1:-}" ]] && { usage; exit 0; }
help_requested "$@"
[[ "$1" == "search" ]] || { usage >&2; exit 1; }
shift
load_env; require_tools curl

kb=""; query=""; topk=""; mode=""; filters=""; body=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --kb)      need_val "$1" "${2:-}"; kb="$2"; shift 2 ;;
    --query)   need_val "$1" "${2:-}"; query="$2"; shift 2 ;;
    --top-k)   need_val "$1" "${2:-}"; topk="$2"; shift 2 ;;
    --mode)    need_val "$1" "${2:-}"; mode="$2"; shift 2 ;;
    --filters) need_val "$1" "${2:-}"; filters="$2"; shift 2 ;;
    --body)    require_body_file "$1" "${2:-}"; body="$2"; shift 2 ;;
    *) echo "ERROR: unexpected argument '$1'" >&2; exit 1 ;;
  esac
done
[[ -n "$kb" ]] || { echo "ERROR: --kb is required" >&2; exit 1; }
check_id --kb "$kb"

if [[ -z "$body" ]]; then
  [[ -n "$query" ]] || { echo "ERROR: --query is required (or use --body)" >&2; exit 1; }
  [[ -z "$topk" ]] || { is_pos_int "$topk" && (( ${#topk} <= 3 && topk <= 100 )); } \
    || { echo "ERROR: --top-k must be an integer from 1 to 100 (no leading zero)" >&2; exit 1; }
  case "$mode" in ""|semantic|lexical|hybrid) ;;
    *) echo "ERROR: --mode must be semantic|lexical|hybrid" >&2; exit 1 ;; esac
  json="{\"query\":$(json_str "$query")"
  [[ -n "$topk" ]] && json="$json,\"top_k\":$topk"
  [[ -n "$mode" ]] && json="$json,\"retrieval_mode\":\"$mode\""
  [[ -n "$filters" ]] && json="$json,\"filters\":$filters"
  json="$json}"
  body=$(mktemp "$_KH_TMPDIR/retrieve.XXXXXX")
  printf '%s' "$json" > "$body"
fi

kh_api -X POST --data-binary @"$body" "$(retrieve_url "knowledge-bases/$kb/retrieve")"
emit_or_fail "retrieve from knowledge base $kb"
