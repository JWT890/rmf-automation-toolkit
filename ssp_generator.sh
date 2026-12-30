#!/bin/bash
# System Security Plan (SSP) Generator.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

usage="Usage: ssp_generator.sh [--out FILE] [--dod] [--format pdf|docx|odt]
  Generates a System Security Plan document following NIST SP 800-18 structure.
  --dod marks the plan for the DoD RMF and prompts for a DoD Impact Level.
  --format converts the .txt output via pandoc (if installed)."

out_file="System_Security_Plan.txt"
dod=0
format=txt

while [[ $# -gt 0 ]]; do
  case $1 in
    --help|-h)
      printf -- '%s\n' "$usage"
      exit 0
      ;;
    --out)
      [[ $# -ge 2 ]] || rmf_die "--out requires a file path"
      out_file=$2
      shift 2
      ;;
    --out=*)
      out_file=${1#*=}
      shift
      ;;
    --dod)
      dod=1
      shift
      ;;
    --format)
      [[ $# -ge 2 ]] || rmf_die "--format requires a value (pdf, docx, odt, ...)"
      format=$2
      shift 2
      ;;
    --format=*)
      format=${1#*=}
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

rmf_info "Generating System Security Plan"

prompt_section() {
  local label=$1
  local answer
  read -r -p "$label: " answer || rmf_die "no input provided for $label"
  printf -- '%s\n' "$answer"
}

{
  printf -- 'System Security Plan (SSP)\n'
  printf -- '==========================\n\n'
  if (( dod == 1 )); then
    printf -- 'RMF Framework: DoD Risk Management Framework\n'
    printf -- 'DoD Impact Level: %s\n\n' "$(rmf_prompt_il 'DoD Impact Level')"
  else
    printf -- 'RMF Framework: NIST RMF (NIST SP 800-37)\n\n'
  fi

  printf -- '1. Introduction\n'
  printf -- ' - Overview of the system: %s\n' "$(prompt_section 'Enter system overview')"
  printf -- ' - Purpose of the SSP: %s\n' "$(prompt_section 'Enter purpose of the document')"
  printf -- ' - Scope and Boundaries: %s\n' "$(prompt_section 'Enter scope and boundaries')"

  printf -- '\n2. System Overview\n'
  printf -- ' - Description of the System Architecture: %s\n' "$(prompt_section 'System Architecture Description')"
  printf -- ' - Identification of components: %s\n' "$(prompt_section 'Enter hardware, software, and network components')"
  printf -- ' - Connectivity and interdependencies: %s\n' "$(prompt_section 'Enter connectivities and interdependencies')"

  printf -- '\n3. System Categorization\n'
  printf -- ' - Classification of the system: %s\n' "$(prompt_section 'Enter system categorization')"

  printf -- '\n4. Security Controls\n'
  printf -- ' - Access Controls: %s\n' "$(prompt_section 'Enter access controls')"
  printf -- ' - Identification and authentication: %s\n' "$(prompt_section 'Enter identification and authentication controls')"
  printf -- ' - Auditing and Monitoring: %s\n' "$(prompt_section 'Enter audit and monitoring controls')"
  printf -- ' - Incident Response: %s\n' "$(prompt_section 'Enter incident response procedures')"
  printf -- ' - Physical Security: %s\n' "$(prompt_section 'Enter physical security measures')"
  printf -- ' - Configuration Management: %s\n' "$(prompt_section 'Enter configuration management processes')"
  printf -- ' - Encryption: %s\n' "$(prompt_section 'Enter encryption usage')"
  printf -- ' - Network Security: %s\n' "$(prompt_section 'Enter network security controls')"

  printf -- '\n5. Security Policies and Procedures\n'
  printf -- ' - Acceptable User Policy: %s\n' "$(prompt_section 'Enter acceptable user policy')"
  printf -- ' - Password Policy: %s\n' "$(prompt_section 'Enter password policy')"
  printf -- ' - Incident Response Plan: %s\n' "$(prompt_section 'Enter incident response plan')"
  printf -- ' - Data Handling and Classification: %s\n' "$(prompt_section 'Enter data handling and classification guidelines')"

  printf -- '\n6. Risk Management\n'
  printf -- ' - Risk assessment methodology: %s\n' "$(prompt_section 'Enter risk assessment methodology')"
  printf -- ' - Identified risks and mitigations: %s\n' "$(prompt_section 'Enter identified risks and mitigations')"
  printf -- ' - Contingency planning: %s\n' "$(prompt_section 'Enter contingency planning details')"

  printf -- '\n7. Continuous Monitoring\n'
  printf -- ' - Procedures for ongoing security monitoring: %s\n' "$(prompt_section 'Enter monitoring procedures')"
  printf -- ' - Regular security assessments and audits: %s\n' "$(prompt_section 'Enter assessment and audit details')"

  printf -- '\n8. Security Training and Awareness\n'
  printf -- ' - Training programs: %s\n' "$(prompt_section 'Enter training program details')"
  printf -- ' - Awareness campaigns: %s\n' "$(prompt_section 'Enter awareness campaign details')"

  printf -- '\n9. Documentation and Records\n'
  printf -- ' - Maintenance of security-related documentation: %s\n' "$(prompt_section 'Enter documentation maintenance details')"
  printf -- ' - Record-keeping for security incidents and audits: %s\n' "$(prompt_section 'Enter record-keeping details')"

  printf -- '\n10. Appendices\n'
  printf -- ' - Supporting documents: %s\n' "$(prompt_section 'Enter supporting documents details')"

  printf -- '\nSSP Template Generation Complete\n'
  printf -- 'Generated: %s\n' "$(rmf_today)"
  printf -- 'Generated by: %s\n' "$(rmf_user)"

} > "$out_file"

rmf_info "System Security Plan generated: $out_file"
rmf_convert_format "$out_file" "$format"
