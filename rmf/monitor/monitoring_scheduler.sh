#!/bin/bash
# Monitor: Schedule recurring monitoring checks via cron.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: monitoring_scheduler.sh [--system NAME] [--install] [--remove] [--list] [--frequency {daily|weekly|monthly}]
  Installs, removes, or lists cron jobs for recurring RMF monitoring checks."

RMF_SYSTEM=""
install=0
remove=0
list_jobs=0
frequency="daily"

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
    --install)
      install=1
      shift
      ;;
    --remove)
      remove=1
      shift
      ;;
    --list)
      list_jobs=1
      shift
      ;;
    --frequency)
      [[ $# -ge 2 ]] || rmf_die "--frequency requires a value"
      frequency=$2
      shift 2
      ;;
    --frequency=*)
      frequency=${1#*=}
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

[[ -n $RMF_SYSTEM ]] || rmf_die "--system is required (try --help)"
[[ "$frequency" =~ ^(daily|weekly|monthly)$ ]] || rmf_die "--frequency must be: daily, weekly, or monthly"

rmf_prepare_system

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# Determine cron schedule based on frequency
case $frequency in
  daily) cron_schedule="0 2 * * *" ;;      # 2:00 AM daily
  weekly) cron_schedule="0 2 * * 0" ;;     # 2:00 AM Sunday
  monthly) cron_schedule="0 2 1 * *" ;;    # 2:00 AM 1st of month
esac

# Cron job definitions
declare -a cron_jobs=(
  "$cron_schedule $SCRIPT_DIR/rmf/monitor/continuous_monitor.sh --system $RMF_SYSTEM --check account-review >> $SCRIPT_DIR/systems/$RMF_SYSTEM/monitoring/cron_account_review.log 2>&1"
  "$cron_schedule $SCRIPT_DIR/rmf/monitor/continuous_monitor.sh --system $RMF_SYSTEM --check patch-status >> $SCRIPT_DIR/systems/$RMF_SYSTEM/monitoring/cron_patch_status.log 2>&1"
  "$cron_schedule $SCRIPT_DIR/rmf/monitor/log_monitor_auto.sh --system $RMF_SYSTEM --log-file /var/log/auth.log --hours 24 --alert >> $SCRIPT_DIR/systems/$RMF_SYSTEM/monitoring/cron_log_monitor.log 2>&1"
  "$cron_schedule $SCRIPT_DIR/rmf/monitor/access_review.sh --system $RMF_SYSTEM --stale-days 90 --alert >> $SCRIPT_DIR/systems/$RMF_SYSTEM/monitoring/cron_access_review.log 2>&1"
)

cron_comment="# Bash-RMF monitoring jobs for system: $RMF_SYSTEM (installed: $(rmf_today))"

if (( install == 1 )); then
  rmf_info "Installing monitoring cron jobs for system: $RMF_SYSTEM (frequency: $frequency)"

  # Create systems directory if needed
  mkdir -p "$SCRIPT_DIR/systems/$RMF_SYSTEM/monitoring"

  # Write cron jobs to a temp file
  cron_tmp=$(mktemp)

  # Export existing crontab
  crontab -l 2>/dev/null > "$cron_tmp" || true

  # Remove any existing Bash-RMF jobs for this system
  grep -v "Bash-RMF.*$RMF_SYSTEM" "$cron_tmp" > "${cron_tmp}.clean" 2>/dev/null || true
  mv "${cron_tmp}.clean" "$cron_tmp"

  # Add comment and new jobs
  {
    cat "$cron_tmp"
    printf -- '\n%s\n' "$cron_comment"
    for job in "${cron_jobs[@]}"; do
      printf -- '%s\n' "$job"
    done
  } | crontab -

  rmf_info "Installed ${#cron_jobs[@]} monitoring cron jobs"
  crontab -l | grep "Bash-RMF.*$RMF_SYSTEM"

elif (( remove == 1 )); then
  rmf_info "Removing monitoring cron jobs for system: $RMF_SYSTEM"

  cron_tmp=$(mktemp)
  crontab -l 2>/dev/null > "$cron_tmp" || true

  grep -v "Bash-RMF.*$RMF_SYSTEM" "$cron_tmp" > "${cron_tmp}.clean" 2>/dev/null || true
  mv "${cron_tmp}.clean" "$cron_tmp"

  crontab "$cron_tmp"
  rmf_info "Removed monitoring cron jobs for system: $RMF_SYSTEM"

elif (( list_jobs == 1 )); then
  rmf_info "Listing monitoring cron jobs for system: $RMF_SYSTEM"
  crontab -l 2>/dev/null | grep "Bash-RMF.*$RMF_SYSTEM" || echo "No monitoring cron jobs found for system: $RMF_SYSTEM"

else
  rmf_die "Specify --install, --remove, or --list (try --help)"
fi
