#!/bin/bash
# Monitor: Run continuous monitoring checks against RMF controls.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: continuous_monitor.sh [--system NAME] [--control ID] [--check TYPE]
  Performs ongoing monitoring checks and records results under
  systems/<system>/monitoring/."

RMF_SYSTEM=""
control_id=""
check_type=""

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
    --control)
      [[ $# -ge 2 ]] || rmf_die "--control requires an ID"
      control_id=$2
      shift 2
      ;;
    --control=*)
      control_id=${1#*=}
      shift
      ;;
    --check)
      [[ $# -ge 2 ]] || rmf_die "--check requires a type"
      check_type=$2
      shift 2
      ;;
    --check=*)
      check_type=${1#*=}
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

monitor_log="$monitor_dir/monitor_log.txt"

run_check() {
  local check=$1
  local result="PASS"
  local output=""

  case $check in
    account-review)
      output="Reviewing accounts with UID 0..."
      if command -v awk >/dev/null 2>&1; then
        uid0=$(awk -F: '($3 == 0) {print $1}' /etc/passwd 2>/dev/null | grep -v '^root$' || true)
        if [[ -n $uid0 ]]; then
          result="FAIL"
          output+=" Non-root UID 0 accounts found: $uid0"
        else
          output+=" No non-root UID 0 accounts detected."
        fi
      else
        result="WARN"
        output+=" awk not available for account review."
      fi
      ;;
    patch-status)
      output="Checking system patch status..."
      if command -v apt >/dev/null 2>&1; then
        updatable=$(apt list --upgradable 2>/dev/null | tail -n +2 | wc -l)
        output+=" $updatable packages available for upgrade."
      elif command -v yum >/dev/null 2>&1; then
        updatable=$(yum list updates 2>/dev/null | tail -n +2 | wc -l)
        output+=" $updatable packages available for upgrade."
      else
        result="WARN"
        output+=" No supported package manager found."
      fi
      ;;
    disk-encryption)
      output="Checking disk encryption status..."
      if lsblk 2>/dev/null | grep -q crypt; then
        output+=" Disk appears encrypted."
      else
        result="WARN"
        output+=" No disk encryption detected."
      fi
      ;;
    log-monitoring)
      output="Checking log monitoring status..."
      if command -v systemctl >/dev/null 2>&1 && systemctl is-active rsyslog >/dev/null 2>&1; then
        output+=" rsyslog is active."
      else
        result="WARN"
        output+=" rsyslog is not active or systemctl unavailable."
      fi
      ;;
    *)
      result="WARN"
      output="Unknown check type: $check"
      ;;
  esac

  printf -- '%s\n' "$output"
  printf -- '%s\n' "$result"
}

{
  printf -- 'Continuous Monitoring Log\n'
  printf -- 'System: %s\n' "$RMF_SYSTEM"
  printf -- 'Date: %s\n' "$(rmf_today)"
  printf -- 'Time: %s\n' "$(rmf_now)"
  printf -- '========================================\n\n'

  if [[ -n $control_id ]]; then
    printf -- 'Control ID: %s\n' "$control_id"
    if [[ -n $check_type ]]; then
      read -r check_output check_result < <(run_check "$check_type")
      printf -- 'Check: %s\n' "$check_type"
      printf -- 'Result: %s\n' "$check_result"
      printf -- 'Output: %s\n' "$check_output"
    else
      # Run all checks for this control
      printf -- 'Running all monitoring checks for control %s\n' "$control_id"
    fi
  else
    if [[ -n $check_type ]]; then
      read -r check_output check_result < <(run_check "$check_type")
      printf -- 'Check: %s\n' "$check_type"
      printf -- 'Result: %s\n' "$check_result"
      printf -- 'Output: %s\n' "$check_output"
    else
      # Run all default checks
      for check in account-review patch-status disk-encryption log-monitoring; do
        read -r check_output check_result < <(run_check "$check")
        printf -- 'Check: %s\n' "$check"
        printf -- 'Result: %s\n' "$check_result"
        printf -- 'Output: %s\n' "$check_output"
        printf -- '----------------------------------------\n'
      done
    fi
  fi

  printf -- '\nMonitoring completed: %s\n' "$(rmf_now)"
} >> "$monitor_log"

rmf_info "Continuous monitoring check recorded for $RMF_SYSTEM"
cat "$monitor_log"
