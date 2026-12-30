#!/bin/bash
# Authorize: create and manage Plan of Action and Milestones (POA&M).

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: poam.sh [--system NAME] [--add] [--list]
  Manages POA&M entries for remediation tracking under systems/<name>/poam.txt."

RMF_SYSTEM=""
add_entry=0
list_entries=0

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
    --add)
      add_entry=1
      shift
      ;;
    --list)
      list_entries=1
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

rmf_prepare_system

poam_file="$RMF_SYSTEM_DIR/poam.txt"

if (( list_entries == 1 )); then
  if [[ -f $poam_file ]]; then
    cat "$poam_file"
  else
    rmf_info "No POA&M entries found for system: $RMF_SYSTEM"
  fi
  exit 0
fi

if (( add_entry == 1 )); then
  read -r -p "Finding/control ID (e.g. AC-6): " control_id || rmf_die "no input provided"
  read -r -p "Description of weakness: " description || rmf_die "no input provided"
  read -r -p "Remediation action: " remediation || rmf_die "no input provided"
  read -r -p "Milestone date (YYYY-MM-DD): " milestone || rmf_die "no input provided"
  read -r -p "Responsible party: " responsible || rmf_die "no input provided"
  read -r -p "Priority (High/Moderate/Low): " priority || rmf_die "no input provided"

  rmf_validate_date "$milestone" || rmf_die "milestone date must be YYYY-MM-DD"
  [[ "$priority" =~ ^(High|Moderate|Low)$ ]] || rmf_die "priority must be High, Moderate, or Low"

  {
    if [[ -f $poam_file ]]; then
      cat "$poam_file"
    else
      printf -- 'Plan of Action and Milestones (POA&M)\n'
      printf -- 'System: %s\n' "$RMF_SYSTEM"
      printf -- '========================================\n\n'
    fi
    printf -- 'Control ID: %s\n' "$control_id"
    printf -- 'Description: %s\n' "$description"
    printf -- 'Remediation: %s\n' "$remediation"
    printf -- 'Milestone Date: %s\n' "$milestone"
    printf -- 'Responsible Party: %s\n' "$responsible"
    printf -- 'Priority: %s\n' "$priority"
    printf -- 'Status: Open\n'
    printf -- 'Recorded: %s\n' "$(rmf_today)"
    printf -- '----------------------------------------\n\n'
  } > "$poam_file"

  rmf_info "POA&M entry added to $poam_file"
  exit 0
fi

rmf_die "specify --add or --list (try --help)"
