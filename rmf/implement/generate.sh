#!/bin/bash
# Implement: Generate example/starter data for all Implement step scripts.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: generate.sh [--system NAME] [--out DIR]
  Generates example/starter data for all Implement step scripts:
  control_implementation.sh, evidence_collection.sh, control_hardener.sh,
  evidence_auto_collect.sh, implementation_validator.sh."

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

mkdir -p "$RMF_SYSTEM_DIR/implement/hardening"

# Generate control implementation tracking
{
  printf -- 'Control Implementation Tracking\n'
  printf -- 'System: %s\n' "$RMF_SYSTEM"
  printf -- 'Updated: %s\n' "$(rmf_today)"
  printf -- '========================================\n\n'
  printf -- 'Control ID: AC-6\n'
  printf -- 'Status: implemented\n'
  printf -- 'Evidence: documents/ac-6-config.pdf\n'
  printf -- 'Notes: Least privilege enforced for all users\n'
  printf -- 'Updated: %s\n' "$(rmf_today)"
  printf -- '----------------------------------------\n'
  printf -- 'Control ID: AC-17\n'
  printf -- 'Status: implemented\n'
  printf -- 'Evidence: documents/ac-17-remote-access.pdf\n'
  printf -- 'Notes: MFA enforced for remote access\n'
  printf -- 'Updated: %s\n' "$(rmf_today)"
  printf -- '----------------------------------------\n'
} > "$RMF_SYSTEM_DIR/control_implementation.txt"

# Generate evidence log
{
  printf -- 'Evidence Log for %s\n' "$RMF_SYSTEM"
  printf -- '========================================\n\n'
  printf -- 'Control ID: AC-6\n'
  printf -- 'Source: /path/to/evidence.pdf\n'
  printf -- 'Destination: %s/evidence/AC-6/\n' "$RMF_SYSTEM_DIR"
  printf -- 'Description: Least privilege implementation evidence\n'
  printf -- 'Collected: %s\n' "$(rmf_today)"
  printf -- '----------------------------------------\n'
} > "$RMF_SYSTEM_DIR/evidence_log.txt"

# Generate hardening log
{
  printf -- 'Control Hardening Log\n'
  printf -- 'System: %s\n' "$RMF_SYSTEM"
  printf -- 'Control: AC-6\n'
  printf -- '========================================\n\n'
  printf -- 'Action: [DRY RUN]\n'
  printf -- 'Date: %s\n' "$(rmf_today)"
  printf -- 'Time: %s\n' "$(rmf_now)"
  printf -- 'User: %s\n' "$(whoami)"
  printf -- 'Result: DRY RUN\n'
  printf -- '----------------------------------------\n'
} > "$RMF_SYSTEM_DIR/implement/hardening/hardening_log.txt"

rmf_info "Implement step example data generated for $RMF_SYSTEM"
echo ""
echo "Generated files:"
echo "  - $RMF_SYSTEM_DIR/control_implementation.txt"
echo "  - $RMF_SYSTEM_DIR/evidence_log.txt"
echo "  - $RMF_SYSTEM_DIR/implement/hardening/hardening_log.txt"
