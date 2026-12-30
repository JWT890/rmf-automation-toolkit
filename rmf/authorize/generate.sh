#!/bin/bash
# Authorize: Generate example/starter data for all Authorize step scripts.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: generate.sh [--system NAME] [--out DIR]
  Generates example/starter data for all Authorize step scripts:
  auth_package.sh, poam.sh."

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

# Generate authorization package
{
  printf -- 'Security Authorization Package\n'
  printf -- '=============================\n'
  printf -- 'System Name: %s\n' "$RMF_SYSTEM"
  printf -- 'Authorizing Official: Jane Admin\n'
  printf -- 'Authorization Decision: Authorize\n'
  printf -- 'Authorization Date: %s\n' "$(rmf_today)"
  printf -- 'Conditions: None\n'
  printf -- 'Next Review Date: Not specified\n'
  printf -- '\nPrerequisite RMF Documents:\n'
  printf -- '- System Scope: present\n'
  printf -- '- Risk Assessment Plan: present\n'
  printf -- '- Risk Management Strategy: present\n'
  printf -- '- Control Baseline: present\n'
  printf -- '- Continuous Monitoring: present\n'
  printf -- '\nAuthorization Statement:\n'
  printf -- 'The Authorizing Official has reviewed the security assessment results and\n'
  printf -- 'determines that the risk to the system is acceptable for operation.\n'
  printf -- '\nRecorded: %s\n' "$(rmf_today)"
} > "$RMF_SYSTEM_DIR/authorization_package.txt"

# Generate POA&M
{
  printf -- 'Plan of Action and Milestones (POA&M)\n'
  printf -- 'System: %s\n' "$RMF_SYSTEM"
  printf -- '========================================\n\n'
  printf -- 'Control ID: AC-6\n'
  printf -- 'Description: Users have excessive privileges\n'
  printf -- 'Remediation: Implement least privilege access\n'
  printf -- 'Milestone Date: 2027-01-15\n'
  printf -- 'Responsible Party: Security Team\n'
  printf -- 'Priority: High\n'
  printf -- 'Status: Open\n'
  printf -- 'Recorded: %s\n' "$(rmf_today)"
  printf -- '----------------------------------------\n'
  printf -- 'Control ID: AU-6\n'
  printf -- 'Description: Audit logs not configured\n'
  printf -- 'Remediation: Implement audit logging\n'
  printf -- 'Milestone Date: 2027-02-15\n'
  printf -- 'Responsible Party: Security Team\n'
  printf -- 'Priority: Moderate\n'
  printf -- 'Status: Open\n'
  printf -- 'Recorded: %s\n' "$(rmf_today)"
  printf -- '----------------------------------------\n'
} > "$RMF_SYSTEM_DIR/poam.txt"

rmf_info "Authorize step example data generated for $RMF_SYSTEM"
echo ""
echo "Generated files:"
echo "  - $RMF_SYSTEM_DIR/authorization_package.txt"
echo "  - $RMF_SYSTEM_DIR/poam.txt"
