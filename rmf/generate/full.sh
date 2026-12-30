#!/bin/bash
# Generate: generate a full RMF documentation package.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: rmf.sh generate full --system NAME [--output DIR]
  Generates a full RMF documentation package combining all step outputs
  under systems/<name>/rmf_package/."

RMF_SYSTEM=""
output_dir=""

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
    --output)
      [[ $# -ge 2 ]] || rmf_die "--output requires a directory"
      output_dir=$2
      shift 2
      ;;
    --output=*)
      output_dir=${1#*=}
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

[[ -n $RMF_SYSTEM ]] || rmf_die "--system is required (try --help)"

rmf_prepare_system

package_dir="$RMF_SYSTEM_DIR/rmf_package"
mkdir -p "$package_dir"

# Collect existing RMF documents and combine into package
{
  printf -- 'RMF Full Documentation Package\n'
  printf -- '=============================\n'
  printf -- 'System: %s\n' "$RMF_SYSTEM"
  printf -- 'Generated: %s\n' "$(rmf_today)"
  printf -- '\n'

  # Step: Prepare
  for f in "$RMF_SYSTEM_DIR"/prepare/*.txt; do
    [ -f "$f" ] && {
      printf -- '\n--- Prepare: %s ---\n' "$(basename "$f")"
      cat "$f"
    }
  done

  # Step: Categorize
  for f in "$RMF_SYSTEM_DIR"/categorize/*.txt; do
    [ -f "$f" ] && {
      printf -- '\n--- Categorize: %s ---\n' "$(basename "$f")"
      cat "$f"
    }
  done

  # Step: Select
  for f in "$RMF_SYSTEM_DIR"/select/*.txt; do
    [ -f "$f" ] && {
      printf -- '\n--- Select: %s ---\n' "$(basename "$f")"
      cat "$f"
    }
  done

  # Step: Authorize
  for f in "$RMF_SYSTEM_DIR"/authorize/*.txt; do
    [ -f "$f" ] && {
      printf -- '\n--- Authorize: %s ---\n' "$(basename "$f")"
      cat "$f"
    }
  done

  # Step: Implement
  for f in "$RMF_SYSTEM_DIR"/implement/*.txt "$RMF_SYSTEM_DIR"/evidence_log.txt; do
    [ -f "$f" ] && {
      printf -- '\n--- Implement: %s ---\n' "$(basename "$f")"
      cat "$f"
    }
  done

  # Step: Assess
  for f in "$RMF_SYSTEM_DIR"/assess/*.txt; do
    [ -f "$f" ] && {
      printf -- '\n--- Assess: %s ---\n' "$(basename "$f")"
      cat "$f"
    }
  done

  # Step: Monitor
  for f in "$RMF_SYSTEM_DIR"/monitor/*.txt; do
    [ -f "$f" ] && {
      printf -- '\n--- Monitor: %s ---\n' "$(basename "$f")"
      cat "$f"
    }
  done

} > "$package_dir/full_rmf_documentation.txt"

rmf_info "Full RMF documentation package generated: $package_dir/full_rmf_documentation.txt"
cat "$package_dir/full_rmf_documentation.txt"
