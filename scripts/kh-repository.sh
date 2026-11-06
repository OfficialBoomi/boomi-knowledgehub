#!/usr/bin/env bash
# Knowledge Hub repositories.

source "$(dirname "$0")/kh-common.sh"

usage() {
  cat <<'USAGE'
Usage: kh-repository.sh <subcommand> [args]

  list [--status S] [--repository-type T] [--name N] [paging]
  get <repository-id>
  create --body <file.json>
  edit <repository-id> --body <file.json>

[paging] = --all | --page N | --items N | --max-pages N. Default: first 50,
with a stderr NOTE when more exist.

Body grammar: references/kh_entities.md. Emits the raw API response on stdout.
USAGE
}
[[ -z "${1:-}" ]] && { usage; exit 0; }
help_requested "$@"
sub="$1"; shift
load_env; require_tools curl

case "$sub" in
  list)
    parse_list_flags "--status=status --repository-type=repository_type --name=name" -- "$@"
    kh_paginate "$(mgmt_url repositories)" ${LIST_Q[@]+"${LIST_Q[@]}"} ;;
  get)
    need_arg repository-id "${1:-}"
    kh_api "$(mgmt_url "repositories/$1")"; emit_or_fail "get repository $1" ;;
  create)
    [[ "${1:-}" == "--body" ]] || { echo "ERROR: need --body <file.json>" >&2; exit 1; }
    require_body_file "$1" "${2:-}"
    kh_api -X POST --data-binary @"$2" "$(mgmt_url repositories)"; emit_or_fail "create repository" ;;
  edit)
    need_arg repository-id "${1:-}"; id="$1"; shift
    [[ "${1:-}" == "--body" ]] || { echo "ERROR: need --body <file.json>" >&2; exit 1; }
    require_body_file "$1" "${2:-}"
    kh_api -X PUT --data-binary @"$2" "$(mgmt_url "repositories/$id")"; emit_or_fail "edit repository $id" ;;
  *) usage >&2; exit 1 ;;
esac
