#!/usr/bin/env bash
# Knowledge Hub schema mappings between one source and one knowledge base.

source "$(dirname "$0")/kh-common.sh"

usage() {
  cat <<'USAGE'
Usage: kh-mapping.sh <subcommand> --source <source-id> --kb <kb-id> [args]

  get
  set --body <file.json>        full-replace PUT
  status --status active|disabled

A mapping has its own status, separate from the source's and the knowledge
base's. An active mapping must be disabled before set; set does not do this for
you. Enabling the source (kh-source.sh status --status active) also activates
its mapping. Body grammar: references/kh_entities.md.
Emits the raw API response on stdout.
USAGE
}
[[ -z "${1:-}" ]] && { usage; exit 0; }
help_requested "$@"
sub="$1"; shift
case "$sub" in get|set|status) ;; *) usage >&2; exit 1 ;; esac
load_env; require_tools curl

src=""; kb=""; body=""; status=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --source) need_val "$1" "${2:-}"; src="$2"; shift 2 ;;
    --kb)     need_val "$1" "${2:-}"; kb="$2"; shift 2 ;;
    --body)   require_body_file "$1" "${2:-}"; body="$2"; shift 2 ;;
    --status) need_val "$1" "${2:-}"; status="$2"; shift 2 ;;
    *) echo "ERROR: unexpected argument '$1'" >&2; exit 1 ;;
  esac
done
[[ -n "$src" && -n "$kb" ]] || { echo "ERROR: --source and --kb are required" >&2; exit 1; }
check_id --source "$src"; check_id --kb "$kb"
path="schema-mappings/source/$src/knowledge-base/$kb"

case "$sub" in
  get)
    kh_api "$(mgmt_url "$path")"; emit_or_fail "get schema mapping" ;;
  set)
    [[ -n "$body" ]] || { echo "ERROR: set needs --body <file.json>" >&2; exit 1; }
    kh_api -X PUT --data-binary @"$body" "$(mgmt_url "$path")"; emit_or_fail "set schema mapping" ;;
  status)
    [[ -n "$status" ]] || { echo "ERROR: status needs --status active|disabled" >&2; exit 1; }
    kh_set_status "$path" "$status"; emit_or_fail "set schema mapping status to $status" ;;
esac
