#!/bin/bash
# Implement: Automatically collect system evidence for RMF controls.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: evidence_auto_collect.sh [--system NAME] --control ID [--type {config|log|scan|policy}]
  Automatically collects system state evidence for NIST 800-53 controls.
  TYPE determines what kind of evidence to collect."

RMF_SYSTEM=""
control_id=""
evidence_type="config"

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
    --type)
      [[ $# -ge 2 ]] || rmf_die "--type requires a value"
      evidence_type=$2
      shift 2
      ;;
    --type=*)
      evidence_type=${1#*=}
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

[[ -n $RMF_SYSTEM ]] || rmf_die "--system is required (try --help)"
[[ -n $control_id ]] || rmf_die "--control is required (try --help)"
[[ "$evidence_type" =~ ^(config|log|scan|policy)$ ]] || rmf_die "--type must be: config, log, scan, or policy"

rmf_prepare_system

evidence_dir="$RMF_SYSTEM_DIR/evidence/${control_id}"
mkdir -p "$evidence_dir"

timestamp=$(date +%Y%m%d_%H%M%S)
evidence_file="$evidence_dir/${evidence_type}_${timestamp}.txt"

rmf_info "Auto-collecting $evidence_type evidence for control $control_id"

collect_config_evidence() {
  {
    printf -- 'Configuration Evidence\n'
    printf -- '======================\n'
    printf -- 'Control: %s\n' "$control_id"
    printf -- 'Collected: %s\n' "$(rmf_now)"
    printf -- 'Host: %s\n' "$(hostname 2>/dev/null || echo 'unknown')"
    printf -- '\n'

    printf -- '--- Running Services ---\n'
    systemctl list-units --type=service --state=running 2>/dev/null || service --status-all 2>/dev/null || echo "Unable to list services"
    printf -- '\n'

    printf -- '--- Installed Packages ---\n'
    dpkg -l 2>/dev/null | head -50 || rpm -qa 2>/dev/null | head -50 || echo "Unable to list packages"
    printf -- '\n'

    printf -- '--- Kernel Parameters ---\n'
    sysctl -a 2>/dev/null || echo "sysctl not available"
    printf -- '\n'

    printf -- '--- Mounted Filesystems ---\n'
    mount 2>/dev/null || echo "mount not available"
    printf -- '\n'

    printf -- '--- Network Configuration ---\n'
    ip addr 2>/dev/null || ifconfig 2>/dev/null || echo "Network config unavailable"
    printf -- '\n'

    printf -- '--- Firewall Rules ---\n'
    iptables -L 2>/dev/null || nft list ruleset 2>/dev/null || ufw status 2>/dev/null || echo "Firewall rules unavailable"
  } > "$evidence_file"
}

collect_log_evidence() {
  {
    printf -- 'Log Evidence\n'
    printf -- '============\n'
    printf -- 'Control: %s\n' "$control_id"
    printf -- 'Collected: %s\n' "$(rmf_now)"
    printf -- '\n'

    printf -- '--- Auth Logs ---\n'
    tail -100 /var/log/auth.log 2>/dev/null || tail -100 /var/log/secure 2>/dev/null || echo "Auth logs unavailable"
    printf -- '\n'

    printf -- '--- System Logs ---\n'
    tail -100 /var/log/syslog 2>/dev/null || tail -100 /var/log/messages 2>/dev/null || echo "System logs unavailable"
    printf -- '\n'

    printf -- '--- Audit Logs ---\n'
    tail -100 /var/log/audit/audit.log 2>/dev/null || echo "Audit logs unavailable"
    printf -- '\n'

    printf -- '--- Failed Login Attempts ---\n'
    lastb 2>/dev/null | head -20 || echo "Failed login data unavailable"
  } > "$evidence_file"
}

collect_scan_evidence() {
  {
    printf -- 'Scan Evidence\n'
    printf -- '=============\n'
    printf -- 'Control: %s\n' "$control_id"
    printf -- 'Collected: %s\n' "$(rmf_now)"
    printf -- '\n'

    printf -- '--- Open Ports ---\n'
    ss -tuln 2>/dev/null || netstat -tuln 2>/dev/null || echo "Port scan unavailable"
    printf -- '\n'

    printf -- '--- Listening Services ---\n'
    lsof -i 2>/dev/null || echo "lsof not available"
    printf -- '\n'

    printf -- '--- Running Processes ---\n'
    ps aux 2>/dev/null || echo "Process list unavailable"
    printf -- '\n'

    printf -- '--- User Sessions ---\n'
    w 2>/dev/null || echo "Session info unavailable"
  } > "$evidence_file"
}

collect_policy_evidence() {
  {
    printf -- 'Policy Evidence\n'
    printf -- '===============\n'
    printf -- 'Control: %s\n' "$control_id"
    printf -- 'Collected: %s\n' "$(rmf_now)"
    printf -- '\n'

    printf -- '--- Password Policy ---\n'
    cat /etc/login.defs 2>/dev/null || echo "login.defs unavailable"
    printf -- '\n'

    printf -- '--- PAM Configuration ---\n'
    ls /etc/pam.d/ 2>/dev/null || echo "PAM config unavailable"
    printf -- '\n'

    printf -- '--- SSH Configuration ---\n'
    cat /etc/ssh/sshd_config 2>/dev/null || echo "sshd_config unavailable"
    printf -- '\n'

    printf -- '--- Sudoers Configuration ---\n'
    cat /etc/sudoers 2>/dev/null || echo "sudoers unavailable"
    printf -- '\n'

    printf -- '--- Systemd Units ---\n'
    systemctl list-unit-files 2>/dev/null || echo "systemd units unavailable"
  } > "$evidence_file"
}

case $evidence_type in
  config) collect_config_evidence ;;
  log) collect_log_evidence ;;
  scan) collect_scan_evidence ;;
  policy) collect_policy_evidence ;;
esac

# Also update the evidence log
evidence_log="$RMF_SYSTEM_DIR/evidence_log.txt"
{
  if [[ -f $evidence_log ]]; then
    cat "$evidence_log"
  else
    printf -- 'Evidence Collection Log\n'
    printf -- 'System: %s\n' "$RMF_SYSTEM"
    printf -- '========================================\n\n'
  fi
  printf -- 'Control ID: %s\n' "$control_id"
  printf -- 'Evidence Type: %s\n' "$evidence_type"
  printf -- 'File: %s\n' "$evidence_file"
  printf -- 'Collected: %s\n' "$(rmf_today)"
  printf -- '----------------------------------------\n'
} > "$evidence_log"

rmf_info "Evidence collected: $evidence_file"
rmf_info "Evidence log updated: $evidence_log"
cat "$evidence_file" | head -20
echo "..."
echo "(Full evidence in $evidence_file)"
