#!/bin/bash
# Categorize: FIPS 199 impact assessment mapped to a DoD Impact Level (IL2-IL6).
# Prompts for confidentiality, integrity, and availability impact, takes the
# highest, and records the resulting DoD IL under systems/<name>/.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: dod_impact.sh [--system NAME]
  Prompts for FIPS 199 confidentiality/integrity/availability impact levels,
  computes the DoD Impact Level (IL2-IL6), and writes the result to
  systems/<name>/dod_impact.txt."

rmf_parse_system_args "$usage" "$@"
rmf_prepare_system

out_file="$RMF_SYSTEM_DIR/dod_impact.txt"

conf=$(rmf_prompt_impact "Confidentiality impact")
integ=$(rmf_prompt_impact "Integrity impact")
avail=$(rmf_prompt_impact "Availability impact")

highest=$(rmf_high_water "$conf" "$integ" "$avail")
il=$(rmf_il_for_impact "$highest") || rmf_die "cannot map impact level to DoD IL: $highest"

rmf_atomic_write "$out_file" <<EOF
DoD Impact Level Assessment
===========================
System Name: $RMF_SYSTEM
Framework: DoD Risk Management Framework (RMF)

FIPS 199 Impact Levels:
  Confidentiality: $conf
  Integrity:       $integ
  Availability:    $avail

Highest Impact: $highest
DoD Impact Level: $il

Note: IL6 applies only to classified information and requires a
sponsoring authority with appropriate clearance; it is never inferred.
Overlay requirements (e.g., Control Correlation Identifiers and SRG
controls) are selected separately per the applicable CC SRG.

Recorded: $(rmf_today)
EOF

rmf_info "DoD impact level $il recorded to $out_file"
cat "$out_file"
