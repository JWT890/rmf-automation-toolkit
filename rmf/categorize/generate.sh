#!/bin/bash
# Categorize: Generate example/starter data for all Categorize step scripts.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: generate.sh [--system NAME] [--out DIR]
  Generates example/starter data for all Categorize step scripts:
  infotype.sh, autotypescan.sh, log_monit.sh, batch_categorize.sh."

RMF_SYSTEM=""
out_dir="."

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
    --out)
      [[ $# -ge 2 ]] || rmf_die "--out requires a directory"
      out_dir=$2
      shift 2
      ;;
    --out=*)
      out_dir=${1#*=}
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

[[ -n $RMF_SYSTEM ]] || rmf_die "--system is required (try --help)"

rmf_prepare_system

# Generate infotype example
{
  printf -- 'Information Type Assignment\n'
  printf -- 'Source File: /path/to/document.txt\n'
  printf -- 'Information Type: Confidential\n'
  printf -- 'Sensitivity Level: High\n'
  printf -- 'Recorded: %s\n' "$(rmf_today)"
} > "$RMF_SYSTEM_DIR/infotype.txt"

# Generate autotypescan results
{
  printf -- 'Automated Information Type File Scan\n'
  printf -- 'Scan Path: /opt/data\n'
  printf -- 'Scan Date: %s\n' "$(rmf_today)"
  printf -- '----------------------------------------\n'
  printf -- 'File: /opt/data/report.pdf, Information Type: Confidential\n'
  printf -- 'File: /opt/data/manual.pdf, Information Type: Public\n'
  printf -- 'File: /opt/data/config.conf, Information Type: Sensitive\n'
} > "$RMF_SYSTEM_DIR/autotypescan.txt"

# Generate log monitoring data
{
  printf -- 'Logging and Monitor Configuration\n'
  printf -- '---------------------\n'
  printf -- 'Syslog Status: active\n'
  printf -- '\nLogrotate Configuration:\n'
  printf -- '/etc/logrotate.conf:\n'
  printf -- '  weekly\n'
  printf -- '  rotate 4\n'
  printf -- '  compress\n'
} > "$RMF_SYSTEM_DIR/log_monit.txt"

rmf_info "Categorize step example data generated for $RMF_SYSTEM"
echo ""
echo "Generated files:"
echo "  - $RMF_SYSTEM_DIR/infotype.txt"
echo "  - $RMF_SYSTEM_DIR/autotypescan.txt"
echo "  - $RMF_SYSTEM_DIR/log_monit.txt"
