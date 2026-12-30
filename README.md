# Sentinel RMF Operations (Bash-RMF)


Purpose of this repo is a project to familiarize Risk Management Framework, RMF, by automating certain tasks in the RMF process

The NIST RMF Framework is a guide for helping organizations mitigate, resolve, or manage vulnerabilities in their systems. The important steps are Prepare, Categorize, Select, Implement, Assess, Authorize, and Monitor.   
The Prepare step involves actions taken to get a team or organization ready to manage risks regarding info and the scope of the process entailed and involves management involvement.   
The Categorize step involves sorting the data based on how sensitive it is based on impact level and uses the CIA triad or Confidentiality, Integrity, and Availability.   
The Select step involves choosing the appropriate tools or actions to protect the system/info from risk and or vulnerabilities according to the security baselines.   
The Assess step involves making sure that the controls are in place and where they need to be.   
The Authorize step involves getting a senior management official to allow operation and reviewing results from a risk assessment.   
The Monitor step involves watching for any incidents to happen and reporting for when one does or if changes occur.   

Explainer of script functions:   
Prepare:  
riskscore.sh satisfies NIST SP 800-60 and 160  
risk_assess_plan.sh generates and creates an assessment plan  
scope.sh defines the scope through taking certain criteria  
risk_man_strategy creates a risk management strategy based on tolerance, acceptance, and communication  

Categorize:  
infotype.sh and autotypescan.sh satisfies NIST SP 800-160  
infotype.sh script has the user choose a file to categorize based on levels and classification type  
autotypescan.sh script has the user enter either a file or directory to scan based on certain keywords such as Unclassified and Public  
log_monit.sh script checks the syslog status using systemctl and prints it status and prints the contents of the logrotate.conf file

Select:  
contin_monit.sh script creates a Continuous Monitoring document to define/select a strategy regarding monitoring  
control_base.sh script creates a Controls Baseline document determined by asking the user to select which baseline they want to have from either NIST, CIS, or ISO

Bash NIST 800-53 checker_script.sh
The purpose of this script is to check for system compliance with NIST 800-53 by automating select controls with Bash  
AC-6 (Least Privilege): makes sure that all accounts have their respective permissions based on UID  
CM-6 (Password policies): makes sure that all passwords have a max, min, and warn range before expiration  
CS-28 (Sensitive file permissions): Makes sure only root has access to sensitive info  
SI-2 (Up to date system): Checks for system is up to date with latest patch or update  
SC-28 (Protection of Information at Rest): Checks for if the disk is encrypted. If not, manually enable it  
Sentinel RMF Operations automates NIST / DoD Risk Management Framework (RMF)
tasks using Bash scripts, plus a web dashboard (**Sentinel RMF Operations**)
for non-technical users. It covers all seven RMF steps: Prepare, Categorize,
Select, Implement, Assess, Authorize, and Monitor — with first-class DoD
Impact Level (IL2–IL6) support.

## Repository Structure

Bash-RMF/
├── rmf.sh                  # Main CLI entry point
├── lib/
│   └── common.sh           # Shared library (prompts, validation, logging, atomic writes)
├── rmf/
│   ├── prepare/            # RMF Prepare step (+ generate.sh example data)
│   │   ├── scope.sh
│   │   ├── risk_score.sh
│   │   ├── risk_man_strategy.sh
│   │   ├── risk_assess_plan.sh
│   │   └── generate.sh
│   ├── categorize/         # RMF Categorize step
│   │   ├── infotype.sh
│   │   ├── autotypescan.sh
│   │   ├── log_monit.sh
│   │   ├── batch_categorize.sh
│   │   ├── dod_impact.sh             # FIPS 199 C/I/A -> DoD IL (IL2-IL6)
│   │   └── generate.sh
│   ├── select/             # RMF Select step
│   │   ├── control_base.sh
│   │   ├── contin_monit.sh
│   │   ├── generate.sh
│   │   └── baseline_catalog.tsv
│   ├── implement/          # RMF Implement step
│   │   ├── control_implementation.sh   # Track control implementation status
│   │   ├── evidence_collection.sh      # Collect evidence files manually
│   │   ├── control_hardener.sh         # Apply security configurations (hardening)
│   │   ├── evidence_auto_collect.sh    # Automatically collect system evidence
│   │   ├── implementation_validator.sh # Validate controls are working
│   │   └── generate.sh
│   ├── assess/             # RMF Assess step
│   │   ├── checker_script.sh           # NIST 800-53 compliance checker
│   │   ├── batch_assess.sh             # Batch assess multiple controls
│   │   ├── sar_generator.sh            # Generate Security Assessment Report (SAR)
│   │   ├── finding_mapper.sh           # Map findings to POA&M entries
│   │   └── generate.sh
│   ├── authorize/          # RMF Authorize step
│   │   ├── auth_package.sh
│   │   ├── poam.sh
│   │   └── generate.sh
│   ├── monitor/            # RMF Monitor step
│   │   ├── continuous_monitor.sh       # Ongoing monitoring checks
│   │   ├── alert_management.sh         # Manage security alerts
│   │   ├── incident_tracking.sh        # Track security incidents
│   │   ├── log_monitor_auto.sh         # Automated log analysis & anomaly detection
│   │   ├── config_drift_detector.sh    # Detect unauthorized config changes
│   │   ├── access_review.sh            # Automated user access review
│   │   ├── monitoring_scheduler.sh     # Schedule recurring monitoring via cron
│   │   └── generate.sh
│   ├── export.sh           # Package a system's records into exports/<name>.tar.gz
│   └── status.sh           # Print the RMF progress checklist for a system
├── tests/
│   └── run_tests.sh        # Integration test suite
├── sap_generator.sh        # Security Assessment Plan generator
├── sop_generator.sh        # Security Operations Plan generator
├── ssp_generator.sh        # System Security Plan generator
├── webapp/                 # Web Dashboard (Flask GUI)
│   ├── app.py              # Flask application
│   ├── run.sh              # Start script (Linux/Mac)
│   ├── run.bat             # Start script (Windows)
│   ├── requirements.txt    # Python dependencies
│   ├── samples/            # Bundled sample files for forms/uploads
│   ├── static/             # CSS, JS, images
│   └── templates/          # HTML templates
├── .github/workflows/ci.yml # GitHub Actions CI
├── LICENSE
├── CONTRIBUTING.md
└── README.md

All RMF records are stored under systems/<system-name>/ (or $RMF_SYSTEMS_DIR if set),
never in the current working directory.

## Quick Start

### 1. Make scripts executable

chmod +x rmf.sh
chmod +x lib/common.sh
chmod +x rmf/*.sh
chmod +x rmf/prepare/*.sh
chmod +x rmf/categorize/*.sh
chmod +x rmf/select/*.sh
chmod +x rmf/implement/*.sh
chmod +x rmf/monitor/*.sh
chmod +x rmf/authorize/*.sh
chmod +x rmf/assess/*.sh
chmod +x tests/run_tests.sh
chmod +x sap_generator.sh sop_generator.sh ssp_generator.sh

### 2. Using the CLI

./rmf.sh help

# List managed systems
./rmf.sh list

# --- CATEGORIZE ---
# Classify a file
./rmf.sh categorize infotype --system myapp --file /path/to/file.txt
# Scan a directory for keywords
./rmf.sh categorize scan --system myapp /path/to/directory
# Check logging/monitoring config
./rmf.sh categorize log-monit --system myapp
# Compute DoD Impact Level from FIPS 199 C/I/A impact (DoD RMF)
./rmf.sh categorize dod-impact --system myapp

# --- SELECT ---
# Generate a control baseline (add --dod for DoD RMF / CC SRG overlays)
./rmf.sh select baseline --system myapp --baseline Moderate --dod
# Create continuous monitoring strategy
./rmf.sh select contin-monit --system myapp

# --- IMPLEMENT ---
# Track control implementation status
./rmf.sh implement control-status --system myapp --control AC-6 --status implemented
# Collect evidence for a control
./rmf.sh implement evidence --system myapp --control AC-6 --source /path/to/evidence
# Harden a control (apply security configuration)
sudo ./rmf.sh implement harden --system myapp --control CM-6 --apply
# Automatically collect system evidence
./rmf.sh implement evidence-auto --system myapp --control AC-6 --type config
# Validate control implementation
./rmf.sh implement validate --system myapp --control AC-6 --fix

# --- ASSESS ---
# Run NIST 800-53 compliance check (read-only)
./rmf.sh assess nist80053 --system myapp
# Batch assess multiple controls
./rmf.sh assess batch --system myapp --controls "AC-6,CM-6,SC-28,SI-2"
# Generate Security Assessment Report (SAR)
./rmf.sh assess sar --system myapp --assessor "John Smith"
# Map findings to POA&M
./rmf.sh assess map-findings --system myapp --findings findings.txt

# --- AUTHORIZE ---
# Create authorization package (--dod for DoD RMF)
./rmf.sh authorize package --system myapp --dod
# Manage POA&M entries
./rmf.sh authorize poam --system myapp --add
./rmf.sh authorize poam --system myapp --list

# --- MONITOR ---
# Run continuous monitoring check
./rmf.sh monitor continuous --system myapp --check account-review
# Automated log analysis with anomaly detection
./rmf.sh monitor log-monitor --system myapp --log-file /var/log/auth.log --alert
# Detect configuration drift
./rmf.sh monitor config-drift --system myapp --baseline baseline.txt --alert
# Automated user access review
./rmf.sh monitor access-review --system myapp --alert
# Schedule recurring monitoring (cron)
./rmf.sh monitor scheduler --system myapp --install --frequency daily

# --- STATUS & EXPORT ---
# Print the RMF progress checklist for a system
# (adds last-activity age, STALE flag >30d, and POA&M overdue milestones;
#  --json / --csv for machine-readable output, --poam for full POA&M detail)
./rmf.sh status myapp --json
# Package a system's records into exports/myapp_<timestamp>.tar.gz
# (--all exports every system under systems/)
./rmf.sh export myapp
./rmf.sh export --all

# --- Generate Documents ---
# System Security Plan (--dod for DoD RMF; --format pdf|docx|odt via pandoc)
./ssp_generator.sh --out myapp_SSP.txt --dod --format docx
# Security Operations Plan
./sop_generator.sh --owner "Security Team" --version 2.0 --out myapp_SOP.txt
# Security Assessment Plan
./sap_generator.sh --name myapp --out .

### 3. Using the Web Dashboard (GUI)

For users who prefer not to use the command line, Sentinel RMF Operations
includes a Flask-based web dashboard covering every RMF step.

#### Start the dashboard

Linux/Mac:
```bash
cd webapp
./run.sh
```

Windows:
```cmd
cd webapp
run.bat
```

Or manually:
```bash
cd webapp
pip install -r requirements.txt
python3 app.py
```

The server prints an access URL containing a random key:

```
Open: http://127.0.0.1:5000/?key=<token>
```

Open that URL once — the session stays authenticated until the browser
closes. Configuration:

| Variable | Effect |
|----------|--------|
| `RMF_DASHBOARD_TOKEN` | Reuse a fixed access key across restarts |
| `RMF_DASHBOARD_AUTH=off` | Disable the access gate entirely |
| `RMF_DASHBOARD_HTTPS=1` | Set the `Secure` flag on session cookies (behind HTTPS) |

The app also enforces browser security headers (CSP, `X-Frame-Options`,
`nosniff`), rate-limits failed key attempts (5 per 5 minutes per IP), and
offers **Revoke All** in the header to invalidate every session at once.
Every script run is appended to `systems/<name>/audit.log` for audit
readiness.

#### Dashboard features

- **RMF pipeline overview** — the 7-step authorization workflow at a glance
- **Per-system progress** — checklist + percentage bar computed from actual
  records (scope, baseline, evidence, POA&M, authorization, etc.)
- **Script result viewer** — every action shows the script's full output,
  success/failure, and errors
- **Document uploads** — drag-and-drop files onto any form that needs a path,
  or use the Upload page; files land in `systems/<name>/uploads/` with
  download/delete and are reused across tools
- **Sample data** — every form has a "Sample Data" button that fills in
  realistic values; file fields point at bundled samples in `webapp/samples/`
  (policy doc, assessment findings, auth log, drifted configs, scan targets)
- **DoD RMF setup** — one-click scope + DoD Impact Level + control baseline
- **Demo system** — seeds a fully populated sample system end-to-end
- **Export package** — downloads `exports/<system>.tar.gz` for AO handoff
- **Stale-system detection** — systems with no file activity in 30+ days get
  a STALE badge; each system page shows last activity and a persistent
  audit log of every action run against it
- **Light/dark theme** toggle, document/upload search filters

Route coverage: Prepare (scope, risk score/strategy, assessment plan,
example data, DoD setup), Categorize (infotype, scan, log monitor, DoD
impact, batch), Select (baseline, continuous monitoring), Implement
(control status, evidence, hardening, auto-evidence, validation), Assess
(NIST 800-53 checker, batch, SAR, finding mapping), Authorize (package,
POA&M), Monitor (continuous checks, alerts, incidents, log monitor, drift,
access review, scheduler), Generate (SSP, SOP, SAP, full package).

### 4. Using scripts directly

Each script is also executable independently:

./rmf/prepare/scope.sh --system myapp
./ssp_generator.sh --out myapp_SSP.txt

## Testing

```bash
bash tests/run_tests.sh
```

Runs a 67-check integration suite: help output for every script, then an
end-to-end pass through all seven RMF steps on a throwaway system, finishing
with `status` and `export`. A pytest suite (`tests/test_webapp.py`, 11
tests) covers the Flask app: token auth, rate limiting, security headers,
session revocation, and a real script POST. CI runs both plus shellcheck
and `bash -n` on every push.

```bash
pip install flask pytest
python -m pytest tests/test_webapp.py -v
```

## RMF Step Coverage

| RMF Step | Scripts | Purpose |
|----------|---------|---------|
| Prepare | scope.sh, risk_score.sh, risk_man_strategy.sh, risk_assess_plan.sh | Authorization boundary, risk scoring, strategy, assessment plan |
| Categorize | infotype.sh, autotypescan.sh, log_monit.sh, batch_categorize.sh, dod_impact.sh | Classify information, scan files, check logging, compute DoD IL |
| Select | control_base.sh, contin_monit.sh | Control baselines, continuous monitoring strategy |
| Implement | control_implementation.sh, evidence_collection.sh, control_hardener.sh, evidence_auto_collect.sh, implementation_validator.sh | Track control status, collect evidence, harden controls, validate implementation |
| Assess | checker_script.sh, batch_assess.sh, sar_generator.sh, finding_mapper.sh | Compliance checking, batch assessment, SAR generation, finding mapping |
| Authorize | auth_package.sh, poam.sh | Authorization package, remediation tracking |
| Monitor | continuous_monitor.sh, alert_management.sh, incident_tracking.sh, log_monitor_auto.sh, config_drift_detector.sh, access_review.sh, monitoring_scheduler.sh | Continuous monitoring, log analysis, drift detection, access review, alerting, incident tracking, scheduled monitoring |

## Features

- **DoD RMF support** - `--dod` flag on scope, baseline, authorization package, and SSP/SOP/SAP generators; `dod_impact.sh` maps FIPS 199 C/I/A impact to DoD Impact Levels (IL2-IL6)
- **Sentinel RMF Operations dashboard** - Flask GUI with token auth, drag-and-drop uploads, sample data, script result viewer, per-system RMF progress tracking, DoD one-click setup, demo seeding, export packages, and light/dark themes
- **Status & export** - `rmf.sh status` checklist and `rmf.sh export` tar.gz packaging for AO handoff
- Shared library (lib/common.sh) with input validation, prompts, logging, atomic writes
- Consistent argument parsing with --help / -h on all scripts
- Output isolation - all records go under systems/<name>/
- Safe by default - compliance checker and hardener are read-only unless --apply is used
- Input validation - dates, impact levels, priority values, file existence, path traversal rejection in the webapp
- CI pipeline - GitHub Actions runs shellcheck, syntax checks, and the integration suite on every push
- **Automated Monitoring** - Log anomaly detection, config drift detection, access review, scheduled cron jobs
- **Assessment Automation** - Batch control assessment, SAR generation, finding-to-POAM mapping
- **Implementation Automation** - Control hardening, auto-evidence collection, implementation validation

## Contributing

See CONTRIBUTING.md for script conventions and how to submit changes.

## License

MIT License - see LICENSE.
