#!/bin/bash
# Monitor: Detect unauthorized configuration changes (configuration drift).

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: config_drift_detector.sh [--system NAME] --baseline FILE [--check FILE] [--alert]
  Compares current system configuration against a baseline to detect drift.
  Baselines can be created by exporting current known-good config."

RMF_SYSTEM=""
baseline_file=""
check_file=""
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
    --baseline)
      [[ $# -ge 2 ]] || rmf_die "--baseline requires a file path"
      baseline_file=$2
      shift 2
      ;;
    --baseline=*)
      baseline_file=${1#*=}
      shift
      ;;
    --check)
      [[ $# -ge 2 ]] || rmf_die "--check requires a file path"
      check_file=$2
      shift 2
      ;;
    --check=*)
      check_file=${1#*=}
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
[[ -n $baseline_file ]] || rmf_die "--baseline is required (try --help)"
[[ -f $baseline_file ]] || rmf_die "baseline file not found: $baseline_file"

rmf_prepare_system

# If no check file specified, generate current config snapshot
if [[ -z $check_file ]]; then
  check_file="$RMF_SYSTEM_DIR/monitoring/config_snapshot_$(date +%Y%m%d_%H%M%S).txt"
  {
    printf -- '--- /etc/passwd ---\n'
    cat /etc/passwd 2>/dev/null || echo "unavailable"
    printf -- '\n--- /etc/group ---\n'
    cat /etc/group 2>/dev/null || echo "unavailable"
    printf -- '\n--- /etc/login.defs ---\n'
    cat /etc/login.defs 2>/dev/null || echo "unavailable"
    printf -- '\n--- /etc/ssh/sshd_config ---\n'
    cat /etc/ssh/sshd_config 2>/dev/null || echo "unavailable"
    printf -- '\n--- Running Services ---\n'
    systemctl list-units --type=service --state=running 2>/dev/null || service --status-all 2>/dev/null || echo "unavailable"
    printf -- '\n--- Open Ports ---\n'
    ss -tuln 2>/dev/null || netstat -tuln 2>/dev/null || echo "unavailable"
  } > "$check_file"
  rmf_info "Generated config snapshot: $check_file"
fi

[[ -f $check_file ]] || rmf_die "check file not found: $check_file"

monitor_dir="$RMF_SYSTEM_DIR/monitoring"
mkdir -p "$monitor_dir"

drift_file="$monitor_dir/config_drift_$(date +%Y%m%d_%H%M%S).txt"

rmf_info "Detecting configuration drift between baseline and current config"

drift_count=0

{
  printf -- 'Configuration Drift Detection Report\n'
  printf -- '=====================================\n'
  printf -- 'System: %s\n' "$RMF_SYSTEM"
  printf -- 'Baseline: %s\n' "$baseline_file"
  printf -- 'Current: %s\n' "$check_file"
  printf -- 'Date: %s\n' "$(rmf_today)"
  printf -- 'Time: %s\n' "$(rmf_now)"
  printf -- '\n'

  # Use diff to compare baseline and current
  if diff_output=$(diff "$baseline_file" "$check_file" 2>&1); then
    printf -- 'No configuration drift detected.\n'
  else
    printf -- 'Drift detected!\n\n'
    printf -- '%s\n' "$diff_output"
    drift_count=$(printf -- '%s\n' "$diff_output" | grep -c '^[<>]' || echo "0")
    printf -- '\nTotal changes detected: %s\n' "$drift_count"
  fi
} > "$drift_file"

rmf_info "Drift detection complete. Changes: $drift_count"
cat "$drift_file"

# Generate alert if drift found and alert requested
if (( alert == 1 )) && (( drift_count > 0 )); then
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
    printf -- 'Title: Configuration Drift Detected\n'
    printf -- 'Description: %d configuration changes detected between baseline and current state\n' "$drift_count"
    printf -- 'Severity: HIGH\n'
    printf -- 'Source: Configuration Drift Detector\n'
    printf -- 'Status: Open\n'
    printf -- 'Created: %s\n' "$(rmf_today)"
    printf -- '----------------------------------------\n'
  } > "$alert_dir/alerts_log.txt"

  rmf_info "Alert generated: $alert_id (Severity: HIGH)"
fi
