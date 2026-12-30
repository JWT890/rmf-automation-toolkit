#!/bin/bash
# Implement: Validate that implemented controls are actually working.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: implementation_validator.sh [--system NAME] --control ID [--fix]
  Validates that a NIST 800-53 control has been properly implemented.
  Use --fix to attempt automatic remediation of validation failures."

RMF_SYSTEM=""
control_id=""
fix=0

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
    --fix)
      fix=1
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

[[ -n $RMF_SYSTEM ]] || rmf_die "--system is required (try --help)"
[[ -n $control_id ]] || rmf_die "--control is required (try --help)"

rmf_prepare_system

validate_dir="$RMF_SYSTEM_DIR/implement/validation"
mkdir -p "$validate_dir"

validation_file="$validate_dir/${control_id}_validation.txt"

pass=0
fail=0
warn=0

record_result() {
  local result=$1
  local message=$2
  case $result in
    pass) ((pass+=1)) ;;
    fail) ((fail+=1)) ;;
    warn) ((warn+=1)) ;;
  esac
  printf -- '[%s] %s\n' "$result" "$message" | tee -a "$validation_file" >&2
}

{
  printf -- 'Control Implementation Validation\n'
  printf -- '=================================\n'
  printf -- 'System: %s\n' "$RMF_SYSTEM"
  printf -- 'Control: %s\n' "$control_id"
  printf -- 'Date: %s\n' "$(rmf_today)"
  printf -- 'Time: %s\n' "$(rmf_now)"
  printf -- 'Auto-fix: %s\n' "$([ $fix -eq 1 ] && echo 'enabled' || echo 'disabled')"
  printf -- '\n'
} > "$validation_file"

rmf_info "Validating control implementation: $control_id"

case $control_id in
  AC-6)
    # Validate least privilege - no non-root UID 0
    rmf_info "Validating AC-6: Least Privilege"
    uid0=$(awk -F: '($3 == 0) {print $1}' /etc/passwd 2>/dev/null | grep -v '^root$' || true)
    if [[ -z $uid0 ]]; then
      record_result pass "No non-root UID 0 accounts found"
    else
      record_result fail "Non-root UID 0 accounts found: $uid0"
      if (( fix == 1 )); then
        rmf_warn "Auto-fix not available for AC-6 - manual intervention required"
      fi
    fi
    ;;
  AC-17)
    # Validate remote access - SSH root login disabled
    rmf_info "Validating AC-17: Remote Access"
    if [[ -f /etc/ssh/sshd_config ]]; then
      permit_root=$(grep -i 'PermitRootLogin' /etc/ssh/sshd_config 2>/dev/null | awk '{print $2}' || echo "yes")
      if [[ "$permit_root" == "no" ]]; then
        record_result pass "SSH root login is disabled"
      else
        record_result fail "SSH root login is permitted: $permit_root"
        if (( fix == 1 )); then
          sed -i 's/^PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config
          record_result warn "Auto-fixed: Set PermitRootLogin to no"
        fi
      fi
    else
      record_result warn "sshd_config not found"
    fi
    ;;
  AU-2)
    # Validate event logging - rsyslog active
    rmf_info "Validating AU-2: Event Logging"
    if command -v systemctl >/dev/null 2>&1 && systemctl is-active rsyslog >/dev/null 2>&1; then
      record_result pass "rsyslog service is active"
    else
      record_result fail "rsyslog service is not active"
      if (( fix == 1 )); then
        systemctl start rsyslog 2>/dev/null && record_result warn "Auto-fixed: Started rsyslog" || record_result fail "Auto-fix failed for rsyslog"
      fi
    fi
    ;;
  AU-6)
    # Validate audit record review - auditd active
    rmf_info "Validating AU-6: Audit Record Review"
    if command -v systemctl >/dev/null 2>&1 && systemctl is-active auditd >/dev/null 2>&1; then
      record_result pass "auditd service is active"
    else
      record_result fail "auditd service is not active"
      if (( fix == 1 )); then
        systemctl start auditd 2>/dev/null && record_result warn "Auto-fixed: Started auditd" || record_result fail "Auto-fix failed for auditd"
      fi
    fi
    ;;
  CM-6)
    # Validate configuration settings - password policies
    rmf_info "Validating CM-6: Configuration Settings"
    all_set=1
    for key in PASS_MAX_DAYS PASS_MIN_DAYS PASS_WARN_AGE; do
      val=$(rmf_defs_value "/etc/login.defs" "$key" 2>/dev/null || echo "NOT_SET")
      case $key in
        PASS_MAX_DAYS) expected="90" ;;
        PASS_MIN_DAYS) expected="1" ;;
        PASS_WARN_AGE) expected="7" ;;
      esac
      if [[ "$val" == "$expected" ]]; then
        record_result pass "$key = $val"
      else
        record_result fail "$key = $val (expected $expected)"
        all_set=0
        if (( fix == 1 )); then
          rmf_set_defs_key "/etc/login.defs" "$key" "$expected"
          record_result warn "Auto-fixed: Set $key = $expected"
        fi
      fi
    done
    ;;
  SC-7)
    # Validate boundary protection - firewall
    rmf_info "Validating SC-7: Boundary Protection"
    if command -v iptables >/dev/null 2>&1 || command -v nft >/dev/null 2>&1 || command -v ufw >/dev/null 2>&1; then
      record_result pass "Firewall tooling is available"
    else
      record_result fail "No firewall tooling detected"
    fi
    ;;
  SC-13)
    # Validate cryptographic protection - disk encryption
    rmf_info "Validating SC-13: Cryptographic Protection"
    if lsblk 2>/dev/null | grep -q crypt; then
      record_result pass "Disk encryption detected"
    else
      record_result fail "No disk encryption detected"
    fi
    ;;
  SI-2)
    # Validate flaw remediation - pending updates
    rmf_info "Validating SI-2: Flaw Remediation"
    if command -v apt >/dev/null 2>&1; then
      updatable=$(apt list --upgradable 2>/dev/null | tail -n +2 | wc -l)
      if (( updatable == 0 )); then
        record_result pass "No pending updates"
      else
        record_result warn "$updatable packages need updates"
        if (( fix == 1 )); then
          apt-get upgrade -y 2>/dev/null && record_result warn "Auto-fixed: Applied updates" || record_result fail "Auto-fix failed for updates"
        fi
      fi
    else
      record_result warn "apt not available for update check"
    fi
    ;;
  SI-3)
    # Validate malicious code protection - AV
    rmf_info "Validating SI-3: Malicious Code Protection"
    if command -v clamscan >/dev/null 2>&1 || command -v freshclam >/dev/null 2>&1; then
      record_result pass "Antivirus tooling is available"
    else
      record_result fail "No antivirus tooling detected"
    fi
    ;;
  SI-4)
    # Validate system monitoring
    rmf_info "Validating SI-4: System Monitoring"
    if command -v auditd >/dev/null 2>&1 || command -v rsyslogd >/dev/null 2>&1; then
      record_result pass "System monitoring tooling is available"
    else
      record_result fail "No system monitoring tooling detected"
    fi
    ;;
  *)
    rmf_die "No validation procedure defined for control: $control_id"
    ;;
esac

{
  printf -- '\nValidation Summary:\n'
  printf -- '-------------------\n'
  printf -- 'PASS:  %d\n' "$pass"
  printf -- 'FAIL:  %d\n' "$fail"
  printf -- 'WARN:  %d\n' "$warn"
  printf -- 'Total: %d\n' "$((pass + fail + warn))"
  printf -- '\n'
  if (( fail > 0 )); then
    printf -- 'Overall: VALIDATION FAILED - %d control(s) need remediation\n' "$fail"
  elif (( warn > 0 )); then
    printf -- 'Overall: VALIDATION PASSED WITH WARNINGS - %d item(s) need review\n' "$warn"
  else
    printf -- 'Overall: VALIDATION PASSED\n'
  fi
} >> "$validation_file"

rmf_info "Validation complete. Results: $validation_file"
cat "$validation_file"
