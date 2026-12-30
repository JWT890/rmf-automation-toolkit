#!/bin/bash
# Categorize: check syslog/logrotate status and record findings.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: log_monit.sh [--system NAME]
  Checks rsyslog status and logrotate configuration, writing results to
  systems/<name>/log_monitoring.txt."

RMF_SYSTEM=""

while [[ $# -gt 0 ]]; do
  case $1 in
    --help|-h)
      printf -- '%s\n' "$usage"
      exit 0
      ;;
    --system)
      [[ $# -ge 2 ]] || rmf_die "--system requires a name"
      RMF_SYSTEM=$2
      shift 2
      ;;
    --system=*)
      RMF_SYSTEM=${1#*=}
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

rmf_prepare_system

out_file="$RMF_SYSTEM_DIR/log_monitoring.txt"

{
  printf -- 'Logging and Monitor Configuration\n'
  printf -- '---------------------\n'

  # rsyslog status
  if command -v systemctl >/dev/null 2>&1; then
    if systemctl is-active rsyslog >/dev/null 2>&1; then
      syslog_status="active"
    else
      syslog_status="inactive"
    fi
  else
    syslog_status="systemctl not available"
  fi
  printf -- 'Syslog Status: %s\n' "$syslog_status"

  # logrotate configuration
  printf -- '\nLogrotate Configuration:\n'
  if [[ -r /etc/logrotate.conf ]]; then
    cat /etc/logrotate.conf
  else
    printf -- '/etc/logrotate.conf not found or not readable\n'
  fi
} > "$out_file"

rmf_info "Log monitoring record written to $out_file"
cat "$out_file"
