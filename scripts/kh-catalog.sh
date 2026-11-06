#!/usr/bin/env bash
# Knowledge Hub account catalogs and the services' served OpenAPI documents.

source "$(dirname "$0")/kh-common.sh"

usage() {
  cat <<'USAGE'
Usage: kh-catalog.sh <subcommand> [args]

  data-providers [paging]       source providers this account can use
  embedding-models [paging]     embedding models this account can use
  staging-providers [paging]    storage types an ingestion job may stage from
  openapi [--api mgmt|retrieve] the OpenAPI document the host serves (default mgmt)

[paging] = --all | --page N | --items N | --max-pages N

The first three are account-scoped and are the authority on valid ids. openapi
returns the raw document; grep it for a schema or path name to read the current
request shape and enums. Emits the raw API response on stdout.
USAGE
}
[[ -z "${1:-}" ]] && { usage; exit 0; }
help_requested "$@"
sub="$1"; shift
load_env; require_tools curl

case "$sub" in
  data-providers|embedding-models|staging-providers)
    parse_list_flags "" -- "$@"
    case "$sub" in
      data-providers)    kh_paginate "$(mgmt_url data-providers)" ${LIST_Q[@]+"${LIST_Q[@]}"} ;;
      embedding-models)  kh_paginate "$(mgmt_url embedding-models)" ${LIST_Q[@]+"${LIST_Q[@]}"} ;;
      staging-providers) kh_paginate "$(mgmt_url supported-staging-providers)" ${LIST_Q[@]+"${LIST_Q[@]}"} ;;
    esac ;;
  openapi)
    api=mgmt
    while [[ $# -gt 0 ]]; do
      case "$1" in
        --api) need_val "$1" "${2:-}"; api="$2"; shift 2 ;;
        *) echo "ERROR: unexpected argument '$1'" >&2; exit 1 ;;
      esac
    done
    case "$api" in
      mgmt)     kh_api "$(mgmt_root openapi.json)" ;;
      retrieve) kh_api "$(retrieve_root openapi.json)" ;;
      *) echo "ERROR: --api must be mgmt|retrieve" >&2; exit 1 ;;
    esac
    emit_or_fail "fetch the OpenAPI document" ;;
  *) usage >&2; exit 1 ;;
esac
