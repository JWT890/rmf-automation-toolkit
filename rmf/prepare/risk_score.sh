#!/bin/bash
# Prepare: NIST SP 800-60 / 160 risk scoring helper.
# Sources shared library and validates all input.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: risk_score.sh [--system NAME] [--vuln SEVERITY] [--asset CRITICALITY] [--threat INTEL]
  Calculates a risk score (vulnerability * asset * threat) and records it under systems/<name>/.
  Severity, criticality, and threat are integer scores (1-10)."

# --- argument parsing -------------------------------------------------------
RMF_SYSTEM=""
vuln=0
asset=0
threat=0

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
    --vuln)
      [[ $# -ge 2 ]] || rmf_die "--vuln requires a value"
      vuln=$2
      shift 2
      ;;
    --vuln=*)
      vuln=${1#*=}
      shift
      ;;
    --asset)
      [[ $# -ge 2 ]] || rmf_die "--asset requires a value"
      asset=$2
      shift 2
      ;;
    --asset=*)
      asset=${1#*=}
      shift
      ;;
    --threat)
      [[ $# -ge 2 ]] || rmf_die "--threat requires a value"
      threat=$2
      shift 2
      ;;
    --threat=*)
      threat=${1#*=}
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

# --- validation -------------------------------------------------------------
for pair in "vulnerability:$vuln" "asset:$asset" "threat:$threat"; do
  label="${pair%%:*}"
  value="${pair##*:}"
  [[ $value =~ ^[0-9]+$ ]] || rmf_die "$label score must be an integer, got: $value"
  (( value >= 1 && value <= 10 )) || rmf_die "$label score must be between 1 and 10, got: $value"
done

rmf_prepare_system

# --- functions --------------------------------------------------------------
calculate_risk_score() {
  local vulnerability_severity=$1
  local asset_criticality=$2
  local threat_intelligence=$3
  local risk_score
  risk_score=$(( vulnerability_severity * asset_criticality * threat_intelligence ))
  printf -- '%s\n' "$risk_score"
}

identify_risks() {
  rmf_info "Identifying risks for system: $RMF_SYSTEM"
  local assets=("Asset1" "Asset2" "Asset3")
  local vulnerabilities=("High" "Medium" "Low")
  local threats=("Active" "Inactive" "Targeted")

  for asset_name in "${assets[@]}"; do
    for vulnerability in "${vulnerabilities[@]}"; do
      for threat in "${threats[@]}"; do
        if [[ "$vulnerability" == "High" ]] || [[ "$threat" == "Active" ]]; then
          rmf_info "Potential risk detected: $asset_name - Vulnerability: $vulnerability, Threat: $threat"
        fi
      done
    done
  done
}

prioritize_risks() {
  local risk_scores=("150" "60" "90")
  local sorted_risk_scores
  mapfile -t sorted_risk_scores < <(printf -- '%s\n' "${risk_scores[@]}" | sort -nr)

  rmf_info "Prioritizing risks:"
  for score in "${sorted_risk_scores[@]}"; do
    rmf_info "Risk with score $score"
    if (( score >= 100 )); then
      rmf_info "  Action: taking immediate action for high priority risk"
    elif (( score >= 50 )); then
      rmf_info "  Action: planning to address soon"
    else
      rmf_info "  Action: monitoring"
    fi
  done
}

# --- main -------------------------------------------------------------------
main() {
  local risk_score
  risk_score=$(calculate_risk_score "$vuln" "$asset" "$threat")
  rmf_info "Calculated Risk Score: $risk_score"

  identify_risks
  prioritize_risks

  rmf_atomic_write "$RMF_SYSTEM_DIR/risk_score.txt" <<EOF
System Name: $RMF_SYSTEM
Vulnerability Severity: $vuln
Asset Criticality: $asset
Threat Intelligence: $threat
Risk Score: $risk_score
Recorded: $(rmf_today)
EOF

  rmf_info "Risk score recorded to $RMF_SYSTEM_DIR/risk_score.txt"
}

main "$@"
