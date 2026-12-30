#!/bin/bash
# Bash NIST 800-53 compliance checker.
# Automates select NIST 800-53 controls: AC-6, CM-6, SC-28, SI-2.
# Safe, read-only by default; use --apply to make changes.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: checker_script.sh [--apply] [--log-file PATH]
  Checks system compliance with select NIST 800-53 controls.
  Without --apply, only reports findings (no changes are made)."

APPLY=0
LOG_FILE="/var/log/nist_hardening.log"

while [[ $# -gt 0 ]]; do
  case $1 in
    --help|-h)
      printf -- '%s\n' "$usage"
      exit 0
      ;;
    --apply)
      APPLY=1
      shift
      ;;
    --log-file)
      [[ $# -ge 2 ]] || rmf_die "--log-file requires a path"
      LOG_FILE=$2
      shift 2
      ;;
    --log-file=*)
      LOG_FILE=${1#*=}
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

# Root check only needed when applying changes
if (( APPLY == 1 )) && [[ $EUID -ne 0 ]]; then
  rmf_die "This script must be run as root when using --apply (or use sudo)"
fi

log() {
  printf -- '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" | tee -a "$LOG_FILE" >&2
}

if (( APPLY == 1 )); then
  mkdir -p "$(dirname "$LOG_FILE")"
  touch "$LOG_FILE"
fi

rmf_info "Starting NIST 800-53 compliance check (apply=$APPLY)"

# ---------------------------------------------------------------------------
# AC-6 (Least Privilege): check for UID 0 accounts other than root
# ---------------------------------------------------------------------------
rmf_info "AC-6: Checking for users with UID 0 other than root"
uid0_accounts=$(awk -F: '($3 == 0) {print $1}' /etc/passwd | grep -v '^root$' || true)
if [[ -n $uid0_accounts ]]; then
  rmf_warn "AC-6 FAIL: Non-root UID 0 accounts found: $uid0_accounts"
else
  rmf_info "AC-6 PASS: No non-root UID 0 accounts"
fi

# ---------------------------------------------------------------------------
# CM-6 (Password policies): check login.defs values
# ---------------------------------------------------------------------------
rmf_info "CM-6: Checking password policies in /etc/login.defs"
auth_file="/etc/login.defs"
declare -A expected=(
  ["PASS_MAX_DAYS"]="90"
  ["PASS_MIN_DAYS"]="1"
  ["PASS_WARN_AGE"]="7"
)
for key in "${!expected[@]}"; do
  value=$(rmf_defs_value "$auth_file" "$key" 2>/dev/null || echo "NOT_SET")
  if [[ "$value" == "${expected[$key]}" ]]; then
    rmf_info "CM-6 PASS: $key = $value"
  else
    rmf_warn "CM-6 FAIL: $key = $value (expected ${expected[$key]})"
    if (( APPLY == 1 )); then
      rmf_set_defs_key "$auth_file" "$key" "${expected[$key]}"
      rmf_info "CM-6: set $key = ${expected[$key]}"
    fi
  fi
done

# ---------------------------------------------------------------------------
# CM-6: disable unused filesystems (read-only check, apply creates modprobe files)
# ---------------------------------------------------------------------------
rmf_info "CM-6: Checking uncommon/unused filesystems"
for fs in cramfs squashfs udf; do
  modprobe_file="/etc/modprobe.d/${fs}.conf"
  if [[ -f $modprobe_file ]]; then
    rmf_info "CM-6 PASS: $fs modprobe disable file exists"
  else
    rmf_warn "CM-6 FAIL: $fs modprobe disable file missing"
    if (( APPLY == 1 )); then
      printf -- 'install %s /bin/true\n' "$fs" > "$modprobe_file"
      rmf_info "CM-6: created $modprobe_file"
    fi
  fi
done

# ---------------------------------------------------------------------------
# SC-28: sensitive file permissions
# ---------------------------------------------------------------------------
rmf_info "SC-28: Checking sensitive file permissions"
for f in /etc/shadow /boot; do
  if [[ -e $f ]]; then
    perms=$(stat -c '%a' "$f" 2>/dev/null || echo "unknown")
    rmf_info "SC-28: $f permissions = $perms"
    if [[ $f == "/etc/shadow" ]] && [[ "$perms" != "000" ]] && (( APPLY == 1 )); then
      chmod 000 "$f"
      chown root:shadow "$f" 2>/dev/null || true
      rmf_info "SC-28: hardened $f permissions"
    fi
  else
    rmf_warn "SC-28: $f not found"
  fi
done

# ---------------------------------------------------------------------------
# SI-2: check for updates (read-only, never auto-upgrade)
# ---------------------------------------------------------------------------
rmf_info "SI-2: Checking for available updates"
if command -v apt >/dev/null 2>&1; then
  if (( APPLY == 1 )); then
    rmf_warn "SI-2: --apply not supported for package updates. Run 'apt update && apt upgrade' manually."
  else
    apt list --upgradable 2>/dev/null | tail -n +2 || true
  fi
elif command -v yum >/dev/null 2>&1; then
  if (( APPLY == 1 )); then
    rmf_warn "SI-2: --apply not supported for package updates. Run 'yum update' manually."
  else
    yum list updates 2>/dev/null || true
  fi
else
  rmf_warn "SI-2: No supported package manager found; manual update required"
fi

# ---------------------------------------------------------------------------
# SC-28: disk encryption at rest
# ---------------------------------------------------------------------------
rmf_info "SC-28: Checking disk encryption"
if lsblk 2>/dev/null | grep -q crypt; then
  rmf_info "SC-28 PASS: Disk appears encrypted"
else
  rmf_warn "SC-28 FAIL: No disk encryption detected. Enable manually."
fi

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
log "Hardening check completed on $(date) with apply=$APPLY"
rmf_info "Compliance check complete. Log: $LOG_FILE"
