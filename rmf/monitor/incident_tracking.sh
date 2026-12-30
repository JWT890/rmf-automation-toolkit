#!/bin/bash
# Monitor: Track security incidents and response actions.

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/common.sh"

usage="Usage: incident_tracking.sh [--system NAME] [--add] [--list] [--update ID]
  Tracks security incidents under systems/<system>/incidents/."

RMF_SYSTEM=""
add_incident=0
list_incidents=0
update_incident=""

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
    --add)
      add_incident=1
      shift
      ;;
    --list)
      list_incidents=1
      shift
      ;;
    --update)
      [[ $# -ge 2 ]] || rmf_die "--update requires an incident ID"
      update_incident=$2
      shift 2
      ;;
    --update=*)
      update_incident=${1#*=}
      shift
      ;;
    *)
      rmf_die "unknown argument: $1 (try --help)"
      ;;
  esac
done

[[ -n $RMF_SYSTEM ]] || rmf_die "--system is required (try --help)"

rmf_prepare_system

incidents_dir="$RMF_SYSTEM_DIR/incidents"
incidents_log="$incidents_dir/incidents_log.txt"
mkdir -p "$incidents_dir"

if (( list_incidents == 1 )); then
  if [[ -f $incidents_log ]]; then
    cat "$incidents_log"
  else
    rmf_info "No incidents found for system: $RMF_SYSTEM"
  fi
  exit 0
fi

if [[ -n $update_incident ]]; then
  if [[ -f $incidents_log ]]; then
    tmp=$(mktemp)
    found=0
    while IFS= read -r line; do
      if [[ $line == "Incident ID: $update_incident" ]]; then
        found=1
        printf -- '%s\n' "$line"
        continue
      fi
      if (( found == 1 )) && [[ $line == "Status: "* ]]; then
        read -r -p "New status (Open/In-Progress/Resolved/Closed): " new_status || rmf_die "no input provided"
        [[ "$new_status" =~ ^(Open|In-Progress|Resolved|Closed)$ ]] || rmf_die "invalid status"
        printf -- 'Status: %s\n' "$new_status"
        if [[ "$new_status" == "Resolved" || "$new_status" == "Closed" ]]; then
          printf -- 'Resolved: %s\n' "$(rmf_today)"
        fi
        found=0
        continue
      fi
      if (( found == 1 )) && [[ $line == "Incident ID: "* ]]; then
        found=0
      fi
      printf -- '%s\n' "$line"
    done < "$incidents_log" > "$tmp"
    mv "$tmp" "$incidents_log"
    rmf_info "Incident $update_incident updated"
    cat "$incidents_log"
  else
    rmf_die "No incidents log found for system: $RMF_SYSTEM"
  fi
  exit 0
fi

# Add new incident
if (( add_incident == 1 )); then
  read -r -p "Incident title: " inc_title || rmf_die "no input provided"
  read -r -p "Incident description: " inc_desc || rmf_die "no input provided"
  read -r -p "Severity (Critical/High/Medium/Low): " severity || rmf_die "no input provided"
  read -r -p "Detection method: " detect_method || rmf_die "no input provided"

  [[ "$severity" =~ ^(Critical|High|Medium|Low)$ ]] || rmf_die "severity must be Critical, High, Medium, or Low"

  inc_id="INC-$(date +%s)"

  {
    if [[ -f $incidents_log ]]; then
      cat "$incidents_log"
    else
      printf -- 'Security Incidents Log\n'
      printf -- 'System: %s\n' "$RMF_SYSTEM"
      printf -- '========================================\n\n'
    fi
    printf -- 'Incident ID: %s\n' "$inc_id"
    printf -- 'Title: %s\n' "$inc_title"
    printf -- 'Description: %s\n' "$inc_desc"
    printf -- 'Severity: %s\n' "$severity"
    printf -- 'Detection Method: %s\n' "$detect_method"
    printf -- 'Status: Open\n'
    printf -- 'Detected: %s\n' "$(rmf_today)"
    printf -- '----------------------------------------\n'
  } > "$incidents_log"

  rmf_info "Incident $inc_id created: $inc_title"
  cat "$incidents_log"
  exit 0
fi

rmf_die "specify --add, --list, or --update (try --help)"
