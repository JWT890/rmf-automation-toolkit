#!/bin/bash
# Assess: Batch assess multiple NIST 800-53 controls and generate findings report.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: batch_assess.sh [--system NAME] [--controls CONTROL_LIST] [--severity {low|moderate|high}] [--out FILE]
  Batch assesses multiple NIST 800-53 controls and produces a findings report.
  CONTROL_LIST is comma-separated (e.g. AC-6,CM-6,SC-28,SI-2)."

RMF_SYSTEM=""
controls=""
severity="moderate"
out_file="assessment_findings.txt"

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
    --controls)
      [[ $# -ge 2 ]] || rmf_die "--controls requires a list"
      controls=$2
      shift 2
      ;;
    --controls=*)
      controls=${1#*=}
      shift
      ;;
    --severity)
      [[ $# -ge 2 ]] || rmf_die "--severity requires a value"
      severity=$2
      shift 2
      ;;
    --severity=*)
      severity=${1#*=}
      shift
      ;;
    --out)
      [[ $# -ge 2 ]] || rmf_die "--out requires a file path"
      out_file=$2
      shift 2
      ;;
    --out=*)
      out_file=${1#*=}
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

[[ -n $RMF_SYSTEM ]] || rmf_die "--system is required (try --help)"
[[ -n $controls ]] || rmf_die "--controls is required (try --help)"

rmf_prepare_system

# Convert comma-separated to array
IFS=',' read -ra control_array <<< "$controls"

assess_dir="$RMF_SYSTEM_DIR/assess"
mkdir -p "$assess_dir"

findings_file="$assess_dir/$out_file"

pass_count=0
fail_count=0
warn_count=0

{
  printf -- 'NIST 800-53 Batch Assessment Findings\n'
  printf -- '=====================================\n'
  printf -- 'System: %s\n' "$RMF_SYSTEM"
  printf -- 'Date: %s\n' "$(rmf_today)"
  printf -- 'Controls Assessed: %s\n' "$controls"
  printf -- 'Minimum Severity: %s\n' "$(printf -- '%s' "$severity" | tr '[:lower:]' '[:upper:]')"
  printf -- '\n'

  for control in "${control_array[@]}"; do
    control=$(printf -- '%s' "$control" | xargs)  # trim whitespace
    [[ -z $control ]] && continue

    rmf_info "Assessing control: $control"

    case $control in
      AC-2)
        # Account Management - check for inactive/disabled accounts
        output=$(awk -F: '($1 != "root" && $1 != "nobody" && $7 != "/sbin/nologin" && $7 != "/bin/false") {print $1}' /etc/passwd 2>/dev/null || true)
        count=$(printf -- '%s\n' "$output" | grep -c . || true)
        if (( count > 0 )); then
          result="REVIEW"
          output="Active non-service accounts: $count"
          ((warn_count+=1))
        else
          result="PASS"
          output="No active non-service accounts"
          ((pass_count+=1))
        fi
        ;;
      AC-6)
        # Least Privilege - non-root UID 0 accounts
        uid0=$(awk -F: '($3 == 0) {print $1}' /etc/passwd 2>/dev/null | grep -v '^root$' || true)
        if [[ -n $uid0 ]]; then
          result="FAIL"
          output="Non-root UID 0 accounts: $uid0"
          ((fail_count+=1))
        else
          result="PASS"
          output="No non-root UID 0 accounts"
          ((pass_count+=1))
        fi
        ;;
      AC-17)
        # Remote Access - check SSH config
        if [[ -f /etc/ssh/sshd_config ]]; then
          permit_root=$(grep -i 'PermitRootLogin' /etc/ssh/sshd_config 2>/dev/null | awk '{print $2}' || echo "yes")
          if [[ "$permit_root" == "no" ]]; then
            result="PASS"
            output="SSH root login disabled"
            ((pass_count+=1))
          else
            result="FAIL"
            output="SSH root login permitted: $permit_root"
            ((fail_count+=1))
          fi
        else
          result="WARN"
          output="sshd_config not found"
          ((warn_count+=1))
        fi
        ;;
      AU-2)
        # Event Logging - check rsyslog
        if command -v systemctl >/dev/null 2>&1 && systemctl is-active rsyslog >/dev/null 2>&1; then
          result="PASS"
          output="rsyslog service is active"
          ((pass_count+=1))
        else
          result="FAIL"
          output="rsyslog service is not active"
          ((fail_count+=1))
        fi
        ;;
      AU-6)
        # Audit Record Review - check for audit logs
        if [[ -d /var/log/audit ]] || [[ -f /var/log/auth.log ]]; then
          result="PASS"
          output="Audit logs present"
          ((pass_count+=1))
        else
          result="FAIL"
          output="No audit logs found"
          ((fail_count+=1))
        fi
        ;;
      CM-6)
        # Configuration Settings - check login.defs
        issues=0
        for key in PASS_MAX_DAYS PASS_MIN_DAYS PASS_WARN_AGE; do
          val=$(rmf_defs_value "/etc/login.defs" "$key" 2>/dev/null || echo "NOT_SET")
          if [[ "$val" == "NOT_SET" ]]; then
            ((issues+=1))
          fi
        done
        if (( issues == 0 )); then
          result="PASS"
          output="All password policies configured"
          ((pass_count+=1))
        else
          result="FAIL"
          output="$issues password policies not configured"
          ((fail_count+=1))
        fi
        ;;
      CM-7)
        # Least Functionality - check for unused services
        output="Review running services manually"
        result="REVIEW"
        ((warn_count+=1))
        ;;
      IA-2)
        # Identification and Authentication - check for password auth
        if [[ -f /etc/pam.d/common-auth ]] || [[ -f /etc/pam.d/system-auth ]]; then
          result="PASS"
          output="PAM authentication configured"
          ((pass_count+=1))
        else
          result="WARN"
          output="PAM auth config not found"
          ((warn_count+=1))
        fi
        ;;
      IA-5)
        # Authenticator Management - check password complexity
        if grep -q 'pam_pwquality\|pam_cracklib' /etc/pam.d/common-auth /etc/pam.d/system-auth 2>/dev/null; then
          result="PASS"
          output="Password complexity configured"
          ((pass_count+=1))
        else
          result="WARN"
          output="Password complexity not enforced"
          ((warn_count+=1))
        fi
        ;;
      IR-4)
        # Incident Handling - check for IR plan
        if [[ -f "$RMF_SYSTEM_DIR/incidents/incidents_log.txt" ]] || [[ -d "$RMF_SYSTEM_DIR/incidents" ]]; then
          result="PASS"
          output="Incident tracking in place"
          ((pass_count+=1))
        else
          result="REVIEW"
          output="No incident tracking found"
          ((warn_count+=1))
        fi
        ;;
      MA-2)
        # Controlled Maintenance - review maintenance records
        result="REVIEW"
        output="Manual review required for maintenance records"
        ((warn_count+=1))
        ;;
      MP-6)
        # Media Sanitization - review disposal procedures
        result="REVIEW"
        output="Manual review required for media sanitization"
        ((warn_count+=1))
        ;;
      PE-3)
        # Physical Access Control - review physical security
        result="REVIEW"
        output="Manual review required for physical access control"
        ((warn_count+=1))
        ;;
      PL-2)
        # System Security Plan - check for SSP document
        if ls "$RMF_SYSTEM_DIR"/*.txt 2>/dev/null | grep -qi ssp; then
          result="PASS"
          output="SSP document exists"
          ((pass_count+=1))
        else
          result="FAIL"
          output="No SSP document found"
          ((fail_count+=1))
        fi
        ;;
      PS-3)
        # Personnel Screening - review HR records
        result="REVIEW"
        output="Manual review required for personnel screening"
        ((warn_count+=1))
        ;;
      RA-3)
        # Risk Assessment - check for risk assessment plan
        if [[ -f "$RMF_SYSTEM_DIR/risk_assessment_plan.txt" ]]; then
          result="PASS"
          output="Risk assessment plan exists"
          ((pass_count+=1))
        else
          result="FAIL"
          output="No risk assessment plan found"
          ((fail_count+=1))
        fi
        ;;
      RA-5)
        # Vulnerability Scanning - check for scan results
        if ls "$RMF_SYSTEM_DIR"/vuln* 2>/dev/null | grep -qi .; then
          result="PASS"
          output="Vulnerability scan results present"
          ((pass_count+=1))
        else
          result="REVIEW"
          output="No vulnerability scan results found"
          ((warn_count+=1))
        fi
        ;;
      SC-7)
        # Boundary Protection - check firewall
        if command -v iptables >/dev/null 2>&1 || command -v nft >/dev/null 2>&1 || command -v ufw >/dev/null 2>&1; then
          result="PASS"
          output="Firewall tooling available"
          ((pass_count+=1))
        else
          result="WARN"
          output="No firewall tooling detected"
          ((warn_count+=1))
        fi
        ;;
      SC-8)
        # Transmission Integrity - check for TLS/SSL
        result="REVIEW"
        output="Manual review required for transmission integrity"
        ((warn_count+=1))
        ;;
      SC-13)
        # Cryptographic Protection - check for encryption
        result="REVIEW"
        output="Manual review required for cryptographic protection"
        ((warn_count+=1))
        ;;
      SI-2)
        # Flaw Remediation - check for updates
        if command -v apt >/dev/null 2>&1; then
          updatable=$(apt list --upgradable 2>/dev/null | tail -n +2 | wc -l)
          if (( updatable == 0 )); then
            result="PASS"
            output="No pending updates"
            ((pass_count+=1))
          else
            result="REVIEW"
            output="$updatable packages need updates"
            ((warn_count+=1))
          fi
        else
          result="WARN"
          output="apt not available for update check"
          ((warn_count+=1))
        fi
        ;;
      SI-3)
        # Malicious Code Protection - check for AV
        if command -v clamscan >/dev/null 2>&1 || command -v freshclam >/dev/null 2>&1; then
          result="PASS"
          output="Antivirus tooling available"
          ((pass_count+=1))
        else
          result="WARN"
          output="No antivirus tooling detected"
          ((warn_count+=1))
        fi
        ;;
      SI-4)
        # System Monitoring - check for monitoring tools
        if command -v auditd >/dev/null 2>&1 || command -v rsyslogd >/dev/null 2>&1; then
          result="PASS"
          output="System monitoring tooling available"
          ((pass_count+=1))
        else
          result="WARN"
          output="No system monitoring tooling detected"
          ((warn_count+=1))
        fi
        ;;
      *)
        result="UNKNOWN"
        output="No automated check available for $control"
        ((warn_count+=1))
        ;;
    esac

    printf -- '%s | %s | %s\n' "$control" "$result" "$output"
  done

  printf -- '\n'
  printf -- 'Summary:\n'
  printf -- '--------\n'
  printf -- 'PASS:  %d\n' "$pass_count"
  printf -- 'FAIL:  %d\n' "$fail_count"
  printf -- 'WARN:  %d\n' "$warn_count"
  printf -- 'Total: %d\n' "$((pass_count + fail_count + warn_count))"
} > "$findings_file"

rmf_info "Batch assessment complete. Results: $findings_file"
cat "$findings_file"
