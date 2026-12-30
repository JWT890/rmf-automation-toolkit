#!/bin/bash
# Prepare: Generate example/starter data for all Prepare step scripts.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: generate.sh [--system NAME] [--out DIR]
  Generates example/starter data for all Prepare step scripts:
  scope.sh, risk_score.sh, risk_man_strategy.sh, risk_assess_plan.sh."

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

# Generate scope
{
  printf -- 'System Name: %s\n' "$RMF_SYSTEM"
  printf -- 'System Description: Web application with database backend\n'
  printf -- 'Authorization Boundary: 10.0.0.0/8 network segment\n'
  printf -- 'Key Components: Web servers, application servers, database servers\n'
  printf -- 'Environment: Production Azure environment\n'
  printf -- 'Recorded: %s\n' "$(rmf_today)"
} > "$RMF_SYSTEM_DIR/scope.txt"

# Generate risk score
{
  printf -- 'System Name: %s\n' "$RMF_SYSTEM"
  printf -- 'Vulnerability Severity: 7\n'
  printf -- 'Asset Criticality: 8\n'
  printf -- 'Threat Intelligence: 6\n'
  printf -- 'Risk Score: 336\n'
  printf -- 'Recorded: %s\n' "$(rmf_today)"
} > "$RMF_SYSTEM_DIR/risk_score.txt"

# Generate risk management strategy
{
  printf -- 'System Name: %s\n' "$RMF_SYSTEM"
  printf -- 'Risk Tolerance: Moderate\n'
  printf -- 'Risk Acceptance Criteria: Accept risk below Medium tolerance\n'
  printf -- 'Risk Communication Plan: Weekly risk review meetings\n'
  printf -- 'Recorded: %s\n' "$(rmf_today)"
} > "$RMF_SYSTEM_DIR/risk_man_strategy.txt"

# Generate risk assessment plan
{
  printf -- 'System Name: %s\n' "$RMF_SYSTEM"
  printf -- 'Assessment Scope: Validate all controls are implemented\n'
  printf -- 'Assessment Objectives: Review scope and boundary\n'
  printf -- 'Assessment Methodology: NIST 800-53 control assessment\n'
  printf -- 'Required Resources: Security team, auditors, system owners\n'
  printf -- 'Recorded: %s\n' "$(rmf_today)"
} > "$RMF_SYSTEM_DIR/risk_assess_plan.txt"

rmf_info "Prepare step example data generated for $RMF_SYSTEM"
echo ""
echo "Generated files:"
echo "  - $RMF_SYSTEM_DIR/scope.txt"
echo "  - $RMF_SYSTEM_DIR/risk_score.txt"
echo "  - $RMF_SYSTEM_DIR/risk_man_strategy.txt"
echo "  - $RMF_SYSTEM_DIR/risk_assess_plan.txt"
