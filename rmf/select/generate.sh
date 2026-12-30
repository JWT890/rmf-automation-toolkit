#!/bin/bash
# Select: Generate example/starter data for all Select step scripts.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: generate.sh [--system NAME] [--out DIR]
  Generates example/starter data for all Select step scripts:
  control_base.sh, contin_monit.sh."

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

# Generate control baseline
{
  printf -- 'Moderate Control Baseline\n'
  printf -- '========================\n'
  printf -- 'Control ID | Control Name | Minimum Baseline\n'
  printf -- '----------------------------------------\n'
  printf -- 'AC-1 | Policy and Procedures | Low\n'
  printf -- 'AC-2 | Account Management | Low\n'
  printf -- 'AC-3 | Access Enforcement | Low\n'
  printf -- 'AC-4 | Information Flow Enforcement | Moderate\n'
  printf -- 'AC-6 | Least Privilege | Moderate\n'
  printf -- 'SC-7 | Boundary Protection | Low\n'
  printf -- 'SC-13 | Cryptographic Protection | Low\n'
  printf -- '\nRecorded: %s\n' "$(rmf_today)"
} > "$RMF_SYSTEM_DIR/control_baseline.txt"

# Generate continuous monitoring
{
  printf -- 'Continuous Monitoring Strategy for %s\n' "$RMF_SYSTEM"
  printf -- '---------------------------------------------\n'
  printf -- 'Monitoring Frequency: weekly\n'
  printf -- 'Monitoring Tools/Methods: Splunk, Nessus\n'
  printf -- 'Notification Mechanism: Email to security team\n'
  printf -- '\nStrategy:\n'
  printf -- '- Implement weekly scans using Splunk, Nessus\n'
  printf -- '- Configure alerts for potential security incidents\n'
  printf -- '- Notify the relevant stakeholders through Email to security team\n'
  printf -- '\nThis strategy will help in the early detection of security issues and ensure timely response\n'
  printf -- '\nRecorded: %s\n' "$(rmf_today)"
} > "$RMF_SYSTEM_DIR/continuous_monitoring.txt"

rmf_info "Select step example data generated for $RMF_SYSTEM"
echo ""
echo "Generated files:"
echo "  - $RMF_SYSTEM_DIR/control_baseline.txt"
echo "  - $RMF_SYSTEM_DIR/continuous_monitoring.txt"
