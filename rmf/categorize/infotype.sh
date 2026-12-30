#!/bin/bash
# Categorize: assign an information type (Public/Internal/Confidential) and sensitivity
# to a file, recording the result under systems/<name>/.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: infotype.sh [--system NAME] --file PATH
  Prompts for classification label and sensitivity level, then writes the
  assignment to systems/<name>/infotype_<sanitized-filename>.txt."

RMF_SYSTEM=""
input_file=""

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
    --file)
      [[ $# -ge 2 ]] || rmf_die "--file requires a path"
      input_file=$2
      shift 2
      ;;
    --file=*)
      input_file=${1#*=}
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

[[ -n $input_file ]] || rmf_die "--file is required (try --help)"
rmf_require_file "$input_file"

rmf_prepare_system

# --- classification label ---------------------------------------------------
printf -- 'Information Type Assignment\n'
printf -- 'File: %s\n\n' "$input_file"

local_type=""
while true; do
  read -r -p "Select info type (1. Public, 2. Internal, 3. Confidential): " type || rmf_die "no input provided"
  case $type in
    1) local_type="Public"; break ;;
    2) local_type="Internal"; break ;;
    3) local_type="Confidential"; break ;;
    *) printf -- 'Invalid choice. Please enter 1, 2, or 3.\n' >&2 ;;
  esac
done

local_level=""
while true; do
  read -r -p "Enter sensitivity level (1. Low, 2. Medium, 3. High): " level || rmf_die "no input provided"
  case $level in
    1) local_level="Low"; break ;;
    2) local_level="Medium"; break ;;
    3) local_level="High"; break ;;
    *) printf -- 'Invalid choice. Please enter 1, 2, or 3.\n' >&2 ;;
  esac
done

base_name=$(basename "$input_file")
safe_name=$(rmf_sanitize_name "$base_name")
out_file="$RMF_SYSTEM_DIR/infotype_${safe_name}.txt"

rmf_atomic_write "$out_file" <<EOF
System Name: $RMF_SYSTEM
Source File: $input_file
Information Type: $local_type
Sensitivity Level: $local_level
Recorded: $(rmf_today)
EOF

rmf_info "Classification written to $out_file"
printf -- '%s: %s / %s\n' "$input_file" "$local_type" "$local_level"
