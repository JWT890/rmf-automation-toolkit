#!/bin/bash
# Monitor: Generate example/starter data for all Monitor step scripts.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: generate.sh [--system NAME] [--out DIR]
  Generates example/starter data for all Monitor step scripts:
  continuous_monitor.sh, alert_management.sh, incident_tracking.sh,
  log_monitor_auto.sh, config_drift_detector.sh, access_review.sh,
  monitoring_scheduler.sh."

RMF_SYSTEM=""
out_dir="."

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
    --out)
      [[ $# -ge 2 ]] || rmf_die "--out requires a directory"
      out_dir=$2
      shift 2
      ;;
    --out=*)
      out_dir=${1#*=}
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

[[ -n $RMF_SYSTEM ]] || rmf_die "--system is required (try --help)"

rmf_prepare_system

mkdir -p "$RMF_SYSTEM_DIR/monitor/config_drift" "$RMF_SYSTEM_DIR/monitor/access_review" "$RMF_SYSTEM_DIR/alerts" "$RMF_SYSTEM_DIR/incidents"

# Generate continuous monitoring log
{
  printf -- 'Continuous Monitoring Log\n'
  printf -- 'System: %s\n' "$RMF_SYSTEM"
  printf -- 'Date: %s\n' "$(rmf_today)"
  printf -- 'Time: %s\n' "$(rmf_now)"
  printf -- '========================================\n\n'
  printf -- 'Control ID: AC-6\n'
  printf -- 'Check: account-review\n'
  printf -- 'Result: PASS\n'
  printf -- 'Output: No non-root UID 0 accounts detected.\n'
  printf -- '----------------------------------------\n'
  printf -- 'Control ID: SC-7\n'
  printf -- 'Check: firewall-check\n'
  printf -- 'Result: PASS\n'
  printf -- 'Output: Firewall tooling available.\n'
  printf -- '----------------------------------------\n'
  printf -- '\nMonitoring completed: %s\n' "$(rmf_now)"
} > "$RMF_SYSTEM_DIR/monitor/monitor_log.txt"

# Generate alerts log
{
  printf -- 'Security Alerts Log\n'
  printf -- 'System: %s\n' "$RMF_SYSTEM"
  printf -- '========================================\n\n'
  printf -- 'Alert ID: ALT-1797193681\n'
  printf -- 'Title: Log Anomaly Detection\n'
  printf -- 'Description: 5 anomalies detected in /var/log/auth.log over last 24 hours\n'
  printf -- 'Severity: HIGH\n'
  printf -- 'Source: Automated Log Monitor\n'
  printf -- 'Status: Open\n'
  printf -- 'Created: %s\n' "$(rmf_today)"
  printf -- '----------------------------------------\n'
  printf -- 'Alert ID: ALT-1797193682\n'
  printf -- 'Title: Configuration Drift Detected\n'
  printf -- 'Description: 3 configuration changes detected between baseline and current state\n'
  printf -- 'Severity: HIGH\n'
  printf -- 'Source: Configuration Drift Detector\n'
  printf -- 'Status: Open\n'
  printf -- 'Created: %s\n' "$(rmf_today)"
  printf -- '----------------------------------------\n'
} > "$RMF_SYSTEM_DIR/alerts/alerts_log.txt"

# Generate incidents log
{
  printf -- 'Security Incidents Log\n'
  printf -- 'System: %s\n' "$RMF_SYSTEM"
  printf -- '========================================\n\n'
  printf -- 'Incident ID: INC-1797193682\n'
  printf -- 'Title: Data breach on web server\n'
  printf -- 'Description: Something bad happened\n'
  printf -- 'Severity: High\n'
  printf -- 'Detection Method: SIEM alert\n'
  printf -- 'Status: Open\n'
  printf -- 'Detected: %s\n' "$(rmf_today)"
  printf -- '----------------------------------------\n'
} > "$RMF_SYSTEM_DIR/incidents/incidents_log.txt"

# Generate config drift report
{
  printf -- 'Configuration Drift Detection Report\n'
  printf -- '=====================================\n'
  printf -- 'System: %s\n' "$RMF_SYSTEM"
  printf -- 'Baseline: baseline_config.txt\n'
  printf -- 'Current: config_snapshot_%s.txt\n' "$(date +%Y%m%d_%H%M%S)"
  printf -- 'Date: %s\n' "$(rmf_today)"
  printf -- 'Time: %s\n' "$(rmf_now)"
  printf -- '========================================\n\n'
  printf -- 'Drift detected!\n\n'
  printf -- '> /etc/passwd\n'
  printf -- '< /etc/passwd\n'
  printf -- '5 changes detected\n'
} > "$RMF_SYSTEM_DIR/monitor/config_drift/config_drift.txt"

# Generate access review
{
  printf -- 'User Access Review Report\n'
  printf -- '=========================\n'
  printf -- 'System: %s\n' "$RMF_SYSTEM"
  printf -- 'Stale Threshold: 90 days\n'
  printf -- 'Date: %s\n' "$(rmf_today)"
  printf -- 'Time: %s\n' "$(rmf_now)"
  printf -- '========================================\n\n'
  printf -- '--- All User Accounts ---\n'
  printf -- '%-20s %-10s %-10s %-20s\n' "USERNAME" "UID" "GID" "SHELL"
  printf -- '%-20s %-10s %-10s %-20s\n' "--------" "---" "---" "-----"
  printf -- '%-20s %-10s %-10s %-20s\n' "root" "0" "0" "/bin/bash"
  printf -- '%-20s %-10s %-10s %-20s\n' "daemon" "1" "1" "/usr/sbin/nologin"
  printf -- '%-20s %-10s %-10s %-20s\n' "bin" "2" "2" "/usr/sbin/nologin"
  printf -- '%-20s %-10s %-10s %-20s\n' "sys" "3" "3" "/bin/bash"
  printf -- '\n'
  printf -- '--- Summary ---\n'
  printf -- 'Total accounts: 4\n'
  printf -- 'Non-root UID 0 accounts: 0\n'
  printf -- 'Privileged accounts (sudo/wheel/admin): 1\n'
  printf -- '\n'
  printf -- 'OK: No non-root UID 0 accounts\n'
  printf -- 'OK: Privileged account count is reasonable\n'
} > "$RMF_SYSTEM_DIR/monitor/access_review/access_review.txt"

rmf_info "Monitor step example data generated for $RMF_SYSTEM"
echo ""
echo "Generated files:"
echo "  - $RMF_SYSTEM_DIR/monitor/monitor_log.txt"
echo "  - $RMF_SYSTEM_DIR/alerts/alerts_log.txt"
echo "  - $RMF_SYSTEM_DIR/incidents/incidents_log.txt"
echo "  - $RMF_SYSTEM_DIR/monitor/config_drift/config_drift.txt"
echo "  - $RMF_SYSTEM_DIR/monitor/access_review/access_review.txt"
