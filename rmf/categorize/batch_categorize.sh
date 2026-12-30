#!/bin/bash
# Categorize: Batch keyword scanning for multiple files.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: batch_categorize.sh [--system NAME] --pattern PATTERN [--path DIR] [--output FILE]
  Scans multiple files for keyword patterns and categorizes them."

RMF_SYSTEM=""
pattern=""
path="."
output_file="categorization_report.txt"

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
    --pattern)
      [[ $# -ge 2 ]] || rmf_die "--pattern requires a value"
      pattern=$2
      shift 2
      ;;
    --pattern=*)
      pattern=${1#*=}
      shift
      ;;
    --path)
      [[ $# -ge 2 ]] || rmf_die "--path requires a path"
      path=$2
      shift 2
      ;;
    --path=*)
      path=${1#*=}
      shift
      ;;
    --output)
      [[ $# -ge 2 ]] || rmf_die "--output requires a file path"
      output_file=$2
      shift 2
      ;;
    --output=*)
      output_file=${1#*=}
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

[[ -n $RMF_SYSTEM ]] || rmf_die "--system is required (try --help)"
[[ -n $pattern ]] || rmf_die "--pattern is required (try --help)"
[[ -d $path ]] || rmf_die "path does not exist: $path"

rmf_prepare_system

categorize_file() {
  local file=$1
  local result="Unclassified"

  if [[ -r $file ]]; then
    if grep -q -i "$pattern" "$file" 2>/dev/null; then
      if grep -qi -E "confidential|restricted|private" "$file" 2>/dev/null; then
        result="Sensitive"
      else
        result="Confidential"
      fi
    elif grep -q -i "public|unclassified" "$file" 2>/dev/null; then
      result="Public"
    fi
  else
    result="Unreadable"
  fi

  printf -- '%s\t%s\n' "$file" "$result"
}

rmf_info "Batch categorizing: $path (pattern: $pattern)"

report_file="${output_file:-$RMF_SYSTEM_DIR/categorization_report.txt}"

{
  printf -- 'Categorization Report\n'
  printf -- 'System: %s\n' "$RMF_SYSTEM"
  printf -- 'Pattern: %s\n' "$pattern"
  printf -- 'Path: %s\n' "$path"
  printf -- 'Date: %s\n' "$(rmf_today)"
  printf -- '========================================\n\n'

  total=0
  sensitive=0
  confidential=0
  public=0
  unreadable=0

  if [[ -f $path ]]; then
    results=("$(categorize_file "$path")")
    while IFS=$'\t' read -r file result; do
      ((total+=1))
      case $result in
        Sensitive) ((sensitive+=1)) ;;
        Confidential) ((confidential+=1)) ;;
        Public) ((public+=1)) ;;
        Unreadable) ((unreadable+=1)) ;;
      esac
      printf -- 'File: %s, Category: %s\n' "$file" "$result"
    done < <(categorize_file "$path")
  elif [[ -d $path ]]; then
    while IFS= read -r -d '' file; do
      result="$(categorize_file "$file")"
      ((total+=1))
      case $result in
        Sensitive) ((sensitive+=1)) ;;
        Confidential) ((confidential+=1)) ;;
        Public) ((public+=1)) ;;
        Unreadable) ((unreadable+=1)) ;;
      esac
      printf -- 'File: %s, Category: %s\n' "$file" "$result"
    done < <(find "$path" -type f -print0 2>/dev/null)
  fi

  printf -- '\nSummary:\n'
  printf -- '--------\n'
  printf -- 'Total files: %d\n' "$total"
  printf -- 'Sensitive: %d\n' "$sensitive"
  printf -- 'Confidential: %d\n' "$confidential"
  printf -- 'Public: %d\n' "$public"
  printf -- 'Unreadable: %d\n' "$unreadable"
  printf -- '\nClassification Legend:\n'
  printf -- 'Sensitive: Contains confidential/restricted/private information\n'
  printf -- 'Confidential: Contains sensitive but non-critical information\n'
  printf -- 'Public: Public information\n'
  printf -- 'Unreadable: Could not be read\n'
} > "$report_file"

rmf_info "Categorization report written to $report_file"
cat "$report_file"
