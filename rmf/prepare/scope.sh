#!/bin/bash
# Prepare: record the authorization boundary for one system.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: scope.sh [--system NAME] [--dod]
  --dod records the system under the DoD Risk Management Framework and
  prompts for a DoD Impact Level (IL2-IL6).
Writes systems/<name>/scope.txt (replaces the previous record)."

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

description=$(rmf_prompt_required "System description")
boundary=$(rmf_prompt_required "Authorization boundary")
components=$(rmf_prompt_required "Key components")
environment=$(rmf_prompt_required "Environment of operation")

framework="NIST RMF (NIST SP 800-37)"
dod_il=""
if (( DOD == 1 )); then
  framework="DoD Risk Management Framework"
  dod_il=$(rmf_prompt_il "DoD Impact Level")
fi

rmf_atomic_write "$RMF_SYSTEM_DIR/scope.txt" <<EOF
System Name: $RMF_SYSTEM
RMF Framework: $framework
System Description: $description
Authorization Boundary: $boundary
Key Components: $components
Environment: $environment
DoD Impact Level: ${dod_il:-N/A}
Recorded: $(rmf_today)
EOF

printf -- 'Scope written to %s\n' "$RMF_SYSTEM_DIR/scope.txt"
