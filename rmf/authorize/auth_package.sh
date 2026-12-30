#!/bin/bash
# Authorize: document the authorization decision and security authorization package.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: auth_package.sh [--system NAME] [--dod]
  Records the authorization decision and creates the security authorization
  package under systems/<name>/authorization_package.txt.
  --dod records the package under the DoD RMF and prompts for a DoD Impact Level."

RMF_SYSTEM=""
DOD=0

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
    --dod)
      DOD=1
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

rmf_prepare_system

# Verify prerequisite RMF artifacts exist
for doc in scope.txt risk_assessment_plan.txt risk_strategy.txt control_baseline_*.txt continuous_monitoring.txt; do
  if ! compgen -G "$RMF_SYSTEM_DIR/$doc" >/dev/null 2>&1; then
    rmf_warn "Prerequisite document not found: $doc"
  fi
done

read -r -p "Authorizing official name: " ao_name || rmf_die "no input provided"
read -r -p "Authorization decision (Authorize/Conditionally Authorize/Deny): " decision || rmf_die "no input provided"
read -r -p "Authorization date (YYYY-MM-DD): " auth_date || rmf_die "no input provided"
read -r -p "Conditions of authorization (if any): " conditions || true
read -r -p "Next review date (YYYY-MM-DD): " next_review || true

dod_il=""
framework="NIST RMF (NIST SP 800-37)"
if (( DOD == 1 )); then
  dod_il=$(rmf_prompt_il "DoD Impact Level")
  framework="DoD Risk Management Framework"
fi

rmf_validate_date "$auth_date" || rmf_die "authorization date must be YYYY-MM-DD"
[[ -z $next_review ]] || rmf_validate_date "$next_review" || rmf_die "next review date must be YYYY-MM-DD"

out_file="$RMF_SYSTEM_DIR/authorization_package.txt"

rmf_atomic_write "$out_file" <<EOF
Security Authorization Package
=============================
System Name: $RMF_SYSTEM
RMF Framework: $framework
DoD Impact Level: ${dod_il:-N/A}
Authorizing Official: $ao_name
Authorization Decision: $decision
Authorization Date: $auth_date
Conditions: ${conditions:-None}
Next Review Date: ${next_review:-Not specified}

Prerequisite RMF Documents:
- System Scope: $([ -f "$RMF_SYSTEM_DIR/scope.txt" ] && echo "present" || echo "MISSING")
- Risk Assessment Plan: $([ -f "$RMF_SYSTEM_DIR/risk_assessment_plan.txt" ] && echo "present" || echo "MISSING")
- Risk Management Strategy: $([ -f "$RMF_SYSTEM_DIR/risk_strategy.txt" ] && echo "present" || echo "MISSING")
- Control Baseline: $(compgen -G "$RMF_SYSTEM_DIR/control_baseline_*.txt" >/dev/null 2>&1 && echo "present" || echo "MISSING")
- Continuous Monitoring: $([ -f "$RMF_SYSTEM_DIR/continuous_monitoring.txt" ] && echo "present" || echo "MISSING")

Authorization Statement:
The Authorizing Official has reviewed the security assessment results and
determines that the risk to the system is acceptable for operation.

Recorded: $(rmf_today)
EOF

rmf_info "Authorization package written to $out_file"
cat "$out_file"
