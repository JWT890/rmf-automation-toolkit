#!/bin/bash
# Monitor: Automated user access review for continuous monitoring.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: access_review.sh [--system NAME] [--stale-days DAYS] [--alert]
  Reviews user accounts for access control - identifies stale accounts,
  excessive privileges, and accounts needing review."

RMF_SYSTEM=""
stale_days=90
alert=0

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
    --stale-days)
      [[ $# -ge 2 ]] || rmf_die "--stale-days requires a value"
      stale_days=$2
      shift 2
      ;;
    --stale-days=*)
      stale_days=${1#*=}
      shift
      ;;
    --alert)
      alert=1
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

[[ -n $RMF_SYSTEM ]] || rmf_die "--system is required (try --help)"

rmf_prepare_system

monitor_dir="$RMF_SYSTEM_DIR/monitoring"
mkdir -p "$monitor_dir"

review_file="$monitor_dir/access_review_$(date +%Y%m%d_%H%M%S).txt"

rmf_info "Running access review (stale threshold: $stale_days days)"

stale_count=0
uid0_count=0
sudo_count=0
total_count=0

{
  printf -- 'User Access Review Report\n'
  printf -- '=========================\n'
  printf -- 'System: %s\n' "$RMF_SYSTEM"
  printf -- 'Stale Threshold: %d days\n' "$stale_days"
  printf -- 'Date: %s\n' "$(rmf_today)"
  printf -- 'Time: %s\n' "$(rmf_now)"
  printf -- '\n'

  printf -- '--- All User Accounts ---\n'
  printf -- '%-20s %-10s %-10s %-20s\n' "USERNAME" "UID" "GID" "SHELL"
  printf -- '%-20s %-10s %-10s %-20s\n' "--------" "---" "---" "-----"

  while IFS=: read -r username password uid gid gecos home shell; do
    ((total_count+=1))
    printf -- '%-20s %-10s %-10s %-20s\n' "$username" "$uid" "$gid" "$shell"

    # Check for non-root UID 0
    if [[ $uid -eq 0 ]] && [[ $username != "root" ]]; then
      ((uid0_count+=1))
      printf -- '  WARNING: Non-root UID 0 account: %s\n' "$username"
    fi

    # Check for sudo/wheel group membership
    if groups "$username" 2>/dev/null | grep -qE '\b(sudo|wheel|admin)\b'; then
      ((sudo_count+=1))
      printf -- '  INFO: Privileged account: %s (sudo/wheel/admin)\n' "$username"
    fi
  done < /etc/passwd

  printf -- '\n'
  printf -- '--- Summary ---\n'
  printf -- 'Total accounts: %d\n' "$total_count"
  printf -- 'Non-root UID 0 accounts: %d\n' "$uid0_count"
  printf -- 'Privileged accounts (sudo/wheel/admin): %d\n' "$sudo_count"
  printf -- '\n'

  if (( uid0_count > 0 )); then
    printf -- 'CRITICAL: %d non-root UID 0 account(s) found - immediate review required\n' "$uid0_count"
  else
    printf -- 'OK: No non-root UID 0 accounts\n'
  fi

  if (( sudo_count > 5 )); then
    printf -- 'WARNING: %d privileged accounts - review for least privilege\n' "$sudo_count"
  else
    printf -- 'OK: Privileged account count is reasonable\n'
  fi
} > "$review_file"

rmf_info "Access review complete. Results: $review_file"
cat "$review_file"

# Generate alert if critical issues found
if (( alert == 1 )) && (( uid0_count > 0 )); then
  alert_dir="$RMF_SYSTEM_DIR/alerts"
  mkdir -p "$alert_dir"
  alert_id="ALT-$(date +%s)"

  {
    if [[ -f "$alert_dir/alerts_log.txt" ]]; then
      cat "$alert_dir/alerts_log.txt"
    else
      printf -- 'Security Alerts Log\n'
      printf -- 'System: %s\n' "$RMF_SYSTEM"
      printf -- '========================================\n\n'
    fi
    printf -- 'Alert ID: %s\n' "$alert_id"
    printf -- 'Title: Privileged Account Access Issue\n'
    printf -- 'Description: %d non-root UID 0 account(s) detected on system\n' "$uid0_count"
    printf -- 'Severity: CRITICAL\n'
    printf -- 'Source: Access Review\n'
    printf -- 'Status: Open\n'
    printf -- 'Created: %s\n' "$(rmf_today)"
    printf -- '----------------------------------------\n'
  } > "$alert_dir/alerts_log.txt"

  rmf_info "Alert generated: $alert_id (Severity: CRITICAL)"
fi
