# Sentinel RMF Operations (Bash-RMF)

Automate the NIST / DoD **Risk Management Framework (RMF)** with Bash scripts
and a web dashboard. Covers all seven RMF steps — **Prepare, Categorize,
Select, Implement, Assess, Authorize, Monitor** — with first-class DoD Impact
Level (IL2–IL6) support.

Every action writes records under `systems/<name>/`, giving you an audit-ready
paper trail for an Authorizing Official (AO).

| Step | What happens |
|------|--------------|
| **Prepare** | Define the system's scope, boundary, and risk strategy |
| **Categorize** | Classify information by sensitivity (CIA triad); compute DoD Impact Level |
| **Select** | Choose a control baseline and monitoring strategy |
| **Implement** | Track controls, collect evidence, apply hardening |
| **Assess** | Check controls against NIST 800-53, produce a Security Assessment Report |
| **Authorize** | Build the authorization package and manage POA&Ms |
| **Monitor** | Watch for drift, anomalies, incidents; keep controls current |

---

## Quick start (recommended: web dashboard)

The dashboard is built for non-technical users — every form has sample data,
file uploads, and plain-language labels.

**Windows:**
```cmd
cd webapp
run.bat
```

**Linux / Mac:**
```bash
cd webapp
./run.sh
```

The first run creates a virtual environment and installs dependencies
automatically. The server prints an access URL:

```
Open: http://127.0.0.1:5000/?key=<token>
```

Open that URL once — your session stays signed in until the browser closes.
The key changes each restart unless you set `RMF_DASHBOARD_TOKEN`.

### Try it in 2 minutes

1. Open the dashboard and click **Seed Demo System** — it populates a complete
   sample system (`demo-system`) you can click through.
2. Or click **DoD RMF Setup** under Prepare to stand up a new system in one
   step (scope + impact level + baseline).
3. Work down the nav: **Prepare → Categorize → … → Monitor**. Each card runs
   the right script; results appear under **Last run → view output**.
4. Upload evidence files by dragging them onto any form, or use **Upload
   Files** on a system's page.
5. Check **View Documents** on any system to see progress %, the checklist,
   generated documents, uploads, and the audit log. **Export Package**
   downloads a `.tar.gz` of everything for AO handoff.

---

## Command line

All commands run through `./rmf.sh` from the repo root (Linux/Mac; on Windows
use `bash rmf.sh ...` or Git Bash).

```bash
./rmf.sh help          # list every command
./rmf.sh list          # list managed systems
```

### Prepare
```bash
./rmf.sh prepare scope --system myapp                 # prompts for boundary details
./rmf.sh prepare scope --system myapp --dod           # + DoD RMF / Impact Level
./rmf.sh prepare risk-score --system myapp
./rmf.sh prepare risk-strategy --system myapp
./rmf.sh prepare assess-plan --system myapp
```

### Categorize
```bash
./rmf.sh categorize infotype --system myapp --file /path/to/file.txt
./rmf.sh categorize scan --system myapp /path/to/directory
./rmf.sh categorize log-monit --system myapp
./rmf.sh categorize dod-impact --system myapp         # FIPS 199 C/I/A -> DoD IL2-IL6
./rmf.sh categorize batch --system myapp
```

### Select
```bash
./rmf.sh select baseline --system myapp --baseline Moderate --dod
./rmf.sh select contin-monit --system myapp
```

### Implement
```bash
./rmf.sh implement control-status --system myapp --control AC-6 --status implemented
./rmf.sh implement evidence --system myapp --control AC-6 --source /path/to/evidence
sudo ./rmf.sh implement harden --system myapp --control CM-6 --apply   # modifies system!
./rmf.sh implement evidence-auto --system myapp --control AC-6 --type config
./rmf.sh implement validate --system myapp --control AC-6 --fix
```

### Assess
```bash
./rmf.sh assess nist80053 --system myapp              # read-only 800-53 check
./rmf.sh assess batch --system myapp --controls "AC-6,CM-6,SC-28,SI-2"
./rmf.sh assess sar --system myapp --assessor "John Smith"
./rmf.sh assess map-findings --system myapp --findings findings.txt
```

### Authorize
```bash
./rmf.sh authorize package --system myapp --dod
./rmf.sh authorize poam --system myapp --add
./rmf.sh authorize poam --system myapp --list
```

### Monitor
```bash
./rmf.sh monitor continuous --system myapp --check account-review
./rmf.sh monitor log-monitor --system myapp --log-file /var/log/auth.log --alert
./rmf.sh monitor config-drift --system myapp --baseline baseline.txt --alert
./rmf.sh monitor access-review --system myapp --alert
./rmf.sh monitor scheduler --system myapp --install --frequency daily
```

### Status, export, documents
```bash
./rmf.sh status myapp              # progress checklist + stale flag + overdue POA&Ms
./rmf.sh status myapp --json       # machine-readable (also --csv, --poam)
./rmf.sh export myapp              # -> exports/myapp_<timestamp>.tar.gz
./rmf.sh export --all              # every system

./ssp_generator.sh --out myapp_SSP.txt --dod --format docx   # pdf|docx|odt via pandoc
./sop_generator.sh --owner "Security Team" --version 2.0 --out myapp_SOP.txt
./sap_generator.sh --name myapp --out .
```

Every script supports `--help`. Most prompts can be skipped by passing the
flags shown above.

---

## Dashboard configuration

| Variable | Effect |
|----------|--------|
| `RMF_DASHBOARD_TOKEN` | Fixed access key (otherwise random each restart) |
| `RMF_DASHBOARD_AUTH=off` | Disable the access gate entirely |
| `RMF_DASHBOARD_HTTPS=1` | `Secure` cookie flag (when behind HTTPS) |
| `RMF_DASHBOARD_SECRET` | Flask session secret |
| `RMF_SYSTEMS_DIR` | Override where `systems/` lives |

Security built in: CSP/security headers, HttpOnly+SameSite cookies,
rate-limited key attempts (5 per 5 min per IP), **Revoke All** to kill every
session, 50 MB upload cap, and path-traversal rejection. Every run is
appended to `systems/<name>/audit.log`.

---

## Repository structure

```
Bash-RMF/
├── rmf.sh                  # CLI entry point
├── lib/common.sh           # Shared helpers (prompts, validation, logging)
├── rmf/<step>/             # One folder per RMF step + export.sh, status.sh
├── systems/<name>/         # All generated records (gitignored)
├── exports/                # .tar.gz packages (gitignored)
├── tests/                  # run_tests.sh (67 checks) + test_webapp.py (11)
├── webapp/                 # Flask dashboard, samples/, templates/
├── ssp|sop|sap_generator.sh
└── .github/workflows/ci.yml
```

## Testing

```bash
bash tests/run_tests.sh                                        # 67 bash checks
pip install flask pytest && python -m pytest tests/test_webapp.py -v   # 11 webapp tests
```

CI runs shellcheck, `bash -n` on every script, and both suites on every push.

## License

MIT — see LICENSE.
