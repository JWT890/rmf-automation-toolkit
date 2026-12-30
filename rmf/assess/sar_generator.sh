#!/bin/bash
# Assess: Generate Security Assessment Report (SAR) from findings.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: sar_generator.sh [--system NAME] [--assessor NAME] [--assessment-date DATE] [--out FILE]
  Generates a Security Assessment Report (SAR) from assessment findings."

RMF_SYSTEM=""
assessor=""
assessment_date=""
out_file="security_assessment_report.txt"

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
    --assessor)
      [[ $# -ge 2 ]] || rmf_die "--assessor requires a name"
      assessor=$2
      shift 2
      ;;
    --assessor=*)
      assessor=${1#*=}
      shift
      ;;
    --assessment-date)
      [[ $# -ge 2 ]] || rmf_die "--assessment-date requires a value"
      assessment_date=$2
      shift 2
      ;;
    --assessment-date=*)
      assessment_date=${1#*=}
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
[[ -n $assessor ]] || rmf_die "--assessor is required (try --help)"

rmf_prepare_system

# Read findings from batch assessment
findings_dir="$RMF_SYSTEM_DIR/assess"
findings_file=""
if [[ -d $findings_dir ]]; then
  findings_file=$(ls "$findings_dir"/assessment_findings.txt 2>/dev/null || echo "")
fi

if [[ -z $assessment_date ]]; then
  assessment_date=$(rmf_today)
fi

rmf_validate_date "$assessment_date" || rmf_die "assessment date must be YYYY-MM-DD"

{
  printf -- 'SECURITY ASSESSMENT REPORT (SAR)\n'
  printf -- '=================================\n\n'
  printf -- 'System Name: %s\n' "$RMF_SYSTEM"
  printf -- 'Assessor: %s\n' "$assessor"
  printf -- 'Assessment Date: %s\n' "$assessment_date"
  printf -- 'Report Date: %s\n' "$(rmf_today)"
  printf -- 'NIST SP 800-53 Rev. 5\n'
  printf -- '\n'

  # Executive Summary
  printf -- '1. EXECUTIVE SUMMARY\n'
  printf -- '--------------------\n'
  if [[ -f $findings_file ]]; then
    total=$(grep -c '|' "$findings_file" || true)
    pass=$(grep -c '| PASS |' "$findings_file" || true)
    fail=$(grep -c '| FAIL |' "$findings_file" || true)
    warn=$(grep -c '| WARN |' "$findings_file" || true)
    printf -- 'Controls assessed: %d\n' "$total"
    printf -- 'Controls passing: %d\n' "$pass"
    printf -- 'Controls failing: %d\n' "$fail"
    printf -- 'Controls requiring review: %d\n' "$warn"
    if (( fail > 0 )); then
      printf -- '\nOverall Assessment: NEEDS IMPROVEMENT - %d control(s) require remediation.\n' "$fail"
    elif (( warn > 0 )); then
      printf -- '\nOverall Assessment: ACCEPTABLE WITH RISK - %d control(s) require review.\n' "$warn"
    else
      printf -- '\nOverall Assessment: SATISFACTORY - All assessed controls are passing.\n'
    fi
  else
    printf -- 'No assessment findings found. Run batch_assess.sh first.\n'
    printf -- 'Overall Assessment: UNABLE TO DETERMINE\n'
  fi
  printf -- '\n'

  # Assessment Scope
  printf -- '2. ASSESSMENT SCOPE\n'
  printf -- '-------------------\n'
  printf -- 'This assessment evaluated the security controls implemented for system %s\n' "$RMF_SYSTEM"
  printf -- 'against NIST SP 800-53 Rev. 5 security and privacy controls.\n\n'

  # Findings Detail
  printf -- '3. FINDINGS AND RECOMMENDATIONS\n'
  printf -- '--------------------------------\n'
  if [[ -f $findings_file ]]; then
    grep '|' "$findings_file" | while IFS='|' read -r control result output rest; do
      control=$(printf -- '%s' "$control" | xargs)
      result=$(printf -- '%s' "$result" | xargs)
      output=$(printf -- '%s' "$output" | xargs)
      if [[ -n $control ]] && [[ $control != "Controls Assessed" ]] && [[ $control != "PASS" ]] && [[ $control != "FAIL" ]] && [[ $control != "WARN" ]]; then
        printf -- '\nControl: %s\n' "$control"
        printf -- 'Result: %s\n' "$result"
        printf -- 'Finding: %s\n' "$output"
        case $result in
          FAIL)
            printf -- 'Recommendation: Implement corrective action for control %s\n' "$control"
            ;;
          WARN|REVIEW)
            printf -- 'Recommendation: Review and validate control %s implementation\n' "$control"
            ;;
          PASS)
            printf -- 'Recommendation: Continue monitoring control %s\n' "$control"
            ;;
        esac
      fi
    done
  else
    printf -- 'No findings available.\n'
  fi
  printf -- '\n'

  # Remediation Priority
  printf -- '4. REMEDIATION PRIORITY\n'
  printf -- '------------------------\n'
  if [[ -f $findings_file ]]; then
    grep '| FAIL |' "$findings_file" | while IFS='|' read -r control result output rest; do
      control=$(printf -- '%s' "$control" | xargs)
      if [[ -n $control ]] && [[ $control != "Controls Assessed" ]]; then
        printf -- '- %s: %s\n' "$control" "$(printf -- '%s' "$output" | xargs)"
      fi
    done
  else
    printf -- 'No remediation items identified.\n'
  fi
  printf -- '\n'

  # Assessment Methodology
  printf -- '5. ASSESSMENT METHODOLOGY\n'
  printf -- '--------------------------\n'
  printf -- 'Controls were assessed using automated checks based on NIST SP 800-53 Rev. 5\n'
  printf -- 'control objectives. Some controls require manual review and validation.\n\n'

  # Sign-off
  printf -- '6. ASSESSOR SIGN-OFF\n'
  printf -- '--------------------\n'
  printf -- 'Assessor: %s\n' "$assessor"
  printf -- 'Date: %s\n' "$assessment_date"
  printf -- 'Signature: _________________________\n'
} > "$out_file"

rmf_info "Security Assessment Report generated: $out_file"
cat "$out_file"
