#!/bin/bash
# Select: generate a Continuous Monitoring strategy document.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: contin_monit.sh [--system NAME]
  Prompts for monitoring strategy details and writes a Continuous Monitoring
  document to systems/<name>/continuous_monitoring.txt."

RMF_SYSTEM=""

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

rmf_prepare_system

printf -- 'Continuous Monitoring Strategy Script\n'
printf -- '%s\n' '------------------------------------'

system_name="$RMF_SYSTEM"

read -r -p "Enter the monitoring frequency (daily, weekly, monthly): " monitoring_frequency || rmf_die "no input provided"
read -r -p "Enter the monitoring tools or methods (comma-separated): " monitoring_tools || rmf_die "no input provided"
read -r -p "Enter the notification mechanism in case of anomalies: " notification_mechanism || rmf_die "no input provided"

# Validate frequency
case $monitoring_frequency in
  daily|weekly|monthly) ;;
  *) rmf_die "monitoring frequency must be daily, weekly, or monthly" ;;
esac

out_file="$RMF_SYSTEM_DIR/continuous_monitoring.txt"

rmf_atomic_write "$out_file" <<EOF
Continuous Monitoring Strategy for $system_name
---------------------------------------------
Monitoring Frequency: $monitoring_frequency
Monitoring Tools/Methods: $monitoring_tools
Notification Mechanism: $notification_mechanism

Strategy:
- Implement $monitoring_frequency scans using $monitoring_tools
- Configure alerts for potential security incidents
- Notify the relevant stakeholders through $notification_mechanism

This strategy will help in the early detection of security issues and ensure timely response

Recorded: $(rmf_today)
EOF

rmf_info "Continuous Monitoring Strategy generated: $out_file"
cat "$out_file"
