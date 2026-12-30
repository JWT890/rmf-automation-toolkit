#!/usr/bin/env bash
# Integration test suite for Bash-RMF.
# Creates a throwaway system, exercises each RMF step end-to-end, and
# verifies the expected record files are produced.
# Usage: bash tests/run_tests.sh

set -uo pipefail

cd "$(dirname "$0")/.."
export RMF_ROOT="$PWD"
source lib/common.sh

TESTSYS="test-suite-$$"
PASS=0
FAIL=0

cleanup() {
  rm -rf "$(rmf_systems_root)/$TESTSYS"
}
trap cleanup EXIT

t() {
  # t <description> <expected-file-under-system> <command...>
  local desc=$1 expected=$2
  shift 2
  if "$@" >/dev/null 2>&1; then
    if [[ -n $expected && ! -e "$(rmf_systems_root)/$TESTSYS/$expected" ]]; then
      printf -- 'FAIL: %s (missing %s)\n' "$desc" "$expected"
      FAIL=$((FAIL + 1))
    else
      printf -- 'PASS: %s\n' "$desc"
      PASS=$((PASS + 1))
    fi
  else
    printf -- 'FAIL: %s (command failed)\n' "$desc"
    FAIL=$((FAIL + 1))
  fi
}

echo "== help/syntax =="
for s in rmf.sh ssp_generator.sh sop_generator.sh sap_generator.sh \
         $(find rmf -name '*.sh' -type f | sort); do
  if bash "$s" --help >/dev/null 2>&1 || bash "$s" help >/dev/null 2>&1; then
    PASS=$((PASS + 1))
  else
    printf -- 'FAIL: %s --help\n' "$s"
    FAIL=$((FAIL + 1))
  fi
done

echo "== prepare =="
t "scope"            "scope.txt" \
  bash rmf/prepare/scope.sh --system "$TESTSYS" <<'EOF'
Test system for the suite.
10.0.0.0/8 boundary.
Web server, database.
Production.
EOF

t "risk score"       "risk_score.txt" \
  bash rmf/prepare/risk_score.sh --system "$TESTSYS" --vuln 5 --asset 6 --threat 4

t "risk strategy"    "risk_strategy.txt" \
  bash rmf/prepare/risk_man_strategy.sh --system "$TESTSYS" <<'EOF'
Moderate
Accept low and moderate risks.
Weekly review board.
EOF

t "assess plan"      "risk_assessment_plan.txt" \
  bash rmf/prepare/risk_assess_plan.sh --system "$TESTSYS" <<'EOF'
Validate controls.
Authorization boundary.
NIST 800-53A.
ISSO and assessor.
EOF

echo "== categorize =="
t "dod impact"       "dod_impact.txt" \
  bash rmf/categorize/dod_impact.sh --system "$TESTSYS" <<'EOF'
Moderate
High
Moderate
EOF

t "infotype"         "" \
  bash rmf/categorize/infotype.sh --system "$TESTSYS" \
    --file webapp/samples/sample_document.txt <<'EOF'
2
2
EOF

t "autotypescan"     "autotype_scan.txt" \
  bash rmf/categorize/autotypescan.sh --system "$TESTSYS" webapp/samples/scan_target

t "log monit"        "log_monitoring.txt" \
  bash rmf/categorize/log_monit.sh --system "$TESTSYS"

echo "== select =="
t "baseline"         "control_baseline_Low.txt" \
  bash rmf/select/control_base.sh --system "$TESTSYS" --baseline Low

t "contin monit"     "continuous_monitoring.txt" \
  bash rmf/select/contin_monit.sh --system "$TESTSYS" <<'EOF'
weekly
Wazuh, Nessus
soc@example.mil
EOF

echo "== implement =="
t "control status"   "control_implementation.txt" \
  bash rmf/implement/control_implementation.sh --system "$TESTSYS" \
    --control AC-6 --status implemented --notes "tested"

t "evidence"         "evidence_log.txt" \
  bash rmf/implement/evidence_collection.sh --system "$TESTSYS" \
    --control AC-6 --source webapp/samples/sample_document.txt --description "policy"

echo "== assess =="
t "batch assess"     "assess/assessment_findings.txt" \
  bash rmf/assess/batch_assess.sh --system "$TESTSYS" \
    --controls AC-6,AU-2 --out assessment_findings.txt

t "map findings"     "authorize/poam.txt" \
  bash rmf/assess/finding_mapper.sh --system "$TESTSYS" \
    --findings "$(rmf_systems_root)/$TESTSYS/assess/assessment_findings.txt" --priority high

t "sar"              "security_assessment_report.txt" \
  bash rmf/assess/sar_generator.sh --system "$TESTSYS" --assessor "Test Assessor" \
    --out "$(rmf_systems_root)/$TESTSYS/security_assessment_report.txt"

echo "== authorize =="
t "auth package"     "authorization_package.txt" \
  bash rmf/authorize/auth_package.sh --system "$TESTSYS" <<'EOF'
Jane AO
Authorize
2025-07-01
None
2026-07-01
EOF

t "poam add"         "poam.txt" \
  bash rmf/authorize/poam.sh --system "$TESTSYS" --add <<'EOF'
SI-2
Missing patches.
Deploy patches.
2025-09-30
SysAdmin
High
EOF

echo "== monitor =="
t "alerts add"       "alerts/alerts_log.txt" \
  bash rmf/monitor/alert_management.sh --system "$TESTSYS" --add <<'EOF'
Test alert
Something happened.
Medium
monitor
EOF

t "incidents add"    "incidents/incidents_log.txt" \
  bash rmf/monitor/incident_tracking.sh --system "$TESTSYS" --add <<'EOF'
Test incident
Breach attempt.
Low
log monitor
EOF

t "config drift"     "" \
  bash rmf/monitor/config_drift_detector.sh --system "$TESTSYS" \
    --baseline webapp/samples/sample_config_baseline.txt \
    --check webapp/samples/sample_config_current.txt

t "log monitor"      "" \
  bash rmf/monitor/log_monitor_auto.sh --system "$TESTSYS" \
    --log-file webapp/samples/sample_auth.log --pattern "Failed password" --hours 720

echo "== generate =="
SSP_INPUT=$(mktemp)
for _ in $(seq 60); do echo 'sample answer'; done > "$SSP_INPUT"
t "ssp"              "ssp_test.txt" \
  bash -c "bash ssp_generator.sh --out '$(rmf_systems_root)/$TESTSYS/ssp_test.txt' < '$SSP_INPUT'"
rm -f "$SSP_INPUT"

echo "== export & status =="
t "status"           "" bash rmf/status.sh --system "$TESTSYS"
t "export"           "" bash rmf/export.sh --system "$TESTSYS"

echo
echo "Results: $PASS passed, $FAIL failed"
(( FAIL == 0 ))
