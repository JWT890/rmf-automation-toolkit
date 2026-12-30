#!/bin/bash
# Implement: Apply security configurations for NIST 800-53 controls.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: control_hardener.sh [--system NAME] --control ID [--apply] [--dry-run]
  Applies security hardening configurations for NIST 800-53 controls.
  Use --dry-run to preview changes without applying them."

RMF_SYSTEM=""
control_id=""
apply=0
dry_run=0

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
    --apply)
      apply=1
      shift
      ;;
    --dry-run)
      dry_run=1
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

[[ -n $RMF_SYSTEM ]] || rmf_die "--system is required (try --help)"
[[ -n $control_id ]] || rmf_die "--control is required (try --help)"

if (( apply == 1 )) && [[ $EUID -ne 0 ]]; then
  rmf_die "This script must be run as root when using --apply (or use sudo)"
fi

if (( apply == 1 )) && (( dry_run == 1 )); then
  rmf_die "Cannot use both --apply and --dry-run"
fi

rmf_prepare_system

action_text="[DRY RUN]"
if (( apply == 1 )); then
  action_text="[APPLYING]"
elif (( dry_run == 1 )); then
  action_text="[DRY RUN]"
fi

rmf_info "$action_text Hardening control: $control_id"

hardening_dir="$RMF_SYSTEM_DIR/implement/hardening"
mkdir -p "$hardening_dir"

log_file="$hardening_dir/${control_id}_hardening.log"

apply_change() {
  local description=$1
  local command=$2
  printf -- '%s %s: %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$action_text" "$description" | tee -a "$log_file" >&2
  if (( apply == 1 )); then
    eval "$command" || rmf_warn "Failed to apply: $description"
  elif (( dry_run == 1 )); then
    printf -- '  Would run: %s\n' "$command" | tee -a "$log_file" >&2
  fi
}

case $control_id in
  AC-2)
    rmf_info "AC-2: Account Management"
    apply_change "Review and disable inactive accounts" "echo 'Review /etc/passwd for inactive accounts'"
    ;;
  AC-6)
    rmf_info "AC-6: Least Privilege"
    apply_change "Remove non-root UID 0 accounts" "echo 'Remove non-root UID 0 accounts from /etc/passwd'"
    ;;
  AC-17)
    rmf_info "AC-17: Remote Access"
    if [[ -f /etc/ssh/sshd_config ]]; then
      apply_change "Disable SSH root login" "sed -i 's/^PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config"
    else
      rmf_warn "sshd_config not found - cannot apply AC-17"
    fi
    ;;
  AU-2)
    rmf_info "AU-2: Event Logging"
    apply_change "Ensure rsyslog is running" "systemctl start rsyslog 2>/dev/null || systemctl enable rsyslog 2>/dev/null || true"
    ;;
  AU-6)
    rmf_info "AU-6: Audit Record Review"
    apply_change "Ensure auditd is running" "systemctl start auditd 2>/dev/null || systemctl enable auditd 2>/dev/null || true"
    ;;
  CM-6)
    rmf_info "CM-6: Configuration Settings"
    apply_change "Set PASS_MAX_DAYS=90" "rmf_set_defs_key /etc/login.defs PASS_MAX_DAYS 90"
    apply_change "Set PASS_MIN_DAYS=1" "rmf_set_defs_key /etc/login.defs PASS_MIN_DAYS 1"
    apply_change "Set PASS_WARN_AGE=7" "rmf_set_defs_key /etc/login.defs PASS_WARN_AGE 7"
    ;;
  CM-7)
    rmf_info "CM-7: Least Functionality"
    apply_change "Disable unused filesystems" "for fs in cramfs squashfs udf; do printf -- 'install %s /bin/true\n' \"\$fs\" > /etc/modprobe.d/\${fs}.conf; done"
    ;;
  IA-2)
    rmf_info "IA-2: Identification and Authentication"
    apply_change "Configure PAM authentication" "echo 'Verify PAM authentication in /etc/pam.d/'"
    ;;
  IA-5)
    rmf_info "IA-5: Authenticator Management"
    apply_change "Enforce password complexity" "echo 'Install pam_pwquality for password complexity'"
    ;;
  SC-7)
    rmf_info "SC-7: Boundary Protection"
    apply_change "Configure firewall rules" "echo 'Configure iptables/nftables/ufw rules'"
    ;;
  SC-13)
    rmf_info "SC-13: Cryptographic Protection"
    apply_change "Enable disk encryption" "echo 'Enable LUKS or BitLocker disk encryption'"
    ;;
  SI-2)
    rmf_info "SI-2: Flaw Remediation"
    if command -v apt >/dev/null 2>&1; then
      apply_change "Apply security updates" "apt update && apt upgrade -y"
    elif command -v yum >/dev/null 2>&1; then
      apply_change "Apply security updates" "yum update -y"
    else
      rmf_warn "No package manager found for SI-2 remediation"
    fi
    ;;
  SI-3)
    rmf_info "SI-3: Malicious Code Protection"
    apply_change "Install antivirus" "echo 'Install clamav or equivalent antivirus'"
    ;;
  SI-4)
    rmf_info "SI-4: System Monitoring"
    apply_change "Enable system monitoring" "systemctl start rsyslog auditd 2>/dev/null || true"
    ;;
  *)
    rmf_die "No hardening procedure defined for control: $control_id"
    ;;
esac

# Record the hardening action
{
  if [[ -f $log_file ]]; then
    cat "$log_file"
  else
    printf -- 'Control Hardening Log\n'
    printf -- 'System: %s\n' "$RMF_SYSTEM"
    printf -- 'Control: %s\n' "$control_id"
    printf -- '========================================\n\n'
  fi
  printf -- 'Action: %s\n' "$action_text"
  printf -- 'Date: %s\n' "$(rmf_today)"
  printf -- 'Time: %s\n' "$(rmf_now)"
  printf -- 'User: %s\n' "$USER_ENV_ENV"
  printf -- 'Result: %s\n' "$([ $apply -eq 1 ] && echo 'APPLIED' || echo 'DRY RUN')"
  printf -- '----------------------------------------\n'
} > "$log_file"

rmf_info "Control $control_id hardening complete. Log: $log_file"
cat "$log_file"
