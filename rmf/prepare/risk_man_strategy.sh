#!/bin/bash
# Prepare: record risk tolerance, acceptance, and communication.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: risk_man_strategy.sh [--system NAME]
Writes systems/<name>/risk_strategy.txt (replaces the previous record)."

rmf_parse_system_args "$usage" "$@"
rmf_prepare_system

tolerance=$(rmf_prompt_impact "Risk tolerance")
acceptance=$(rmf_prompt_required "Risk acceptance criteria")
communication=$(rmf_prompt_required "Risk communication plan")

rmf_atomic_write "$RMF_SYSTEM_DIR/risk_strategy.txt" <<EOF
System Name: $RMF_SYSTEM
Risk Tolerance: $tolerance
Risk Acceptance Criteria: $acceptance
Risk Communication Plan: $communication
Recorded: $(rmf_today)
EOF

printf -- 'Risk strategy written to %s\n' "$RMF_SYSTEM_DIR/risk_strategy.txt"
