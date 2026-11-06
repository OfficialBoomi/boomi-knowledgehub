#!/usr/bin/env bash
# Knowledge Hub ingestion jobs.

source "$(dirname "$0")/kh-common.sh"

usage() {
  cat <<'USAGE'
Usage: kh-job.sh <subcommand> [args]

  list [--source-id S] [--knowledge-base-id K] [--repository-id R] [--status S] [paging]
  get <job-id>
  create --body <file.json>     ingest data already staged in object storage
  cancel <job-id>

[paging] = --all | --page N | --items N | --max-pages N.

A Data Integration flow run creates jobs on its own; create is for ingesting
staged data without a flow. Body grammar: references/kh_entities.md.
Emits the raw API response on stdout.
USAGE
}
[[ -z "${1:-}" ]] && { usage; exit 0; }
help_requested "$@"
sub="$1"; shift
load_env; require_tools curl

case "$sub" in
  list)
    parse_list_flags "--source-id=source_id --knowledge-base-id=knowledge_base_id --repository-id=repository_id --status=status" -- "$@"
    kh_paginate "$(mgmt_url jobs)" ${LIST_Q[@]+"${LIST_Q[@]}"} ;;
  get)
    need_arg job-id "${1:-}"
    kh_api "$(mgmt_url "jobs/$1")"; emit_or_fail "get job $1" ;;
  create)
    [[ "${1:-}" == "--body" ]] || { echo "ERROR: need --body <file.json>" >&2; exit 1; }
    require_body_file "$1" "${2:-}"
    kh_api -X POST --data-binary @"$2" "$(mgmt_url jobs)"; emit_or_fail "create job" ;;
  cancel)
    need_arg job-id "${1:-}"
    kh_api -X DELETE "$(mgmt_url "jobs/$1")"; emit_or_fail "cancel job $1" ;;
  *) usage >&2; exit 1 ;;
esac
