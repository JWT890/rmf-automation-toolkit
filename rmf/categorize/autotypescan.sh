#!/bin/bash
# Categorize: recursively scan files/directories for keywords and assign
# an information type (Sensitive/Public/Unclassified).

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: autotypescan.sh [--system NAME] PATH
  Scans PATH (file or directory, recursively) for classification keywords and
  writes results to systems/<name>/autotype_scan.txt."

RMF_SYSTEM=""
scan_path=""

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
    --)
      shift
      scan_path=$1
      break
      ;;
    *)
      scan_path=$1
      shift
      ;;
  esac
done

[[ -n $scan_path ]] || rmf_die "PATH is required (try --help)"
[[ -e $scan_path ]] || rmf_die "path does not exist: $scan_path"

rmf_prepare_system

sensitive_keywords=("confidential" "restricted" "private")
public_keywords=("public" "unclassified")

build_grep_pattern() {
  local -a arr=("$@")
  local pattern=""
  local first=1
  for kw in "${arr[@]}"; do
    if (( first == 1 )); then
      pattern=$kw
      first=0
    else
      pattern="${pattern}|${kw}"
    fi
  done
  printf -- '%s' "$pattern"
}

sensitive_pattern=$(build_grep_pattern "${sensitive_keywords[@]}")
public_pattern=$(build_grep_pattern "${public_keywords[@]}")

rmf_info "Scanning: $scan_path (recursive)"

out_file="$RMF_SYSTEM_DIR/autotype_scan.txt"

classify_file() {
  local file=$1
  local info_type="Unclassified"

  if [[ -r $file ]]; then
    if grep -q -i -E "$sensitive_pattern" "$file" 2>/dev/null; then
      info_type="Sensitive"
    elif grep -q -i -E "$public_pattern" "$file" 2>/dev/null; then
      info_type="Public"
    fi
  else
    info_type="Unreadable"
  fi

  printf -- 'File: %s, Information Type: %s\n' "$file" "$info_type"
}

{
  printf -- 'Automated Information Type File Scan\n'
  printf -- 'Scan Path: %s\n' "$scan_path"
  printf -- 'Scan Date: %s\n' "$(rmf_today)"
  printf -- '%s
' '----------------------------------------'

  if [[ -f $scan_path ]]; then
    classify_file "$scan_path"
  elif [[ -d $scan_path ]]; then
    while IFS= read -r -d '' file; do
      classify_file "$file"
    done < <(find "$scan_path" -type f -print0 2>/dev/null)
  fi
} > "$out_file"

rmf_info "Scan results written to $out_file"
