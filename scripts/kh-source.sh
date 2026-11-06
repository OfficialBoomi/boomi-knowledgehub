#!/usr/bin/env bash
# Knowledge Hub sources.

source "$(dirname "$0")/kh-common.sh"

usage() {
  cat <<'USAGE'
Usage: kh-source.sh <subcommand> [args]

  list [--name N] [--status S] [paging]  account-wide; no knowledge-base filter
  get <source-id>                        includes source_schema
  create --body <file.json>              batch: the body's sources[] creates one or more
  edit <source-id> --body <file.json>    PUT; source_schema is ignored, omitted descriptive fields keep their values
  status <source-id> --status <value>

[paging] = --all | --page N | --items N | --max-pages N.

To list one knowledge base's sources, use kh-knowledge-base.sh sources <kb-id>.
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
    parse_list_flags "--name=name --status=status" -- "$@"
    kh_paginate "$(mgmt_url sources)" ${LIST_Q[@]+"${LIST_Q[@]}"} ;;
  get)
    need_arg source-id "${1:-}"
    kh_api "$(mgmt_url "sources/$1")"; emit_or_fail "get source $1" ;;
  create)
    [[ "${1:-}" == "--body" ]] || { echo "ERROR: need --body <file.json>" >&2; exit 1; }
    require_body_file "$1" "${2:-}"
    kh_api -X POST --data-binary @"$2" "$(mgmt_url sources)"; emit_or_fail "create sources" ;;
  edit)
    need_arg source-id "${1:-}"; id="$1"; shift
    [[ "${1:-}" == "--body" ]] || { echo "ERROR: need --body <file.json>" >&2; exit 1; }
    require_body_file "$1" "${2:-}"
    kh_api -X PUT --data-binary @"$2" "$(mgmt_url "sources/$id")"; emit_or_fail "edit source $id" ;;
  status)
    need_arg source-id "${1:-}"; id="$1"; shift
    [[ "${1:-}" == "--status" ]] || { echo "ERROR: need --status <value>" >&2; exit 1; }
    need_val "$1" "${2:-}"
    kh_set_status "sources/$id" "$2"; emit_or_fail "set source $id status to $2" ;;
  *) usage >&2; exit 1 ;;
esac
