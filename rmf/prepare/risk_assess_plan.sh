#!/bin/bash
# Prepare: record the plan for how this system will be assessed.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: risk_assess_plan.sh [--system NAME]
Writes systems/<name>/risk_assessment_plan.txt (replaces the previous record)."

rmf_parse_system_args "$usage" "$@"
rmf_prepare_system

scope_file="$RMF_SYSTEM_DIR/scope.txt"
default_scope=""
if [[ -f $scope_file ]]; then
  default_scope=$(rmf_read_field "$scope_file" "Authorization Boundary" || true)
fi

objectives=$(rmf_prompt_required "Assessment objectives")
if [[ -n $default_scope ]]; then
  assessment_scope=$(rmf_prompt_required "Assessment scope" "$default_scope")
else
  assessment_scope=$(rmf_prompt_required "Assessment scope")
fi
methodology=$(rmf_prompt_required "Assessment methodology")
resources=$(rmf_prompt_required "Required resources")

rmf_atomic_write "$RMF_SYSTEM_DIR/risk_assessment_plan.txt" <<EOF
System Name: $RMF_SYSTEM
Assessment Scope: $assessment_scope
Assessment Objectives: $objectives
Assessment Methodology: $methodology
Required Resources: $resources
Recorded: $(rmf_today)
EOF

printf -- 'Risk assessment plan written to %s\n' "$RMF_SYSTEM_DIR/risk_assessment_plan.txt"
