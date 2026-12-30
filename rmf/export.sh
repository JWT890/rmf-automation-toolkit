#!/bin/bash
# Export: package a system's RMF records into a single tar.gz archive
# under exports/ for handoff to an Authorizing Official.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/common.sh"

usage="Usage: export.sh [--system NAME | --all]
  Bundles systems/<name>/ into exports/<name>_<timestamp>.tar.gz and
  prints the archive path. --all exports every system."

export_all=0
filtered=()
while [[ $# -gt 0 ]]; do
  case $1 in
    --all) export_all=1; shift ;;
    *)     filtered+=("$1"); shift ;;
  esac
done
set -- ${filtered[@]+"${filtered[@]}"}

if (( export_all == 1 )); then
  export_root=$(cd "$(rmf_systems_root)/.." && pwd)
  exports_dir="$export_root/exports"
  mkdir -p "$exports_dir"
  shopt -s nullglob
  sysdirs=("$(rmf_systems_root)"/*/)
  shopt -u nullglob
  (( ${#sysdirs[@]} > 0 )) || rmf_die "no systems found under $(rmf_systems_root)"
  for d in "${sysdirs[@]}"; do
    RMF_SYSTEM=$(basename "$d")
    stamp=$(date +%Y%m%d_%H%M%S)
    archive="$exports_dir/${RMF_SYSTEM}_$stamp.tar.gz"
    (
      cd "$export_root"
      tar -czf "$archive" "systems/$RMF_SYSTEM"
    )
    rmf_info "Exported $RMF_SYSTEM to $archive"
    printf -- '%s\n' "$archive"
  done
  exit 0
fi

rmf_parse_system_args "$usage" "$@"
rmf_prepare_system

[[ -d $RMF_SYSTEM_DIR ]] || rmf_die "system directory not found: $RMF_SYSTEM_DIR"

export_root="$(rmf_systems_root)/.."
export_root=$(cd "$export_root" && pwd)
exports_dir="$export_root/exports"
mkdir -p "$exports_dir"

stamp=$(date +%Y%m%d_%H%M%S)
archive="$exports_dir/${RMF_SYSTEM}_$stamp.tar.gz"

# Archive the system directory using a path relative to the repo root so the
# archive contains systems/<name>/... entries.
(
  cd "$export_root"
  tar -czf "$archive" "systems/$RMF_SYSTEM"
)

rmf_info "Exported $RMF_SYSTEM to $archive"
printf -- '%s\n' "$archive"
