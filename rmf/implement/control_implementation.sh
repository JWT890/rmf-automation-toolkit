#!/bin/bash
# Implement: Track implementation status of NIST 800-53 controls.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: control_implementation.sh [--system NAME] [--control ID] [--status {planned|in-progress|implemented|not-applicable}] [--evidence PATH] [--notes TEXT]
  Records the implementation status of a security control for a system."

RMF_SYSTEM=""
control_id=""
status=""
evidence_path=""
notes=""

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
    --control)
      [[ $# -ge 2 ]] || rmf_die "--control requires an ID"
      control_id=$2
      shift 2
      ;;
    --control=*)
      control_id=${1#*=}
      shift
      ;;
    --status)
      [[ $# -ge 2 ]] || rmf_die "--status requires a value"
      status=$2
      shift 2
      ;;
    --status=*)
      status=${1#*=}
      shift
      ;;
    --evidence)
      [[ $# -ge 2 ]] || rmf_die "--evidence requires a path"
      evidence_path=$2
      shift 2
      ;;
    --evidence=*)
      evidence_path=${1#*=}
      shift
      ;;
    --notes)
      [[ $# -ge 2 ]] || rmf_die "--notes requires text"
      notes=$2
      shift 2
      ;;
    --notes=*)
      notes=${1#*=}
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

[[ -n $RMF_SYSTEM ]] || rmf_die "--system is required (try --help)"
[[ -n $control_id ]] || rmf_die "--control is required (try --help)"
[[ "$status" =~ ^(planned|in-progress|implemented|not-applicable)$ ]] || rmf_die "--status must be: planned, in-progress, implemented, or not-applicable"

rmf_prepare_system

impl_file="$RMF_SYSTEM_DIR/control_implementation.txt"

# Copy existing file if it exists, otherwise start fresh
if [[ -f $impl_file ]]; then
  cp "$impl_file" "${impl_file}.bak"
fi

{
  if [[ -f "${impl_file}.bak" ]]; then
    cat "${impl_file}.bak"
    rm -f "${impl_file}.bak"
  fi

  printf -- 'Control Implementation Tracking\n'
  printf -- 'System: %s\n' "$RMF_SYSTEM"
  printf -- 'Updated: %s\n' "$(rmf_today)"
  printf -- '========================================\n\n'

  # Add/update this control entry
  found=0
  if [[ -f "${impl_file}.bak" ]]; then
    while IFS= read -r line; do
      if [[ $line == "Control ID: $control_id" ]]; then
        found=1
        printf -- 'Control ID: %s\n' "$control_id"
        printf -- 'Status: %s\n' "$status"
        [[ -n $evidence_path ]] && printf -- 'Evidence: %s\n' "$evidence_path"
        [[ -n $notes ]] && printf -- 'Notes: %s\n' "$notes"
        printf -- 'Updated: %s\n' "$(rmf_today)"
        printf -- '----------------------------------------\n'
        # Skip the old entry's remaining lines until next control or EOF
        continue
      fi
      if (( found == 1 )) && [[ $line == "Control ID: "* ]]; then
        found=0
      fi
      if (( found == 0 )); then
        printf -- '%s\n' "$line"
      fi
    done < "${impl_file}.bak"
  fi

  if (( found == 0 )); then
    printf -- 'Control ID: %s\n' "$control_id"
    printf -- 'Status: %s\n' "$status"
    [[ -n $evidence_path ]] && printf -- 'Evidence: %s\n' "$evidence_path"
    [[ -n $notes ]] && printf -- 'Notes: %s\n' "$notes"
    printf -- 'Updated: %s\n' "$(rmf_today)"
    printf -- '----------------------------------------\n'
  fi
} > "$impl_file"

rmf_info "Control $control_id implementation status updated: $status"
rmf_info "Implementation record written to $impl_file"
cat "$impl_file"
