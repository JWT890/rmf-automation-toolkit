#!/bin/bash
# Monitor: Manage security alerts and incidents.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: alert_management.sh [--system NAME] [--add] [--list] [--resolve ID]
  Manages security alerts under systems/<system>/alerts/."

RMF_SYSTEM=""
add_alert=0
list_alerts=0
resolve_alert=""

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
    --add)
      add_alert=1
      shift
      ;;
    --list)
      list_alerts=1
      shift
      ;;
    --resolve)
      [[ $# -ge 2 ]] || rmf_die "--resolve requires an alert ID"
      resolve_alert=$2
      shift 2
      ;;
    --resolve=*)
      resolve_alert=${1#*=}
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

[[ -n $RMF_SYSTEM ]] || rmf_die "--system is required (try --help)"

rmf_prepare_system

alerts_dir="$RMF_SYSTEM_DIR/alerts"
alerts_log="$alerts_dir/alerts_log.txt"
mkdir -p "$alerts_dir"

if (( list_alerts == 1 )); then
  if [[ -f $alerts_log ]]; then
    cat "$alerts_log"
  else
    rmf_info "No alerts found for system: $RMF_SYSTEM"
  fi
  exit 0
fi

if [[ -n $resolve_alert ]]; then
  if [[ -f $alerts_log ]]; then
    # Mark the alert as resolved
    tmp=$(mktemp)
    found=0
    while IFS= read -r line; do
      if [[ $line == "Alert ID: $resolve_alert" ]]; then
        found=1
        printf -- '%s\n' "$line"
        # Continue reading until we hit Status, then override it
        continue
      fi
      if (( found == 1 )) && [[ $line == "Status: "* ]]; then
        printf -- 'Status: Resolved\n'
        printf -- 'Resolved: %s\n' "$(rmf_today)"
        found=0
        continue
      fi
      if (( found == 1 )) && [[ $line == "Alert ID: "* ]]; then
        found=0
      fi
      printf -- '%s\n' "$line"
    done < "$alerts_log" > "$tmp"
    mv "$tmp" "$alerts_log"
    rmf_info "Alert $resolve_alert marked as resolved"
    cat "$alerts_log"
  else
    rmf_die "No alerts log found for system: $RMF_SYSTEM"
  fi
  exit 0
fi

# Add new alert
if (( add_alert == 1 )); then
  read -r -p "Alert title: " alert_title || rmf_die "no input provided"
  read -r -p "Alert description: " alert_desc || rmf_die "no input provided"
  read -r -p "Severity (Critical/High/Medium/Low): " severity || rmf_die "no input provided"
  read -r -p "Source system: " alert_source || rmf_die "no input provided"

  [[ "$severity" =~ ^(Critical|High|Medium|Low)$ ]] || rmf_die "severity must be Critical, High, Medium, or Low"

  alert_id="ALT-$(date +%s)"

  {
    if [[ -f $alerts_log ]]; then
      cat "$alerts_log"
    else
      printf -- 'Security Alerts Log\n'
      printf -- 'System: %s\n' "$RMF_SYSTEM"
      printf -- '========================================\n\n'
    fi
    printf -- 'Alert ID: %s\n' "$alert_id"
    printf -- 'Title: %s\n' "$alert_title"
    printf -- 'Description: %s\n' "$alert_desc"
    printf -- 'Severity: %s\n' "$severity"
    printf -- 'Source: %s\n' "$alert_source"
    printf -- 'Status: Open\n'
    printf -- 'Created: %s\n' "$(rmf_today)"
    printf -- '----------------------------------------\n'
  } > "$alerts_log"

  rmf_info "Alert $alert_id created: $alert_title"
  cat "$alerts_log"
  exit 0
fi

rmf_die "specify --add, --list, or --resolve (try --help)"
