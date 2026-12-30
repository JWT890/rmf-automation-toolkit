#!/bin/bash
# Monitor: Automated log analysis and anomaly detection for continuous monitoring.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: log_monitor_auto.sh [--system NAME] [--log-file PATH] [--pattern PATTERN] [--hours HOURS] [--alert]
  Automatically analyzes system logs for security anomalies and generates alerts."

RMF_SYSTEM=""
log_file="/var/log/auth.log"
pattern=""
hours=24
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
    --log-file)
      [[ $# -ge 2 ]] || rmf_die "--log-file requires a path"
      log_file=$2
      shift 2
      ;;
    --log-file=*)
      log_file=${1#*=}
      shift
      ;;
    --pattern)
      [[ $# -ge 2 ]] || rmf_die "--pattern requires a value"
      pattern=$2
      shift 2
      ;;
    --pattern=*)
      pattern=${1#*=}
      shift
      ;;
    --hours)
      [[ $# -ge 2 ]] || rmf_die "--hours requires a value"
      hours=$2
      shift 2
      ;;
    --hours=*)
      hours=${1#*=}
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
[[ -f $log_file ]] || rmf_die "log file not found: $log_file"

rmf_prepare_system

monitor_dir="$RMF_SYSTEM_DIR/monitoring"
mkdir -p "$monitor_dir"

anomaly_file="$monitor_dir/log_anomalies_$(date +%Y%m%d_%H%M%S).txt"

rmf_info "Analyzing log file: $log_file (last $hours hours)"

anomaly_count=0

# Default patterns if none specified
if [[ -z $pattern ]]; then
  patterns=(
    "Failed password"
    "authentication failure"
    "session opened for user root"
    "sudo:"
    "su:"
    "pam_unix"
  )
else
  patterns=("$pattern")
fi

{
  printf -- 'Log Anomaly Detection Report\n'
  printf -- '============================\n'
  printf -- 'System: %s\n' "$RMF_SYSTEM"
  printf -- 'Log File: %s\n' "$log_file"
  printf -- 'Time Window: Last %d hours\n' "$hours"
  printf -- 'Date: %s\n' "$(rmf_today)"
  printf -- 'Time: %s\n' "$(rmf_now)"
  printf -- '\n'

  since_date=$(date -d "-$hours hours" '+%b %_d %H:%M' 2>/dev/null || date -v-${hours}H '+%b %_d %H:%M' 2>/dev/null || echo "")

  for pat in "${patterns[@]}"; do
    printf -- '--- Pattern: %s ---\n' "$pat"
    matches=0
    if [[ -n $since_date ]]; then
      matches=$(awk -v since="$since_date" '
        $0 ~ since,0 {
          if ($0 ~ /'"$pat"'/) print
        }
      ' "$log_file" 2>/dev/null | wc -l || echo "0")
    else
      matches=$(grep -c "$pat" "$log_file" 2>/dev/null || echo "0")
    fi
    printf -- 'Matches: %s\n' "$matches"
    if (( matches > 0 )); then
      ((anomaly_count += matches))
      grep "$pat" "$log_file" 2>/dev/null | tail -10 || true
    fi
    printf -- '\n'
  done

  printf -- '\nSummary:\n'
  printf -- '--------\n'
  printf -- 'Total anomalies detected: %d\n' "$anomaly_count"
  printf -- 'Severity: %s\n' "$([ $anomaly_count -gt 10 ] && echo 'HIGH' || ([ $anomaly_count -gt 0 ] && echo 'MEDIUM' || echo 'LOW'))"
} > "$anomaly_file"

rmf_info "Log analysis complete. Anomalies: $anomaly_file"
cat "$anomaly_file"

# Generate alert if requested and anomalies found
if (( alert == 1 )) && (( anomaly_count > 0 )); then
  alert_dir="$RMF_SYSTEM_DIR/alerts"
  mkdir -p "$alert_dir"
  alert_id="ALT-$(date +%s)"
  severity="MEDIUM"
  (( anomaly_count > 10 )) && severity="HIGH"

  {
    if [[ -f "$alert_dir/alerts_log.txt" ]]; then
      cat "$alert_dir/alerts_log.txt"
    else
      printf -- 'Security Alerts Log\n'
      printf -- 'System: %s\n' "$RMF_SYSTEM"
      printf -- '========================================\n\n'
    fi
    printf -- 'Alert ID: %s\n' "$alert_id"
    printf -- 'Title: Log Anomaly Detection\n'
    printf -- 'Description: %d anomalies detected in %s over last %d hours\n' "$anomaly_count" "$log_file" "$hours"
    printf -- 'Severity: %s\n' "$severity"
    printf -- 'Source: Automated Log Monitor\n'
    printf -- 'Status: Open\n'
    printf -- 'Created: %s\n' "$(rmf_today)"
    printf -- '----------------------------------------\n'
  } > "$alert_dir/alerts_log.txt"

  rmf_info "Alert generated: $alert_id (Severity: $severity)"
fi
