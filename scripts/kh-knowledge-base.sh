#!/usr/bin/env bash
# Knowledge Hub knowledge bases.

source "$(dirname "$0")/kh-common.sh"

usage() {
  cat <<'USAGE'
Usage: kh-knowledge-base.sh <subcommand> [args]

  list [--repository-id R] [--status S] [--name N] [paging]
  get <kb-id>
  sources <kb-id> [paging]             sources bound to this KB, with schema_mapping_id
  create --body <file.json>
  edit <kb-id> --body <file.json> [--dry-run]
                                       kb_schema is replaced wholesale; keep field ids.
                                       --dry-run returns the cascade without applying it
  status <kb-id> --status <value>      publishing is --status enabled

[paging] = --all | --page N | --items N | --max-pages N.

Body grammar and status values: references/kh_entities.md.
Emits the raw API response on stdout.
USAGE
}
[[ -z "${1:-}" ]] && { usage; exit 0; }
help_requested "$@"
sub="$1"; shift
load_env; require_tools curl

case "$sub" in
  list)
    parse_list_flags "--repository-id=repository_id --status=status --name=name" -- "$@"
    kh_paginate "$(mgmt_url knowledge-bases)" ${LIST_Q[@]+"${LIST_Q[@]}"} ;;
  get)
    need_arg kb-id "${1:-}"
    kh_api "$(mgmt_url "knowledge-bases/$1")"; emit_or_fail "get knowledge base $1" ;;
  sources)
    need_arg kb-id "${1:-}"; id="$1"; shift
    parse_list_flags "" -- "$@"
    kh_paginate "$(mgmt_url "knowledge-bases/$id/sources")" ${LIST_Q[@]+"${LIST_Q[@]}"} ;;
  create)
    [[ "${1:-}" == "--body" ]] || { echo "ERROR: need --body <file.json>" >&2; exit 1; }
    require_body_file "$1" "${2:-}"
    kh_api -X POST --data-binary @"$2" "$(mgmt_url knowledge-bases)"; emit_or_fail "create knowledge base" ;;
  edit)
    need_arg kb-id "${1:-}"; id="$1"; shift
    body="" dry=""
    while [[ $# -gt 0 ]]; do
      case "$1" in
        --body)    require_body_file "$1" "${2:-}"; body="$2"; shift 2 ;;
        --dry-run) dry="?dry_run=true"; shift ;;
        *) echo "ERROR: unexpected argument '$1'" >&2; exit 1 ;;
      esac
    done
    [[ -n "$body" ]] || { echo "ERROR: need --body <file.json>" >&2; exit 1; }
    kh_api -X PUT --data-binary @"$body" "$(mgmt_url "knowledge-bases/$id")$dry"; emit_or_fail "edit knowledge base $id" ;;
  status)
    need_arg kb-id "${1:-}"; id="$1"; shift
    [[ "${1:-}" == "--status" ]] || { echo "ERROR: need --status <value>" >&2; exit 1; }
    need_val "$1" "${2:-}"
    kh_set_status "knowledge-bases/$id" "$2"; emit_or_fail "set knowledge base $id status to $2" ;;
  *) usage >&2; exit 1 ;;
esac
