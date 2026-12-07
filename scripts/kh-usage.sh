#!/usr/bin/env bash
# Knowledge Hub consumption usage.

source "$(dirname "$0")/kh-common.sh"

usage() {
  cat <<'USAGE'
Usage: kh-usage.sh get [filters]

  get   usage totals and per-day series; account-wide when no filter is given

Filters (each id filter repeatable; repeated values are OR'd):
  --repository-id R
  --knowledge-base-id K
  --source-id S
  --date-from <ISO 8601 date-time>   default: 7 days before now
  --date-to <ISO 8601 date-time>     default: now
  --timezone <IANA name>             daily bucket boundaries; default UTC

Pass full timestamps. A date without a time is 00:00 UTC whatever --timezone
says, so to include a whole day set --date-to to the next day's midnight.

Read-only. Emits the raw API response on stdout.
USAGE
}
[[ -z "${1:-}" ]] && { usage; exit 0; }
help_requested "$@"
sub="$1"; shift
load_env; require_tools curl

case "$sub" in
  get)
    q=()
    while [[ $# -gt 0 ]]; do
      case "$1" in
        --repository-id|--knowledge-base-id|--source-id)
          check_id "$1" "${2:-}"; p="${1#--}"; q+=(--data-urlencode "${p//-/_}=$2"); shift 2 ;;
        --date-from|--date-to|--timezone)
          need_val "$1" "${2:-}"; p="${1#--}"; q+=(--data-urlencode "${p//-/_}=$2"); shift 2 ;;
        *) echo "ERROR: unexpected argument '$1'" >&2; exit 1 ;;
      esac
    done
    kh_api -G ${q[@]+"${q[@]}"} "$(mgmt_url consumption/usage)"; emit_or_fail "get usage" ;;
  *) usage >&2; exit 1 ;;
esac
