#!/bin/bash
# Implement: Collect and organize evidence files for RMF controls.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: evidence_collection.sh [--system NAME] --control ID --source PATH [--description TEXT]
  Copies evidence files into systems/<system>/evidence/ and records them in
  systems/<system>/evidence_log.txt."

RMF_SYSTEM=""
control_id=""
source_path=""
description=""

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
    --source)
      [[ $# -ge 2 ]] || rmf_die "--source requires a path"
      source_path=$2
      shift 2
      ;;
    --source=*)
      source_path=${1#*=}
      shift
      ;;
    --description)
      [[ $# -ge 2 ]] || rmf_die "--description requires text"
      description=$2
      shift 2
      ;;
    --description=*)
      description=${1#*=}
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

[[ -n $RMF_SYSTEM ]] || rmf_die "--system is required (try --help)"
[[ -n $control_id ]] || rmf_die "--control is required (try --help)"
[[ -n $source_path ]] || rmf_die "--source is required (try --help)"
[[ -e $source_path ]] || rmf_die "source path does not exist: $source_path"

rmf_prepare_system

evidence_dir="$RMF_SYSTEM_DIR/evidence"
log_file="$RMF_SYSTEM_DIR/evidence_log.txt"

mkdir -p "$evidence_dir"

# Copy source into evidence directory with control-based subfolder
dest_dir="$evidence_dir/${control_id}"
mkdir -p "$dest_dir"

if [[ -f $source_path ]]; then
  cp "$source_path" "$dest_dir/"
  copied_file=$(basename "$source_path")
elif [[ -d $source_path ]]; then
  cp -r "$source_path"/* "$dest_dir/" 2>/dev/null || true
  copied_file="<directory contents>"
fi

# Append to evidence log
{
  if [[ -f $log_file ]]; then
    cat "$log_file"
  else
    printf -- 'Evidence Collection Log\n'
    printf -- 'System: %s\n' "$RMF_SYSTEM"
    printf -- '========================================\n\n'
  fi
  printf -- 'Control ID: %s\n' "$control_id"
  printf -- 'Source: %s\n' "$source_path"
  printf -- 'Destination: %s/%s\n' "$dest_dir" "$copied_file"
  [[ -n $description ]] && printf -- 'Description: %s\n' "$description"
  printf -- 'Collected: %s\n' "$(rmf_today)"
  printf -- '----------------------------------------\n'
} > "$log_file"

rmf_info "Evidence collected for control $control_id"
rmf_info "Evidence log written to $log_file"
cat "$log_file"
