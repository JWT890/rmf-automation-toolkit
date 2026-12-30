#!/bin/bash
# Shared prompts, system records, and baseline helpers for Bash-RMF.

if [[ -z ${RMF_ROOT:-} ]]; then
  RMF_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
fi

set -euo pipefail

rmf_die() {
  printf -- 'error: %s\n' "$1" >&2
  exit 1
}

rmf_systems_root() {
  printf -- '%s\n' "${RMF_SYSTEMS_DIR:-$RMF_ROOT/systems}"
}

rmf_sanitize_name() {
  local cleaned
  cleaned=$(printf -- '%s' "$1" | tr -cd '[:alnum:]_-')
  [[ -n $cleaned ]] || rmf_die "system name must contain a letter, number, dash, or underscore"
  printf -- '%s\n' "$cleaned"
}

rmf_ensure_system() {
  local dir
  dir="$(rmf_systems_root)/$(rmf_sanitize_name "$1")"
  mkdir -p "$dir/evidence"
  printf -- '%s\n' "$dir"
}

rmf_parse_system_args() {
  local usage=$1
  shift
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
      *)
        rmf_die "unknown argument: $1 (try --help)"
        ;;
    esac
  done
}

rmf_prepare_system() {
  if [[ -z ${RMF_SYSTEM:-} ]]; then
    RMF_SYSTEM=$(rmf_prompt_required "System name")
  fi
  RMF_SYSTEM=$(rmf_sanitize_name "$RMF_SYSTEM")
  RMF_SYSTEM_DIR=$(rmf_ensure_system "$RMF_SYSTEM")
}

rmf_prompt() {
  local label=$1
  local default=${2:-}
  local answer=""
  local rc=0
  if [[ -n $default ]]; then
    read -r -p "$label [$default]: " answer || rc=$?
    printf -- '%s\n' "${answer:-$default}"
    return 0
  fi
  read -r -p "$label: " answer || rc=$?
  printf -- '%s\n' "$answer"
  if (( rc != 0 && ${#answer} == 0 )); then
    return 1
  fi
  return 0
}

rmf_prompt_required() {
  local label=$1
  local default=${2:-}
  local answer=""
  while true; do
    if ! answer=$(rmf_prompt "$label" "$default"); then
      rmf_die "no input for: $label"
    fi
    if [[ -n $answer ]]; then
      printf -- '%s\n' "$answer"
      return 0
    fi
    printf -- 'A value is required.\n' >&2
  done
}

rmf_normalize_impact() {
  local value
  value=$(printf -- '%s' "$1" | tr '[:upper:]' '[:lower:]')
  case $value in
    l|low) printf -- 'Low\n' ;;
    m|med|medium|moderate) printf -- 'Moderate\n' ;;
    h|high) printf -- 'High\n' ;;
    *) return 1 ;;
  esac
}

rmf_prompt_impact() {
  local label=$1
  local answer=""
  local normalized=""
  while true; do
    answer=$(rmf_prompt_required "$label (Low, Moderate, or High)")
    if normalized=$(rmf_normalize_impact "$answer"); then
      printf -- '%s\n' "$normalized"
      return 0
    fi
    printf -- 'Enter Low, Moderate, or High.\n' >&2
  done
}

rmf_normalize_il() {
  local value
  value=$(printf -- '%s' "$1" | tr '[:upper:]' '[:lower:]' | tr -cd '[:alnum:]')
  case $value in
    il2|2) printf -- 'IL2\n' ;;
    il4|4) printf -- 'IL4\n' ;;
    il5|5) printf -- 'IL5\n' ;;
    il6|6) printf -- 'IL6\n' ;;
    *) return 1 ;;
  esac
}

# Map a FIPS 199 impact level to the corresponding DoD Impact Level.
# IL6 is reserved for classified information and is never inferred.
rmf_il_for_impact() {
  case $1 in
    Low) printf -- 'IL2\n' ;;
    Moderate) printf -- 'IL4\n' ;;
    High) printf -- 'IL5\n' ;;
    *) return 1 ;;
  esac
}

rmf_prompt_il() {
  local label=${1:-DoD Impact Level}
  local answer=""
  local normalized=""
  while true; do
    answer=$(rmf_prompt_required "$label (IL2, IL4, IL5, or IL6)")
    if normalized=$(rmf_normalize_il "$answer"); then
      printf -- '%s\n' "$normalized"
      return 0
    fi
    printf -- 'Enter IL2, IL4, IL5, or IL6.\n' >&2
  done
}

rmf_prompt_date() {
  local label=$1
  local answer=""
  while true; do
    answer=$(rmf_prompt_required "$label (YYYY-MM-DD)")
    if [[ $answer =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
      printf -- '%s\n' "$answer"
      return 0
    fi
    printf -- 'Use YYYY-MM-DD.\n' >&2
  done
}

rmf_impact_rank() {
  case $1 in
    Low) printf -- '1\n' ;;
    Moderate) printf -- '2\n' ;;
    High) printf -- '3\n' ;;
    *) return 1 ;;
  esac
}

rmf_high_water() {
  local best=0
  local label=""
  local level rank
  [[ $# -ge 1 ]] || return 1
  for level in "$@"; do
    rank=$(rmf_impact_rank "$level") || return 1
    if (( rank > best )); then
      best=$rank
      label=$level
    fi
  done
  printf -- '%s\n' "$label"
}

rmf_read_field() {
  local file=$1
  local key=$2
  local line
  [[ -f $file ]] || return 1
  while IFS= read -r line || [[ -n $line ]]; do
    line=${line%$'\r'}
    if [[ $line == "$key: "* ]]; then
      printf -- '%s\n' "${line#"$key: "}"
      return 0
    fi
  done < "$file"
  return 1
}

rmf_atomic_write() {
  local dest=$1
  local tmp
  mkdir -p "$(dirname "$dest")"
  tmp=$(mktemp "${dest}.tmp.XXXXXX")
  cat > "$tmp"
  mv "$tmp" "$dest"
}

rmf_defs_value() {
  local file=$1
  local key=$2
  local line
  [[ -f $file ]] || return 1
  while IFS= read -r line || [[ -n $line ]]; do
    line=${line%$'\r'}
    if [[ $line =~ ^${key}[[:space:]]+([^[:space:]]+) ]]; then
      printf -- '%s\n' "${BASH_REMATCH[1]}"
      return 0
    fi
  done < "$file"
  return 1
}

rmf_set_defs_key() {
  local file=$1
  local key=$2
  local value=$3
  local tmp line found=0
  [[ -f $file ]] || rmf_die "login.defs file not found: $file"
  tmp=$(mktemp)
  while IFS= read -r line || [[ -n $line ]]; do
    line=${line%$'\r'}
    if [[ $line =~ ^${key}[[:space:]]+ ]]; then
      printf -- '%s %s\n' "$key" "$value" >> "$tmp"
      found=1
    else
      printf -- '%s\n' "$line" >> "$tmp"
    fi
  done < "$file"
  if (( found == 0 )); then
    printf -- '%s %s\n' "$key" "$value" >> "$tmp"
  fi
  mv "$tmp" "$file"
}

rmf_controls_for_baseline() {
  local catalog=$1
  local baseline=$2
  local need id name minimum have
  need=$(rmf_impact_rank "$baseline") || rmf_die "unknown baseline: $baseline"
  [[ -f $catalog ]] || rmf_die "catalog not found: $catalog"
  while IFS=$'\t' read -r id name minimum || [[ -n ${id:-} ]]; do
    id=${id%$'\r'}
    name=${name%$'\r'}
    minimum=${minimum%$'\r'}
    [[ -z ${id:-} || $id == \#* ]] && continue
    have=$(rmf_impact_rank "$minimum") || rmf_die "catalog row $id has unknown baseline '$minimum'"
    if (( have <= need )); then
      printf -- '%s\t%s\t%s\n' "$id" "$name" "$minimum"
    fi
  done < "$catalog"
}

rmf_user() {
  printf -- '%s\n' "${USER:-$(id -un 2>/dev/null || echo unknown)}"
}

rmf_today() {
  date +%Y-%m-%d
}

rmf_now() {
  date +%Y-%m-%dT%H:%M:%S
}

rmf_log() {
  local level=$1
  shift
  printf -- '[%s] [%s] %s\n' "$(rmf_now)" "$level" "$*" >&2
}

rmf_info() {
  rmf_log INFO "$*"
}

rmf_warn() {
  rmf_log WARN "$*"
}

rmf_error() {
  rmf_log ERROR "$*"
}

rmf_confirm() {
  local prompt=$1
  local answer=""
  read -r -p "${prompt} [y/N]: " answer || return 1
  [[ "$answer" =~ ^[Yy]$ ]]
}

rmf_require_file() {
  local file=$1
  [[ -f $file ]] || rmf_die "required file not found: $file"
  [[ -r $file ]] || rmf_die "required file not readable: $file"
}

rmf_require_dir() {
  local dir=$1
  [[ -d $dir ]] || rmf_die "required directory not found: $dir"
}

rmf_require_cmd() {
  local cmd=$1
  command -v "$cmd" >/dev/null 2>&1 || rmf_die "required command not found: $cmd"
}

rmf_validate_date() {
  local value=$1
  [[ $value =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || return 1
  date -d "$value" >/dev/null 2>&1
}

rmf_write_record() {
  local dest=$1
  shift
  rmf_atomic_write "$dest" <<< "$(cat)"
}

rmf_list_systems() {
  local root
  root="$(rmf_systems_root)"
  [[ -d $root ]] || return 0
  find "$root" -maxdepth 1 -mindepth 1 -type d -printf -- '%f\n' 2>/dev/null | sort
}

rmf_convert_format() {
  # Convert a generated text document to another format via pandoc.
  # Usage: rmf_convert_format FILE.txt FORMAT   (FORMAT: pdf|docx|odt|...)
  local txt_file=$1 format=$2
  [[ -n $format && $format != txt ]] || return 0
  if ! command -v pandoc >/dev/null 2>&1; then
    rmf_warn "pandoc not installed; keeping text output only ($txt_file)"
    return 0
  fi
  local out_file="${txt_file%.*}.$format"
  if pandoc "$txt_file" -o "$out_file" >/dev/null 2>&1; then
    rmf_info "Converted to $out_file"
  else
    rmf_warn "pandoc conversion to $format failed; kept $txt_file"
  fi
}
