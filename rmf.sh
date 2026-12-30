#!/bin/bash
# rmf.sh - Main CLI entry point for Bash-RMF.
# Dispatches to individual RMF step scripts under rmf/<step>/.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/common.sh"

usage="Usage: rmf.sh <step> <command> [options]
Steps:
  prepare      Risk management preparation (scope, risk score, strategy, assessment plan)
  categorize   Information type categorization (scan, classify, log monitoring)
  select       Control selection (baseline, continuous monitoring)
  implement    Control implementation tracking, evidence, hardening, validation
  assess       System assessment (NIST 800-53 compliance checker)
  authorize    Authorization (package, POA&M)
  monitor      Continuous monitoring (checks, alerts, incidents, drift, scheduler)
  generate     Document generation (full package, SSP, SOP, SAP)
  export       Package a system's records into exports/<name>.tar.gz
  status       Show RMF progress checklist for a system
  list         List managed systems
  help         Show this help

Run 'rmf.sh <step>' to list a step's commands, or 'rmf.sh <step> <command> --help'
for command-specific options."

# Resolve a subcommand to a script path. Aliases map friendly CLI names to
# script filenames; otherwise the name is used with '-' converted to '_'.
rmf_resolve_script() {
  local step=$1
  local cmd=$2
  local script
  case "$step/$cmd" in
    prepare/scope) script=scope.sh ;;
    prepare/risk-score) script=risk_score.sh ;;
    prepare/risk-strategy) script=risk_man_strategy.sh ;;
    prepare/assess-plan) script=risk_assess_plan.sh ;;
    categorize/infotype) script=infotype.sh ;;
    categorize/scan|categorize/autotypescan) script=autotypescan.sh ;;
    categorize/log-monit) script=log_monit.sh ;;
    categorize/batch) script=batch_categorize.sh ;;
    categorize/dod-impact) script=dod_impact.sh ;;
    select/baseline) script=control_base.sh ;;
    select/contin-monit) script=contin_monit.sh ;;
    implement/control-status) script=control_implementation.sh ;;
    implement/evidence) script=evidence_collection.sh ;;
    implement/harden) script=control_hardener.sh ;;
    implement/evidence-auto) script=evidence_auto_collect.sh ;;
    implement/validate) script=implementation_validator.sh ;;
    assess/nist80053|assess/checker) script=checker_script.sh ;;
    assess/batch) script=batch_assess.sh ;;
    assess/sar) script=sar_generator.sh ;;
    assess/map-findings) script=finding_mapper.sh ;;
    authorize/package) script=auth_package.sh ;;
    authorize/poam) script=poam.sh ;;
    monitor/continuous) script=continuous_monitor.sh ;;
    monitor/alerts) script=alert_management.sh ;;
    monitor/incidents) script=incident_tracking.sh ;;
    monitor/log-monitor) script=log_monitor_auto.sh ;;
    monitor/config-drift) script=config_drift_detector.sh ;;
    monitor/access-review) script=access_review.sh ;;
    monitor/scheduler) script=monitoring_scheduler.sh ;;
    generate/full) script=full.sh ;;
    generate/ssp) script=ssp_generator.sh ;;
    generate/sop) script=sop_generator.sh ;;
    generate/sap) script=sap_generator.sh ;;
    *) script="" ;;
  esac

  if [[ -z $script ]]; then
    local candidate="$SCRIPT_DIR/rmf/$step/${cmd//-/_}.sh"
    [[ -f $candidate ]] && script="$candidate"
  else
    script="$SCRIPT_DIR/rmf/$step/$script"
  fi

  if [[ -z $script || ! -f $script ]]; then
    rmf_die "unknown command: $step $cmd (try 'rmf.sh $step' or 'rmf.sh help')"
  fi
  printf -- '%s\n' "$script"
}

# List commands available for a step.
rmf_list_step() {
  local step=$1
  case $step in
    prepare)     printf -- '%s\n' "  scope         Record authorization boundary" "  risk-score    Calculate NIST 800-60 risk score" "  risk-strategy Record risk management strategy" "  assess-plan   Create risk assessment plan" ;;
    categorize)  printf -- '%s\n' "  infotype      Classify a single file" "  scan          Scan a directory for sensitive keywords" "  log-monit     Check logging/monitoring configuration" "  batch         Batch classify multiple files" "  dod-impact    Compute DoD Impact Level (IL2-IL6)" ;;
    select)      printf -- '%s\n' "  baseline      Generate a control baseline (Low|Moderate|High, --dod for DoD RMF)" "  contin-monit  Create continuous monitoring strategy" ;;
    implement)   printf -- '%s\n' "  control-status    Track control implementation status" "  evidence         Collect evidence for a control" "  harden           Apply security hardening (--apply to enforce)" "  evidence-auto    Automatically collect system evidence" "  validate         Validate control implementation" ;;
    assess)      printf -- '%s\n' "  nist80053      NIST 800-53 compliance check (read-only)" "  batch          Batch assess multiple controls" "  sar            Generate Security Assessment Report" "  map-findings   Map findings to POA&M entries" ;;
    authorize)   printf -- '%s\n' "  package    Create authorization package" "  poam       Manage POA&M entries" ;;
    monitor)     printf -- '%s\n' "  continuous      Run continuous monitoring checks" "  alerts          Manage security alerts" "  incidents       Track security incidents" "  log-monitor     Automated log analysis and anomaly detection" "  config-drift    Detect unauthorized configuration changes" "  access-review   Automated user access review" "  scheduler       Schedule recurring monitoring (cron)" ;;
    generate)    printf -- '%s\n' "  full   Generate full RMF documentation package" "  ssp    Generate System Security Plan" "  sop    Generate Security Operations Plan" "  sap    Generate Security Assessment Plan" ;;
    *) rmf_die "unknown step: $step (try 'rmf.sh help')" ;;
  esac
}

cmd="${1:-}"

case $cmd in
  list)
    rmf_list_systems
    ;;
  export|status)
    sub="${2:-}"
    if [[ -z $sub || $sub == help || $sub == --help || $sub == -h ]]; then
      printf -- 'Usage: rmf.sh %s <system-name> [options]\n' "$cmd"
      exit 0
    fi
    shift 2
    exec bash "$SCRIPT_DIR/rmf/$cmd.sh" --system "$sub" "$@"
    ;;
  help|--help|-h|"")
    printf -- '%s\n' "$usage"
    ;;
  prepare|categorize|select|implement|assess|authorize|monitor|generate)
    step=$cmd
    sub="${2:-}"
    if [[ -z $sub || $sub == help || $sub == --help || $sub == -h ]]; then
      printf -- '%s commands:\n' "$step"
      rmf_list_step "$step"
      exit 0
    fi
    script=$(rmf_resolve_script "$step" "$sub")
    shift 2
    exec bash "$script" "$@"
    ;;
  *)
    # Allow top-level shortcuts for the document generators.
    case $cmd in
      ssp|sop|sap)
        script=$(rmf_resolve_script generate "$cmd")
        shift
        exec bash "$script" "$@"
        ;;
      *)
        rmf_die "unknown command: $cmd (try 'rmf.sh help')"
        ;;
    esac
    ;;
esac
