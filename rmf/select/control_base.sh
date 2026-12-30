#!/bin/bash
# Select: generate a control baseline document from the NIST 800-53 catalog.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

CATALOG="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/baseline_catalog.tsv"

usage="Usage: control_base.sh [--system NAME] --baseline {Low|Moderate|High} [--dod]
  Reads baseline_catalog.tsv and writes the applicable controls
  for the chosen baseline to systems/<name>/control_baseline_<baseline>.txt.
  --dod marks the baseline for the DoD RMF and notes CC SRG overlay requirements."

RMF_SYSTEM=""
baseline=""
dod=0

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
    --baseline)
      [[ $# -ge 2 ]] || rmf_die "--baseline requires a value"
      baseline=$2
      shift 2
      ;;
    --baseline=*)
      baseline=${1#*=}
      shift
      ;;
    --dod)
      dod=1
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

[[ -n $baseline ]] || rmf_die "--baseline is required (try --help)"
[[ "$baseline" =~ ^(Low|Moderate|High)$ ]] || rmf_die "baseline must be Low, Moderate, or High"

rmf_require_file "$CATALOG"
rmf_prepare_system

out_file="$RMF_SYSTEM_DIR/control_baseline_${baseline}.txt"

if (( dod == 1 )); then
  il_hint="See systems/<name>/dod_impact.txt (rmf.sh categorize dod-impact) for the DoD Impact Level."
else
  il_hint=""
fi

{
  if (( dod == 1 )); then
    printf -- 'DoD RMF Control Baseline (%s)\n' "$baseline"
    printf -- '%s\n' '========================'
    printf -- '%s\n' 'Framework: DoD Risk Management Framework'
    printf -- '%s\n' 'Note: DoD systems additionally select controls and enhancements'
    printf -- '%s\n' 'from the applicable Control Correlation Identifier (CCI) and'
    printf -- '%s\n' "SRG/overlay requirements for the system's DoD Impact Level."
    printf -- '%s\n' "$il_hint"
  else
    printf -- '%s Control Baseline\n' "$baseline"
    printf -- '%s\n' '========================'
  fi
  printf -- 'Control ID | Control Name | Minimum Baseline\n'
  printf -- '%s\n' '----------------------------------------'
  rmf_controls_for_baseline "$CATALOG" "$baseline" | while IFS=$'\t' read -r id name minimum; do
    printf -- '%s | %s | %s\n' "$id" "$name" "$minimum"
  done
  printf -- '\n'
  printf -- '%s\n' "Recorded: $(rmf_today)"
} > "$out_file"

rmf_info "Control baseline document generated: $out_file"
cat "$out_file"
