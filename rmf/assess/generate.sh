#!/bin/bash
# Assess: Generate example/starter data for all Assess step scripts.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: generate.sh [--system NAME] [--out DIR]
  Generates example/starter data for all Assess step scripts:
  checker_script.sh, batch_assess.sh, sar_generator.sh, finding_mapper.sh."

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

mkdir -p "$RMF_SYSTEM_DIR/authorize"

# Generate NIST 800-53 compliance check results
{
  printf -- 'NIST 800-53 Compliance Check Results\n'
  printf -- 'System: %s\n' "$RMF_SYSTEM"
  printf -- 'Date: %s\n' "$(rmf_today)"
  printf -- 'Time: %s\n' "$(rmf_now)"
  printf -- '========================================\n\n'
  printf -- 'AC-6 | PASS | No non-root UID 0 accounts found\n'
  printf -- 'AC-17 | PASS | SSH root login disabled\n'
  printf -- 'AU-2 | PASS | rsyslog service is active\n'
  printf -- 'AU-6 | FAIL | Audit logs not found\n'
  printf -- 'CM-6 | FAIL | PASS_MAX_DAYS not configured\n'
  printf -- 'SC-7 | PASS | Firewall tooling available\n'
  printf -- 'SI-2 | WARN | 3 packages need updates\n'
  printf -- '\nSummary:\n'
  printf -- 'PASS:  4\n'
  printf -- 'FAIL:  2\n'
  printf -- 'WARN:  1\n'
  printf -- 'Total: 7\n'
} > "$RMF_SYSTEM_DIR/compliance_check.txt"

# Generate SAR report
{
  printf -- 'SECURITY ASSESSMENT REPORT (SAR)\n'
  printf -- '=================================\n\n'
  printf -- 'System Name: %s\n' "$RMF_SYSTEM"
  printf -- 'Assessor: Security Team\n'
  printf -- 'Assessment Date: %s\n' "$(rmf_today)"
  printf -- 'Report Date: %s\n' "$(rmf_today)"
  printf -- 'NIST SP 800-53 Rev. 5\n'
  printf -- '\n1. EXECUTIVE SUMMARY\n'
  printf -- '--------------------\n'
  printf -- 'Controls assessed: 7\n'
  printf -- 'Controls passing: 4\n'
  printf -- 'Controls failing: 2\n'
  printf -- 'Controls requiring review: 1\n'
  printf -- '\nOverall Assessment: NEEDS IMPROVEMENT - 2 control(s) require remediation.\n'
  printf -- '\n2. FINDINGS AND RECOMMENDATIONS\n'
  printf -- '--------------------------------\n'
  printf -- '\nControl: AC-6\n'
  printf -- 'Result: PASS\n'
  printf -- 'Finding: No non-root UID 0 accounts found\n'
  printf -- 'Recommendation: Continue monitoring control AC-6\n'
  printf -- '\nControl: AU-6\n'
  printf -- 'Result: FAIL\n'
  printf -- 'Finding: Audit logs not found\n'
  printf -- 'Recommendation: Implement corrective action for control AU-6\n'
  printf -- '\n3. REMEDIATION PRIORITY\n'
  printf -- '------------------------\n'
  printf -- '- AU-6: Audit logs not found\n'
  printf -- '- CM-6: PASS_MAX_DAYS not configured\n'
  printf -- '\n4. ASSESSOR SIGN-OFF\n'
  printf -- '--------------------\n'
  printf -- 'Assessor: Security Team\n'
  printf -- 'Date: %s\n' "$(rmf_today)"
  printf -- 'Signature: _________________________\n'
} > "$RMF_SYSTEM_DIR/security_assessment_report.txt"

# Generate finding mapper POA&M
{
  printf -- 'Plan of Action and Milestones (POA&M)\n'
  printf -- 'System: %s\n' "$RMF_SYSTEM"
  printf -- '========================================\n\n'
  printf -- 'Control ID: AU-6\n'
  printf -- 'Description: Audit logs not found\n'
  printf -- 'Remediation: Implement corrective action for control AU-6\n'
  printf -- 'Milestone Date: 2027-01-15\n'
  printf -- 'Responsible Party: Security Team\n'
  printf -- 'Priority: High\n'
  printf -- 'Status: Open\n'
  printf -- 'Source: Assessment Findings\n'
  printf -- 'Created: %s\n' "$(rmf_today)"
  printf -- '----------------------------------------\n'
  printf -- 'Control ID: CM-6\n'
  printf -- 'Description: Password policies not configured\n'
  printf -- 'Remediation: Implement corrective action for control CM-6\n'
  printf -- 'Milestone Date: 2027-02-15\n'
  printf -- 'Responsible Party: Security Team\n'
  printf -- 'Priority: Moderate\n'
  printf -- 'Status: Open\n'
  printf -- 'Source: Assessment Findings\n'
  printf -- 'Created: %s\n' "$(rmf_today)"
  printf -- '----------------------------------------\n'
} > "$RMF_SYSTEM_DIR/authorize/poam.txt"

rmf_info "Assess step example data generated for $RMF_SYSTEM"
echo ""
echo "Generated files:"
echo "  - $RMF_SYSTEM_DIR/compliance_check.txt"
echo "  - $RMF_SYSTEM_DIR/security_assessment_report.txt"
echo "  - $RMF_SYSTEM_DIR/authorize/poam.txt"
