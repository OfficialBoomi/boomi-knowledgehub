#!/usr/bin/env bash
# Knowledge Hub ingestion jobs.

source "$(dirname "$0")/kh-common.sh"

usage() {
  cat <<'USAGE'
Usage: kh-job.sh <subcommand> [args]

  list [--source-id S] [--knowledge-base-id K] [--repository-id R] [--status S] [paging]
  get <job-id>
  cancel <job-id>

[paging] = --all | --page N | --items N | --max-pages N.

A Data Integration flow run creates the jobs.
records_processed counts chunks, not records. On S3, unchanged files are
received but not processed, so a success job can show percent_complete below 100.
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
  cancel)
    need_arg job-id "${1:-}"
    kh_api -X DELETE "$(mgmt_url "jobs/$1")"; emit_or_fail "cancel job $1" ;;
  *) usage >&2; exit 1 ;;
esac
