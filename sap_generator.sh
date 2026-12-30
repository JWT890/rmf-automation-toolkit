#!/bin/bash
# Security Assessment Plan (SAP) Generator.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

usage="Usage: sap_generator.sh [--name NAME] [--scope SCOPE] [--objectives OBJECTIVES]
  [--team MEMBERS] [--start DATE] [--end DATE] [--out DIR] [--dod] [--format pdf|docx|odt]
  Generates a Security Assessment Plan document.
  --dod marks the plan for the DoD RMF and prompts for a DoD Impact Level.
  --format converts the .txt output via pandoc (if installed)."

assessment_name=""
scope=""
objectives=""
team_members=""
start_date=""
end_date=""
out_dir="."
dod=0
format=txt

while [[ $# -gt 0 ]]; do
  case $1 in
    --help|-h)
      printf -- '%s\n' "$usage"
      exit 0
      ;;
    --name)
      [[ $# -ge 2 ]] || rmf_die "--name requires a value"
      assessment_name=$2
      shift 2
      ;;
    --name=*)
      assessment_name=${1#*=}
      shift
      ;;
    --scope)
      [[ $# -ge 2 ]] || rmf_die "--scope requires a value"
      scope=$2
      shift 2
      ;;
    --scope=*)
      scope=${1#*=}
      shift
      ;;
    --objectives)
      [[ $# -ge 2 ]] || rmf_die "--objectives requires a value"
      objectives=$2
      shift 2
      ;;
    --objectives=*)
      objectives=${1#*=}
      shift
      ;;
    --team)
      [[ $# -ge 2 ]] || rmf_die "--team requires a value"
      team_members=$2
      shift 2
      ;;
    --team=*)
      team_members=${1#*=}
      shift
      ;;
    --start)
      [[ $# -ge 2 ]] || rmf_die "--start requires a value"
      start_date=$2
      shift 2
      ;;
    --start=*)
      start_date=${1#*=}
      shift
      ;;
    --end)
      [[ $# -ge 2 ]] || rmf_die "--end requires a value"
      end_date=$2
      shift 2
      ;;
    --end=*)
      end_date=${1#*=}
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
    --dod)
      dod=1
      shift
      ;;
    --format)
      [[ $# -ge 2 ]] || rmf_die "--format requires a value (pdf, docx, odt, ...)"
      format=$2
      shift 2
      ;;
    --format=*)
      format=${1#*=}
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

# Prompt for missing values
[[ -n $assessment_name ]] || read -r -p "Enter the name of the assessment: " assessment_name || rmf_die "no input provided"
[[ -n $scope ]] || read -r -p "Enter the scope of the assessment (separated by commas): " scope || rmf_die "no input provided"
[[ -n $objectives ]] || read -r -p "Enter the objectives of the assessment (separated by commas): " objectives || rmf_die "no input provided"
[[ -n $team_members ]] || read -r -p "Enter the names of the assessment team members (separated by commas): " team_members || rmf_die "no input provided"
[[ -n $start_date ]] || read -r -p "Enter the start date of the assessment (YYYY-MM-DD): " start_date || rmf_die "no input provided"
[[ -n $end_date ]] || read -r -p "Enter the expected end date of the assessment (YYYY-MM-DD): " end_date || rmf_die "no input provided"

# Validate dates
rmf_validate_date "$start_date" || rmf_die "start date must be YYYY-MM-DD"
rmf_validate_date "$end_date" || rmf_die "end date must be YYYY-MM-DD"

mkdir -p "$out_dir"
out_file="$out_dir/${assessment_name}_Security_Assessment_Plan.txt"

rmf_atomic_write "$out_file" <<EOF

RMF Framework: $(if (( dod == 1 )); then printf -- 'DoD Risk Management Framework'; printf -- '\nDoD Impact Level: %s' "$(rmf_prompt_il 'DoD Impact Level')"; else printf -- 'NIST RMF (NIST SP 800-37)'; fi)

Assessment Name: $assessment_name
Scope: $scope
Objectives: $objectives
Assessment Team: $team_members
Start Date: $start_date
End Date: $end_date

**Assessment Methodology**

1. **Information Gathering:**
   - Conduct interviews with key stakeholders
   - Review relevant documentation (e.g., policies, procedures, network diagrams)
   - Perform vulnerability scans using appropriate tools
2. **Vulnerability Identification:**
   - Analyze scan results to identify potential vulnerabilities
   - Manually test for vulnerabilities not identified by scans
3. **Risk Assessment:**
   - Assign severity ratings to vulnerabilities based on impact and likelihood of exploitation
   - Prioritize vulnerabilities for remediation
4. **Remediation Recommendations:**
   - Develop recommendations for addressing vulnerabilities, including:
     - Patching
     - Configuration changes
     - Security awareness training
5. **Reporting:**
   - Prepare final report that documents assessment findings and recommendations

**Additional Considerations**

- **Compliance:** Ensure that the assessment aligns with applicable regulations and standards
- **Change Management:** Implement a change management process to track and approve assessment activities
- **Communication:** Communicate assessment findings and recommendations to relevant stakeholders in a timely manner

**Appendix:**

- Include detailed information on assessment tools and methodologies
- Attach relevant documentation (e.g., scan reports, vulnerability lists)

Generated: $(rmf_today)
EOF

rmf_info "Security Assessment Plan generated: $out_file"
rmf_convert_format "$out_file" "$format"
