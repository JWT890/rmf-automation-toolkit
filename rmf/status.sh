#!/bin/bash
# Status: print an RMF progress checklist for a system.
# Read-only; mirrors the checklist shown on the web dashboard.
#
# Options:
#   --json    machine-readable JSON summary
#   --csv     CSV rows: system,step,item,complete
#   --poam    also list overdue POA&M milestones in detail

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/common.sh"

usage="Usage: status.sh [--system NAME] [--json|--csv] [--poam]
  Prints per-step completion status for systems/<name>/."

json_out=0
csv_out=0
poam_detail=0
filtered=()
while [[ $# -gt 0 ]]; do
  case $1 in
    --json)  json_out=1; shift ;;
    --csv)   csv_out=1; shift ;;
    --poam)  poam_detail=1; shift ;;
    *)       filtered+=("$1"); shift ;;
  esac
done
set -- ${filtered[@]+"${filtered[@]}"}

rmf_parse_system_args "$usage" "$@"
rmf_prepare_system

has_file() { [[ -f $RMF_SYSTEM_DIR/$1 ]]; }
has_glob() { compgen -G "$RMF_SYSTEM_DIR/$1" >/dev/null; }
has_any() { has_file "$1" || has_glob "$1" || has_file "$2" || has_glob "$2"; }
dir_has_files() {
  [[ -d $RMF_SYSTEM_DIR/$1 ]] || return 1
  find "$RMF_SYSTEM_DIR/$1" -type f | grep -q .
}

ITEM_STEP=()
ITEM_LABEL=()
ITEM_DONE=()

total=0
done_count=0

collect_step() {
  local name=$1
  shift
  while [[ $# -gt 0 ]]; do
    local label=$1 cmd=$2
    total=$((total + 1))
    if eval "$cmd"; then
      ITEM_STEP+=("$name"); ITEM_LABEL+=("$label"); ITEM_DONE+=(1)
      done_count=$((done_count + 1))
    else
      ITEM_STEP+=("$name"); ITEM_LABEL+=("$label"); ITEM_DONE+=(0)
    fi
    shift 2
  done
}

collect_step "Prepare" \
  "System scope"            "has_file scope.txt" \
  "Risk score"              "has_file risk_score.txt" \
  "Risk strategy"           "has_file risk_strategy.txt" \
  "Assessment plan"         "has_file risk_assessment_plan.txt"

collect_step "Categorize" \
  "Info type classification" "has_any 'infotype_*.txt' infotype.txt" \
  "Auto type scan"           "has_any autotype_scan.txt autotypescan.txt" \
  "DoD impact level"         "has_file dod_impact.txt" \
  "Log monitoring check"     "has_any log_monitoring.txt log_monit.txt"

collect_step "Select" \
  "Control baseline"               "has_glob 'control_baseline_*.txt'" \
  "Continuous monitoring strategy" "has_file continuous_monitoring.txt"

collect_step "Implement" \
  "Control status records" "has_file control_implementation.txt" \
  "Evidence log"           "has_file evidence_log.txt" \
  "Evidence files"         "dir_has_files evidence"

collect_step "Assess" \
  "Batch findings"             "has_glob 'assess/*.txt'" \
  "Compliance check"           "has_file compliance_check.txt" \
  "Security Assessment Report" "has_file security_assessment_report.txt" \
  "POA&M mapping"              "has_any authorize/poam.txt poam.txt"

collect_step "Authorize" \
  "Authorization package" "has_file authorization_package.txt" \
  "POA&M"                 "has_any poam.txt authorize/poam.txt"

collect_step "Monitor" \
  "Monitoring logs" "has_any 'monitoring/*.txt' 'monitor/*.txt'" \
  "Alerts log"      "has_file alerts/alerts_log.txt" \
  "Incidents log"   "has_file incidents/incidents_log.txt"

collect_step "Generate" \
  "System Security Plan"     "has_any 'System_Security_Plan.txt' '*Security_Plan*.txt'" \
  "Security Operations Plan" "has_file SOP_Plan.txt"

# --- Last activity / staleness -------------------------------------------
newest=0
if stat -c %Y /dev/null >/dev/null 2>&1; then
  stat_fmt='-c %Y'   # GNU stat
else
  stat_fmt='-f %m'   # BSD/macOS stat
fi
while IFS= read -r m; do
  [[ -n $m && $m -gt $newest ]] && newest=$m
done < <(find "$RMF_SYSTEM_DIR" -type f -exec stat $stat_fmt {} + 2>/dev/null | sort -n)

if (( newest > 0 )); then
  now_epoch=$(date +%s)
  age_days=$(( (now_epoch - newest) / 86400 ))
  last_activity=$(date -d "@$newest" '+%Y-%m-%d %H:%M' 2>/dev/null || date -r "$newest" '+%Y-%m-%d %H:%M' 2>/dev/null || echo "unknown")
else
  age_days=-1
  last_activity="never"
fi
stale=0
(( age_days > 30 )) && stale=1

# --- POA&M overdue rollup -------------------------------------------------
today=$(rmf_today)
overdue_entries=()
for pf in "$RMF_SYSTEM_DIR/poam.txt" "$RMF_SYSTEM_DIR/authorize/poam.txt"; do
  [[ -f $pf ]] || continue
  while IFS='|' read -r cid mdate; do
    [[ -n $cid ]] && overdue_entries+=("$cid | milestone $mdate ($pf)")
  done < <(awk -v today="$today" '
    /^Control ID:/      { cid=$3 }
    /^Milestone Date:/  { mdate=$3 }
    /^Status:/ {
      if ($2 == "Open" && mdate != "" && mdate < today) print cid "|" mdate
      cid=""; mdate=""
    }' "$pf")
done

pct=0
(( total > 0 )) && pct=$(( done_count * 100 / total ))

# --- Output ---------------------------------------------------------------
if (( csv_out == 1 )); then
  printf 'system,step,item,complete\n'
  for i in "${!ITEM_LABEL[@]}"; do
    printf '%s,%s,%s,%s\n' "$RMF_SYSTEM" "${ITEM_STEP[$i]}" "${ITEM_LABEL[$i]}" "${ITEM_DONE[$i]}"
  done
  exit 0
fi

if (( json_out == 1 )); then
  printf '{\n'
  printf '  "system": "%s",\n' "$RMF_SYSTEM"
  printf '  "complete": %d,\n' "$done_count"
  printf '  "total": %d,\n' "$total"
  printf '  "percent": %d,\n' "$pct"
  printf '  "last_activity": "%s",\n' "$last_activity"
  printf '  "stale_days": %d,\n' "$age_days"
  printf '  "stale": %s,\n' "$([[ $stale == 1 ]] && echo true || echo false)"
  printf '  "poam_overdue": %d,\n' "${#overdue_entries[@]}"
  printf '  "items": [\n'
  for i in "${!ITEM_LABEL[@]}"; do
    comma=','
    [[ $i -eq $((${#ITEM_LABEL[@]} - 1)) ]] && comma=''
    printf '    {"step": "%s", "item": "%s", "complete": %s}%s\n' \
      "${ITEM_STEP[$i]}" "${ITEM_LABEL[$i]}" "$([[ ${ITEM_DONE[$i]} == 1 ]] && echo true || echo false)" "$comma"
  done
  printf '  ],\n'
  printf '  "poam_overdue_items": [\n'
  for i in "${!overdue_entries[@]}"; do
    comma=','
    [[ $i -eq $((${#overdue_entries[@]} - 1)) ]] && comma=''
    printf '    "%s"%s\n' "${overdue_entries[$i]}" "$comma"
  done
  printf '  ]\n'
  printf '}\n'
  exit 0
fi

# --- Human-readable -------------------------------------------------------
printf '\nSystem: %s\n' "$RMF_SYSTEM"
printf 'Last activity: %s' "$last_activity"
if (( stale == 1 )); then
  printf '  [STALE - no updates in %d days]' "$age_days"
fi
printf '\n'

last_step=""
for i in "${!ITEM_LABEL[@]}"; do
  if [[ ${ITEM_STEP[$i]} != "$last_step" ]]; then
    printf '\n%s\n' "${ITEM_STEP[$i]}"
    last_step=${ITEM_STEP[$i]}
  fi
  if [[ ${ITEM_DONE[$i]} == 1 ]]; then
    printf '    [x] %s\n' "${ITEM_LABEL[$i]}"
  else
    printf '    [ ] %s\n' "${ITEM_LABEL[$i]}"
  fi
done

printf '\nOverall: %d/%d checklist items complete (%d%%)\n' "$done_count" "$total" "$pct"
printf 'System records: %s\n' "$RMF_SYSTEM_DIR"

if (( ${#overdue_entries[@]} > 0 )); then
  printf '\nPOA&M overdue milestones: %d\n' "${#overdue_entries[@]}"
  for e in "${overdue_entries[@]}"; do
    printf '    ! %s\n' "$e"
  done
  if (( poam_detail == 1 )); then
    for pf in "$RMF_SYSTEM_DIR/poam.txt" "$RMF_SYSTEM_DIR/authorize/poam.txt"; do
      [[ -f $pf ]] && { printf '\n--- %s ---\n' "$pf"; cat "$pf"; }
    done
  fi
fi
