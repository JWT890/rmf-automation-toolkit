#!/bin/bash
# Assess: Map assessment findings to POA&M entries for remediation tracking.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: finding_mapper.sh [--system NAME] [--findings FILE] [--priority {high|moderate|low}]
  Maps assessment findings to Plan of Action & Milestones (POA&M) entries
  for remediation tracking."

RMF_SYSTEM=""
findings_file=""
priority="moderate"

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
    --findings)
      [[ $# -ge 2 ]] || rmf_die "--findings requires a file path"
      findings_file=$2
      shift 2
      ;;
    --findings=*)
      findings_file=${1#*=}
      shift
      ;;
    --priority)
      [[ $# -ge 2 ]] || rmf_die "--priority requires a value"
      priority=$2
      shift 2
      ;;
    --priority=*)
      priority=${1#*=}
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

[[ -n $RMF_SYSTEM ]] || rmf_die "--system is required (try --help)"
[[ -n $findings_file ]] || rmf_die "--findings is required (try --help)"
[[ -f $findings_file ]] || rmf_die "findings file not found: $findings_file"
[[ "$priority" =~ ^(high|moderate|low)$ ]] || rmf_die "--priority must be: high, moderate, or low"

rmf_prepare_system

poam_dir="$RMF_SYSTEM_DIR/authorize"
mkdir -p "$poam_dir"
poam_file="$poam_dir/poam.txt"

mapped_count=0

# Read FAIL findings from findings file and create POA&M entries
{
  if [[ -f $poam_file ]]; then
    cat "$poam_file"
  else
    printf -- 'Plan of Action and Milestones (POA&M)\n'
    printf -- 'System: %s\n' "$RMF_SYSTEM"
    printf -- '========================================\n\n'
  fi

  grep '| FAIL |' "$findings_file" | while IFS='|' read -r control result output rest; do
    control=$(printf -- '%s' "$control" | xargs)
    output=$(printf -- '%s' "$output" | xargs)
    if [[ -n $control ]] && [[ $control != "Controls Assessed" ]]; then
      # Determine milestone date based on priority
      case $priority in
        high) milestone_days=30 ;;
        moderate) milestone_days=90 ;;
        low) milestone_days=180 ;;
      esac
      milestone=$(date -d "+$milestone_days days" +%Y-%m-%d 2>/dev/null || date -v+"${milestone_days}d" +%Y-%m-%d 2>/dev/null || echo "")

      printf -- 'Control ID: %s\n' "$control"
      printf -- 'Description: Assessment finding - %s\n' "$output"
      printf -- 'Remediation: Implement corrective action for control %s\n' "$control"
      printf -- 'Milestone Date: %s\n' "${milestone:-TBD}"
      printf -- 'Responsible Party: System Owner\n'
      printf -- 'Priority: %s\n' "$(printf -- '%s' "$priority" | tr '[:lower:]' '[:upper:]')"
      printf -- 'Status: Open\n'
      printf -- 'Source: Assessment Findings\n'
      printf -- 'Created: %s\n' "$(rmf_today)"
      printf -- '----------------------------------------\n'
      ((mapped_count+=1))
    fi
  done

  printf -- '\nTotal findings mapped to POA&M: %d\n' "$mapped_count"
} > "$poam_file"

rmf_info "Mapped $mapped_count findings to POA&M: $poam_file"
cat "$poam_file"
