#!/usr/bin/env python3
# Sentinel RMF Operations - Web Dashboard
import glob
import os
import secrets
import subprocess
from datetime import datetime
from flask import (Flask, render_template, request, redirect, url_for, flash,
                   abort, jsonify, send_from_directory, session)  # type: ignore

app = Flask(__name__)
app.secret_key = os.environ.get('RMF_DASHBOARD_SECRET', 'bash-rmf-secret-key-change-in-production')
app.config['MAX_CONTENT_LENGTH'] = 50 * 1024 * 1024  # 50 MB upload cap
app.config['SESSION_COOKIE_HTTPONLY'] = True
app.config['SESSION_COOKIE_SAMESITE'] = 'Lax'
app.config['SESSION_COOKIE_SECURE'] = os.environ.get('RMF_DASHBOARD_HTTPS', '').lower() in ('1', 'true', 'yes')
app.config['PERMANENT_SESSION_LIFETIME'] = 8 * 3600

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_DIR = os.path.dirname(BASE_DIR)
SYSTEMS_DIR = os.path.join(REPO_DIR, 'systems')
EXPORTS_DIR = os.path.join(REPO_DIR, 'exports')
SCRIPTS_DIR = REPO_DIR

# Access control: a random URL token printed at startup (localhost tool).
#   RMF_DASHBOARD_TOKEN  - reuse a fixed key across restarts
#   RMF_DASHBOARD_AUTH=off - disable the gate entirely
AUTH_DISABLED = os.environ.get('RMF_DASHBOARD_AUTH', '').strip().lower() in ('off', '0', 'false', 'no')
DASHBOARD_TOKEN = os.environ.get('RMF_DASHBOARD_TOKEN') or secrets.token_urlsafe(18)

os.makedirs(SYSTEMS_DIR, exist_ok=True)
os.makedirs(EXPORTS_DIR, exist_ok=True)

# Bumped by /logout-all to invalidate every existing session.
AUTH_EPOCH = 0
# IP -> list of failed-auth timestamps (login form + ?key= attempts).
_login_failures = {}
LOGIN_MAX_FAILURES = 5
LOGIN_WINDOW = 300  # seconds


def _client_ip():
    return request.headers.get('X-Forwarded-For', request.remote_addr or 'unknown').split(',')[0].strip()


def _login_blocked(ip):
    now = datetime.now().timestamp()
    recent = [t for t in _login_failures.get(ip, []) if now - t < LOGIN_WINDOW]
    _login_failures[ip] = recent
    return len(recent) >= LOGIN_MAX_FAILURES


def _login_failed(ip):
    _login_failures.setdefault(ip, []).append(datetime.now().timestamp())


def _login_ok(ip):
    _login_failures.pop(ip, None)


@app.before_request
def require_auth():
    if AUTH_DISABLED or request.endpoint in ('login', 'static', 'logout', 'logout_all'):
        return None
    if session.get('authed') and session.get('auth_epoch') == AUTH_EPOCH:
        return None
    session.pop('authed', None)
    key = request.args.get('key') or ''
    if key:
        ip = _client_ip()
        if _login_blocked(ip):
            return redirect(url_for('login', next=request.path))
        if key == DASHBOARD_TOKEN:
            session['authed'] = True
            session['auth_epoch'] = AUTH_EPOCH
            session.permanent = True
            _login_ok(ip)
            return redirect(request.path)  # strip the key from the URL
        _login_failed(ip)
    return redirect(url_for('login', next=request.path))


@app.after_request
def security_headers(resp):
    resp.headers['Content-Security-Policy'] = (
        "default-src 'self'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; "
        "img-src 'self' data:; connect-src 'self'; frame-ancestors 'none'"
    )
    resp.headers['X-Content-Type-Options'] = 'nosniff'
    resp.headers['X-Frame-Options'] = 'DENY'
    resp.headers['Referrer-Policy'] = 'same-origin'
    return resp


@app.context_processor
def inject_globals():
    return {'last_result': session.get('last_result')}


@app.route('/login', methods=['GET', 'POST'])
def login():
    if request.method == 'POST':
        ip = _client_ip()
        if _login_blocked(ip):
            flash('Too many failed attempts - wait a few minutes and try again', 'error')
            return render_template('login.html')
        if request.form.get('key') == DASHBOARD_TOKEN:
            session['authed'] = True
            session['auth_epoch'] = AUTH_EPOCH
            session.permanent = True
            _login_ok(ip)
            nxt = request.args.get('next') or url_for('index')
            return redirect(nxt)
        _login_failed(ip)
        flash('Invalid access key', 'error')
    return render_template('login.html')


@app.route('/logout')
def logout():
    session.clear()
    return redirect(url_for('login'))


@app.route('/logout-all')
def logout_all():
    """Revoke every authenticated session (e.g. after sharing the machine)."""
    global AUTH_EPOCH
    AUTH_EPOCH += 1
    session.clear()
    flash('All sessions revoked - sign in again with your access key', 'success')
    return redirect(url_for('login'))


def run_script(script_path, args=None, input_text=None):
    cmd = ['bash', script_path]
    if args:
        cmd.extend(args)
    # Send stdin as bytes: text mode translates \n to \r\n on Windows,
    # which leaves stray \r characters in bash `read` values.
    stdin = input_text.encode('utf-8') if input_text is not None else None
    try:
        result = subprocess.run(cmd, input=stdin, capture_output=True, timeout=300, cwd=REPO_DIR)
        return {
            'success': result.returncode == 0,
            'output': result.stdout.decode('utf-8', errors='replace'),
            'error': result.stderr.decode('utf-8', errors='replace'),
            'returncode': result.returncode,
        }
    except subprocess.TimeoutExpired:
        return {'success': False, 'output': '', 'error': 'timeout', 'returncode': 124}
    except Exception as e:
        return {'success': False, 'output': '', 'error': str(e), 'returncode': 1}


def _last_activity(path):
    """Newest file mtime under path, as epoch seconds (0 if none)."""
    newest = 0
    for root, _dirs, files in os.walk(path):
        for fn in files:
            try:
                newest = max(newest, os.path.getmtime(os.path.join(root, fn)))
            except OSError:
                pass
    return newest


def list_systems():
    if not os.path.isdir(SYSTEMS_DIR):
        return []
    systems = []
    for entry in sorted(os.listdir(SYSTEMS_DIR)):
        path = os.path.join(SYSTEMS_DIR, entry)
        if os.path.isdir(path):
            docs = [f for f in os.listdir(path) if f.endswith('.txt') and f != 'evidence']
            latest = _last_activity(path)
            systems.append({
                'name': entry, 'path': path, 'doc_count': len(docs),
                'documents': sorted(docs),
                'last_activity': datetime.fromtimestamp(latest).strftime('%Y-%m-%d %H:%M') if latest else '',
                'stale_days': int((datetime.now().timestamp() - latest) // 86400) if latest else None,
            })
    return systems


def _has_file(root, rel):
    return os.path.isfile(os.path.join(root, rel))


def _has_glob(root, pattern):
    return bool(glob.glob(os.path.join(root, pattern)))


def _dir_has_files(root, rel):
    d = os.path.join(root, rel)
    return os.path.isdir(d) and any(os.path.isfile(os.path.join(d, f)) for f in os.listdir(d))


# RMF step checklist shown on the system page. Each item is (label, check).
RMF_STEP_CHECKS = [
    ('Prepare', 'step-prepare', [
        ('System scope', lambda r: _has_file(r, 'scope.txt')),
        ('Risk score', lambda r: _has_file(r, 'risk_score.txt')),
        ('Risk strategy', lambda r: _has_file(r, 'risk_strategy.txt')),
        ('Assessment plan', lambda r: _has_file(r, 'risk_assessment_plan.txt')),
    ]),
    ('Categorize', 'step-categorize', [
        ('Info type classification', lambda r: _has_glob(r, 'infotype_*.txt') or _has_file(r, 'infotype.txt')),
        ('Auto type scan', lambda r: _has_file(r, 'autotype_scan.txt') or _has_file(r, 'autotypescan.txt')),
        ('DoD impact level', lambda r: _has_file(r, 'dod_impact.txt')),
        ('Log monitoring check', lambda r: _has_file(r, 'log_monitoring.txt') or _has_file(r, 'log_monit.txt')),
    ]),
    ('Select', 'step-select', [
        ('Control baseline', lambda r: _has_glob(r, 'control_baseline_*.txt')),
        ('Continuous monitoring strategy', lambda r: _has_file(r, 'continuous_monitoring.txt')),
    ]),
    ('Implement', 'step-implement', [
        ('Control status records', lambda r: _has_file(r, 'control_implementation.txt')),
        ('Evidence log', lambda r: _has_file(r, 'evidence_log.txt')),
        ('Evidence files', lambda r: _dir_has_files(r, 'evidence')),
    ]),
    ('Assess', 'step-assess', [
        ('Batch findings', lambda r: _has_glob(r, 'assess/*findings*.txt') or _has_glob(r, 'assess/*.txt')),
        ('Compliance check', lambda r: _has_file(r, 'compliance_check.txt')),
        ('Security Assessment Report', lambda r: _has_file(r, 'security_assessment_report.txt')),
        ('POA&M mapping', lambda r: _has_file(r, 'authorize/poam.txt') or _has_file(r, 'poam.txt')),
    ]),
    ('Authorize', 'step-authorize', [
        ('Authorization package', lambda r: _has_file(r, 'authorization_package.txt')),
        ('POA&M', lambda r: _has_file(r, 'poam.txt') or _has_file(r, 'authorize/poam.txt')),
    ]),
    ('Monitor', 'step-monitor', [
        ('Monitoring logs', lambda r: _has_glob(r, 'monitoring/*.txt') or _has_glob(r, 'monitor/*.txt')),
        ('Alerts log', lambda r: _has_file(r, 'alerts/alerts_log.txt')),
        ('Incidents log', lambda r: _has_file(r, 'incidents/incidents_log.txt')),
    ]),
    ('Generate', 'step-generate', [
        ('System Security Plan', lambda r: _has_file(r, 'System_Security_Plan.txt') or _has_glob(r, '*Security_Plan*.txt')),
        ('Security Operations Plan', lambda r: _has_file(r, 'SOP_Plan.txt')),
    ]),
]


def system_progress(system_path):
    """Evaluate the RMF checklist for a system directory."""
    steps = []
    total = done = 0
    for name, badge, items in RMF_STEP_CHECKS:
        checks = [{'label': label, 'done': bool(check(system_path))} for label, check in items]
        step_done = sum(1 for c in checks if c["done"])
        done += step_done
        total += len(checks)
        steps.append({'name': name, 'badge': badge, 'checks': checks,
                      'done': step_done, 'total': len(checks)})
    pct = round(100 * done / total) if total else 0
    return {'steps': steps, 'done': done, 'total': total, 'pct': pct}


def form_value(name, default=''):
    return (request.form.get(name, default) or '').strip()


def lines(*values):
    """Build stdin text for scripts that prompt interactively."""
    return '\n'.join(values) + '\n'


def audit_log(script, args, ok, label):
    """Append a record of every script run to systems/<name>/audit.log so the
    system's history survives restarts and is visible to an AO."""
    system = ''
    a = args or []
    for i, v in enumerate(a):
        if v == '--system' and i + 1 < len(a):
            system = a[i + 1]
        elif v.startswith('--system='):
            system = v.split('=', 1)[1]
    if not system:
        return
    sdir = os.path.join(SYSTEMS_DIR, os.path.basename(system))
    try:
        os.makedirs(sdir, exist_ok=True)
        with open(os.path.join(sdir, 'audit.log'), 'a', encoding='utf-8') as f:
            f.write(f"{datetime.now():%Y-%m-%d %H:%M:%S} | {'OK' if ok else 'FAIL'} | "
                    f"{os.path.basename(script)} {' '.join(a)} | {label}\n")
    except OSError:
        pass


def handle(script, args=None, input_text=None, ok_msg='Done'):
    """Run a script and flash the outcome. The result is kept in the session
    so the /result page can show the script's output."""
    result = run_script(script, args=args, input_text=input_text)
    audit_log(script, args, result['success'], ok_msg)
    session['last_result'] = {
        'ok': result['success'],
        'label': ok_msg,
        'script': os.path.basename(script),
        'output': (result['output'] or '')[-8000:],
        'error': (result['error'] or '')[-4000:],
        'when': datetime.now().strftime('%Y-%m-%d %H:%M:%S'),
    }
    if result['success']:
        flash(f'{ok_msg}', 'success')
    else:
        detail = (result['error'] or result['output'] or 'unknown error').strip()
        flash(f'Error: {detail}', 'error')
    return result


def bad_path(*values):
    """True if any path-like value contains a parent-directory traversal."""
    return any('..' in v for v in values if v)


def run_multi(steps, ok_msg='Done'):
    """Run several (script, args, input_text) steps; keep the combined output
    as the last result. Returns True if every step succeeded."""
    combined_out, combined_err, all_ok = [], [], True
    first_args = None
    for script, args, input_text in steps:
        r = run_script(script, args=args, input_text=input_text)
        all_ok = all_ok and r['success']
        if first_args is None:
            first_args = args
        combined_out.append(f"$ bash {os.path.basename(script)} {' '.join(args or [])}\n{r['output']}")
        if r['error']:
            combined_err.append(r['error'])
    session['last_result'] = {
        'ok': all_ok,
        'label': ok_msg,
        'script': f'{len(steps)} steps',
        'output': '\n'.join(combined_out)[-8000:],
        'error': '\n'.join(combined_err)[-4000:],
        'when': datetime.now().strftime('%Y-%m-%d %H:%M:%S'),
    }
    audit_log(steps[-1][0] if steps else '', first_args, all_ok, ok_msg)
    if all_ok:
        flash(ok_msg, 'success')
    else:
        flash(f'Some steps failed - see result details', 'error')
    return all_ok


def save_file(upload, system):
    """Save an uploaded file under systems/<system>/uploads/ and return its
    repo-relative path (usable by the bash scripts)."""
    system = os.path.basename(system)
    if not system:
        return ''
    safe_name = os.path.basename(upload.filename).replace(' ', '_') or 'upload.bin'
    up_dir = os.path.join(SYSTEMS_DIR, system, 'uploads')
    os.makedirs(up_dir, exist_ok=True)
    dest = os.path.join(up_dir, safe_name)
    base, ext = os.path.splitext(safe_name)
    i = 1
    while os.path.exists(dest):
        dest = os.path.join(up_dir, f'{base}_{i}{ext}')
        i += 1
    upload.save(dest)
    return os.path.relpath(dest, REPO_DIR).replace(os.sep, '/')


def save_upload(system, field_name='file'):
    """Save request.files[field_name] if present; return path or ''."""
    upload = request.files.get(field_name)
    if upload and upload.filename:
        return save_file(upload, system)
    return ''


# Ordered form field names matching the interactive prompts in
# ssp_generator.sh / sop_generator.sh / sap_generator.sh.
SSP_FIELDS = [
    'system_overview', 'sspurpose', 'scope_boundaries', 'architecture',
    'components', 'connectivity', 'categorization', 'access_controls',
    'identification_auth', 'auditing', 'incident_response', 'physical_security',
    'config_management', 'encryption', 'network_security', 'acceptable_use',
    'password_policy', 'incident_response_plan', 'data_handling',
    'risk_methodology', 'risks_mitigations', 'contingency',
    'monitoring_procedures', 'assessments_audits', 'training_programs',
    'awareness_campaigns', 'doc_maintenance', 'record_keeping',
    'supporting_docs',
]

SOP_FIELDS = [
    'title', 'overview', 'purpose', 'scope', 'prereqs', 'tools', 'access',
    'procedures', 'roles', 'outcomes', 'validation', 'approval', 'review_freq',
    'approval_auth', 'approval_date', 'next_review', 'sop_status',
    'sop_version', 'sop_owner', 'verification', 'v_freq', 'v_auth', 'v_date',
    'cm_proc', 'cm_freq', 'cm_auth', 'cm_date', 'cm_status', 'cm_ver',
    'cm_owner', 'cm_notes', 'rev_details', 'rev_dates', 'rev_notes', 'team',
    'team_roles', 'refs', 'rel_docs', 'links', 'appendices', 'add_notes',
    'handover_proc', 'handover_freq', 'handover_auth', 'handover_date',
    'handover_status', 'handover_ver', 'handover_owner', 'handover_notes',
    'definitions', 'acronyms', 'abbreviations', 'glossary', 'stakeholders',
    'stakeholder_roles', 'responsibilities', 'contact',
]

INFO_TYPE_CHOICES = {'Public': '1', 'Internal': '2', 'Confidential': '3'}
LEVEL_CHOICES = {'Low': '1', 'Medium': '2', 'High': '3'}

# Sample form values keyed by URL path (no leading slash). The dashboard's
# "Sample Data" button fetches these from /api/sample/<path> and fills the
# matching form fields. File fields point at bundled files in webapp/samples/.
SAMPLES = {
    'prepare/scope': {
        'system': 'web-app-prod',
        'description': 'Public-facing web application providing CUI workflows to authorized users.',
        'boundary': 'DMZ 10.1.0.0/24; application tier 10.2.1.0/24; database VLAN 10.3.0.0/24',
        'components': 'Nginx web servers, PostgreSQL database, RHEL 9 application servers',
        'environment': 'Production (AWS GovCloud)',
        'dod': True, 'dod_il': 'IL4',
    },
    'prepare/risk-score': {'system': 'web-app-prod', 'vuln': '7', 'asset': '8', 'threat': '6'},
    'prepare/risk-strategy': {
        'system': 'web-app-prod', 'tolerance': 'Moderate',
        'acceptance': 'Accept risks scoring Low or Moderate after mitigation; High risks require AO approval.',
        'communication': 'Weekly risk review board; monthly POA&M report to the ISSO.',
    },
    'prepare/assess-plan': {
        'system': 'web-app-prod',
        'objectives': 'Validate implementation of all selected NIST 800-53 controls and identify gaps.',
        'scope': 'Authorization boundary defined in the system scope; includes web, app, and data tiers.',
        'methodology': 'NIST 800-53A assessment procedures; automated scans plus manual control review.',
        'resources': 'ISSO, lead assessor, system owner, approximately 40 staff hours.',
    },
    'prepare/generate': {'system': 'web-app-prod'},
    'categorize/infotype': {
        'system': 'web-app-prod', 'file_path': 'webapp/samples/sample_document.txt',
        'info_type': 'Confidential', 'sensitivity': 'High',
    },
    'categorize/scan': {'system': 'web-app-prod', 'scan_path': 'webapp/samples/scan_target'},
    'categorize/log-monit': {'system': 'web-app-prod'},
    'categorize/dod-impact': {
        'system': 'web-app-prod',
        'confidentiality': 'Moderate', 'integrity': 'High', 'availability': 'Moderate',
    },
    'categorize/generate': {'system': 'web-app-prod'},
    'select/baseline': {'system': 'web-app-prod', 'baseline': 'Moderate', 'dod': True},
    'select/contin-monit': {
        'system': 'web-app-prod', 'frequency': 'weekly',
        'tools': 'Wazuh, Nessus, OpenSCAP',
        'notification': 'Email to soc-team@example.mil',
    },
    'select/generate': {'system': 'web-app-prod'},
    'implement/control-status': {
        'system': 'web-app-prod', 'control_id': 'AC-6', 'status': 'implemented',
        'evidence_path': 'webapp/samples/sample_document.txt',
        'notes': 'Privileged access reviews completed quarterly.',
    },
    'implement/evidence': {
        'system': 'web-app-prod', 'control_id': 'AC-6',
        'source_path': 'webapp/samples/sample_document.txt',
        'description': 'Access control policy and review records',
    },
    'implement/evidence-auto': {'system': 'web-app-prod', 'control_id': 'AC-6', 'evidence_type': 'config'},
    'implement/harden': {'system': 'web-app-prod', 'control_id': 'AC-6', 'dry_run': True},
    'implement/validate': {'system': 'web-app-prod', 'control_id': 'AC-6'},
    'implement/generate': {'system': 'web-app-prod'},
    'assess/nist80053': {},
    'assess/batch': {
        'system': 'web-app-prod', 'controls': 'AC-6,AU-2,CM-6,SC-7,SI-2',
        'severity': 'moderate', 'out_file': 'assessment_findings.txt',
    },
    'assess/sar': {
        'system': 'web-app-prod', 'assessor': 'Jane Assessor',
        'assessment_date': '2025-06-15', 'out_file': 'security_assessment_report.txt',
    },
    'assess/map-findings': {
        'system': 'web-app-prod', 'findings_file': 'webapp/samples/sample_findings.txt',
        'priority': 'high',
    },
    'assess/generate': {'system': 'web-app-prod'},
    'authorize/package': {
        'system': 'web-app-prod', 'ao_name': 'Jane AO', 'decision': 'Authorize',
        'auth_date': '2025-07-01', 'conditions': 'None', 'next_review': '2026-07-01',
        'dod': True, 'dod_il': 'IL4',
    },
    'authorize/poam': {
        'system': 'web-app-prod', 'action': 'add', 'control_id': 'SI-2', 'priority': 'High',
        'description': '14 security patches pending deployment on the web tier.',
        'remediation': 'Deploy patches in the next maintenance window and verify with a rescan.',
        'milestone': '2025-09-30', 'responsible': 'SysAdmin Team',
    },
    'authorize/generate': {'system': 'web-app-prod'},
    'monitor/continuous': {'system': 'web-app-prod', 'control_id': 'AC-6', 'check_type': 'account-review'},
    'monitor/alerts': {
        'system': 'web-app-prod', 'action': 'add',
        'title': 'Suspicious SSH brute force', 'severity': 'High',
        'description': '37 failed SSH logins from 203.0.113.99 within 10 minutes.',
        'source': 'web-prod-01',
    },
    'monitor/incidents': {
        'system': 'web-app-prod', 'action': 'add',
        'title': 'Brute force attempt blocked', 'severity': 'Medium',
        'description': 'External IP attempted SSH brute force; blocked at the perimeter firewall.',
        'detect_method': 'Log monitor alert',
    },
    'monitor/log-monitor': {
        'system': 'web-app-prod', 'log_file': 'webapp/samples/sample_auth.log',
        'hours': '720', 'pattern': 'Failed password', 'alert': True,
    },
    'monitor/config-drift': {
        'system': 'web-app-prod',
        'baseline_file': 'webapp/samples/sample_config_baseline.txt',
        'check_file': 'webapp/samples/sample_config_current.txt', 'alert': True,
    },
    'monitor/access-review': {'system': 'web-app-prod', 'stale_days': '90', 'alert': True},
    'monitor/scheduler': {'system': 'web-app-prod', 'action': 'list', 'frequency': 'weekly'},
    'monitor/generate': {'system': 'web-app-prod'},
    'generate/full': {'system': 'web-app-prod', 'output_dir': 'systems/web-app-prod/rmf_package'},
    'generate/sap': {
        'name': 'Q3 Security Assessment',
        'scope': 'Network, applications, databases',
        'objectives': 'Identify vulnerabilities, validate security controls',
        'team': 'Alice, Bob, Charlie',
        'start_date': '2025-07-01', 'end_date': '2025-09-30',
        'out_file': 'systems/web-app-prod',
    },
}

# Narrative sample values for the SSP generator fields.
_SSP_SAMPLE = {
    'system_overview': 'web-app-prod is a public-facing web application that provides CUI workflows to authorized personnel.',
    'sspurpose': 'This System Security Plan documents the security controls implemented for web-app-prod in accordance with NIST SP 800-53.',
    'scope_boundaries': 'The authorization boundary includes the DMZ web tier, application servers, and the database VLAN. Remote access is via VPN with CAC/PIV authentication.',
    'architecture': 'Three-tier architecture: Nginx load balancers in the DMZ, RHEL 9 application servers, and a PostgreSQL database cluster in an isolated VLAN.',
    'components': 'Nginx 1.24, RHEL 9.4, PostgreSQL 16, Wazuh HIDS, CrowdStrike EDR.',
    'connectivity': 'Inbound HTTPS only via the perimeter firewall. Database tier has no direct internet access. All inter-tier traffic is encrypted.',
    'categorization': 'FIPS 199: Confidentiality Moderate, Integrity Moderate, Availability Moderate. DoD Impact Level: IL4.',
    'access_controls': 'Role-based access control enforced via the application IdP. Privileged access requires approval and is logged. Sessions time out after 15 minutes.',
    'identification_auth': 'Users authenticate with PIV/CAC or MFA (TOTP). Service accounts use certificate-based authentication. Passwords meet NIST 800-63B requirements.',
    'auditing': 'Authentication events, privileged commands, and data access are logged to Wazuh and retained for 90 days. Logs are forwarded to the SIEM.',
    'incident_response': 'Security incidents are reported to the SOC within 1 hour. The IR plan is exercised annually.',
    'physical_security': 'Hosted in an AWS GovCloud facility with FedRAMP High authorization, 24/7 guards, and biometric access.',
    'config_management': 'Baseline configurations are maintained in Git and deployed via Ansible. Quarterly drift reviews are performed.',
    'encryption': 'AES-256 at rest, TLS 1.2+ in transit. Database encryption keys managed in AWS KMS.',
    'network_security': 'Perimeter firewall denies all inbound except 443. Network segmentation between DMZ, app, and data tiers. IDS/IPS enabled.',
    'acceptable_use': 'Users must follow the acceptable use policy. No CUI on personal devices. Privileged actions require justification.',
    'password_policy': 'Minimum 14 characters, MFA required, 90-day max age for privileged accounts, lockout after 5 failures.',
    'incident_response_plan': 'The IR plan covers detection, containment, eradication, recovery, and lessons learned. Annual tabletop exercises are conducted.',
    'data_handling': 'CUI is encrypted at rest and in transit. Data classification labels are enforced by DLP. Disposal follows NIST 800-88.',
    'risk_methodology': 'Risk is assessed using the NIST 800-30 methodology: likelihood x impact, scored on a 1-10 scale per factor.',
    'risks_mitigations': 'Top risks: unpatched vulnerabilities (mitigated by monthly patching), credential compromise (mitigated by MFA), insider threat (mitigated by UEBA monitoring).',
    'contingency': 'RTO 4 hours, RPO 1 hour. Backups are encrypted and tested monthly. Failover to a secondary AZ is automated.',
    'monitoring_procedures': 'Continuous monitoring includes weekly vulnerability scans, daily log reviews, monthly access reviews, and quarterly control assessments.',
    'assessments_audits': 'Annual 3PAO assessment plus continuous internal assessments. POA&M tracks all findings to remediation.',
    'training_programs': 'All users complete annual security awareness training. Privileged users receive role-based training quarterly.',
    'awareness_campaigns': 'Monthly security newsletters, phishing simulations quarterly, and new-hire security onboarding.',
    'doc_maintenance': 'This SSP is reviewed at least annually and after any significant change. The ISSO maintains version control.',
    'record_keeping': 'Security records are retained per NIST 800-53 AU-11: logs 90 days, assessments 3 years, authorizations until superseded.',
    'supporting_docs': 'ISSP, IR plan, contingency plan, training records, and prior authorization packages are maintained by the ISSO.',
}
SAMPLES['generate/ssp'] = dict(_SSP_SAMPLE, out_file='systems/web-app-prod/System_Security_Plan.txt')

# Narrative + metadata sample values for the SOP generator fields.
_SOP_SAMPLE = {
    'title': 'Security Operations Plan — web-app-prod',
    'overview': 'This SOP defines the day-to-day security operations performed on web-app-prod by the security operations team.',
    'purpose': 'Ensure the confidentiality, integrity, and availability of the system through standardized operational procedures.',
    'scope': 'Covers monitoring, patching, access reviews, incident handling, and log management for web-app-prod.',
    'prereqs': 'Wazuh console access, Nessus credentials, change approval for production actions.',
    'tools': 'Wazuh SIEM, Nessus, Ansible, AWS console, Jira for tracking.',
    'access': 'Operators require SOC Tier 2 clearance and system-specific access grants.',
    'procedures': '1. Review SIEM alerts daily. 2. Patch critical CVEs within 7 days. 3. Run weekly account reviews. 4. Document all actions in the ops log.',
    'roles': 'SOC Analyst performs daily checks; ISSO approves exceptions; SysAdmin executes changes.',
    'outcomes': 'Timely detection and response to security events; verified patch compliance; clean access reviews.',
    'validation': 'Monthly sampling of completed procedures by the ISSO; quarterly drill exercises.',
    'approval': 'Approved by the Authorizing Official',
    'review_freq': 'Quarterly',
    'approval_auth': 'AO / ISSO',
    'approval_date': '2025-06-01',
    'next_review': '2025-09-01',
    'sop_status': 'Approved',
    'sop_version': '1.0',
    'sop_owner': 'Security Operations Team',
    'verification': 'ISSO',
    'v_freq': 'Quarterly',
    'v_auth': 'ISSO',
    'v_date': '2025-06-01',
    'cm_proc': 'Baseline changes require a change ticket, peer review, and CAB approval.',
    'cm_freq': 'Continuous',
    'cm_auth': 'Change Advisory Board',
    'cm_date': '2025-06-01',
    'cm_status': 'Active',
    'cm_ver': '1.0',
    'cm_owner': 'SysAdmin Team',
    'cm_notes': 'All production changes are logged in the CMDB.',
    'rev_details': 'Initial release covering daily operations and incident handling.',
    'rev_dates': '2025-06-01',
    'rev_notes': 'First version aligned with the initial ATO.',
    'team': 'SOC Team Alpha',
    'team_roles': 'Lead: Maria Chen; Analysts: Dev Patel, Sam Ortiz; ISSO: Jane AO',
    'refs': 'NIST SP 800-53, NIST SP 800-137, DISA CC SRG',
    'rel_docs': 'ISSP, IR Plan, Contingency Plan, SSP',
    'links': 'https://wiki.example.mil/webapp-prod-sop',
    'appendices': 'Appendix A: alert severity matrix. Appendix B: escalation contacts.',
    'add_notes': 'This SOP is reviewed quarterly and after any security incident.',
    'handover_proc': 'Outgoing operator briefs incoming operator; access reviewed and re-certified.',
    'handover_freq': 'On personnel change',
    'handover_auth': 'ISSO',
    'handover_date': '2025-06-01',
    'handover_status': 'Active',
    'handover_ver': '1.0',
    'handover_owner': 'Security Operations Team',
    'handover_notes': 'Handover checklist maintained in the ops wiki.',
    'definitions': 'CUI: Controlled Unclassified Information. ATO: Authority to Operate. ISSO: Information System Security Officer.',
    'acronyms': 'ATO, CUI, ISSO, SIEM, SOC',
    'abbreviations': 'SOC, SIEM, CAB, CMDB',
    'glossary': 'See Definitions section.',
    'stakeholders': 'System Owner, ISSO, SOC Team, Authorizing Official',
    'stakeholder_roles': 'System Owner: accountable executive. ISSO: security oversight. SOC: daily operations.',
    'responsibilities': 'System Owner approves resourcing; ISSO monitors compliance; SOC executes procedures.',
    'contact': 'soc-team@example.mil; ISSO: iss o@example.mil',
}
SAMPLES['generate/sop'] = dict(_SOP_SAMPLE, out_file='systems/web-app-prod/SOP_Plan.txt',
                              owner='Security Operations Team', version='1.0')

# --- Core routes ---
@app.route('/')
def index():
    return render_template('index.html', systems=list_systems())


@app.route('/api/sample/<path:key>')
def api_sample(key):
    """Return sample form values for the "Sample Data" button."""
    data = SAMPLES.get(key.strip('/'))
    if data is None:
        abort(404)
    return jsonify(data)


@app.route('/result')
def result_page():
    lr = session.get('last_result')
    if not lr:
        return redirect(url_for('index'))
    return render_template('last_result.html', result=lr)


@app.route('/upload', methods=['GET', 'POST'])
def upload():
    if request.method == 'POST':
        system = form_value('system')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('upload'))
        saved = []
        for f in request.files.getlist('files'):
            if f and f.filename:
                saved.append(save_file(f, system))
        if saved:
            flash(f'{len(saved)} file(s) uploaded to "{system}"', 'success')
        else:
            flash('No files selected', 'error')
        return redirect(url_for('system_detail', system_name=os.path.basename(system)))
    return render_template('form_upload.html', systems=list_systems())


@app.route('/systems/<system_name>/download/<path:filename>')
def download_upload(system_name, filename):
    system_name = os.path.basename(system_name)
    safe = os.path.basename(filename)
    up_dir = os.path.join(SYSTEMS_DIR, system_name, 'uploads')
    if not os.path.isfile(os.path.join(up_dir, safe)):
        abort(404)
    return send_from_directory(up_dir, safe, as_attachment=True)


@app.route('/systems/<system_name>/delete-upload/<path:filename>', methods=['POST'])
def delete_upload(system_name, filename):
    system_name = os.path.basename(system_name)
    safe = os.path.basename(filename)
    path = os.path.join(SYSTEMS_DIR, system_name, 'uploads', safe)
    if os.path.isfile(path):
        os.remove(path)
        flash(f'Uploaded file "{safe}" deleted', 'success')
    else:
        flash('File not found', 'error')
    return redirect(url_for('system_detail', system_name=system_name))


@app.route('/systems/<system_name>')
def system_detail(system_name):
    documents = []
    uploads = []
    system_name = os.path.basename(system_name)
    system_path = os.path.join(SYSTEMS_DIR, system_name)
    if os.path.isdir(system_path):
        for f in sorted(os.listdir(system_path)):
            fp = os.path.join(system_path, f)
            if f.endswith('.txt') and os.path.isfile(fp):
                st = os.stat(fp)
                documents.append({
                    'name': f,
                    'size': st.st_size,
                    'modified': datetime.fromtimestamp(st.st_mtime).strftime('%Y-%m-%d %H:%M'),
                })
        up_dir = os.path.join(system_path, 'uploads')
        if os.path.isdir(up_dir):
            for f in sorted(os.listdir(up_dir)):
                fp = os.path.join(up_dir, f)
                if os.path.isfile(fp):
                    st = os.stat(fp)
                    uploads.append({
                        'name': f,
                        'size': st.st_size,
                        'modified': datetime.fromtimestamp(st.st_mtime).strftime('%Y-%m-%d %H:%M'),
                    })
    progress = system_progress(system_path) if os.path.isdir(system_path) else None
    audit_lines = []
    audit_path = os.path.join(system_path, 'audit.log')
    if os.path.isfile(audit_path):
        try:
            with open(audit_path, encoding='utf-8', errors='replace') as f:
                audit_lines = f.read().splitlines()[-50:]
        except OSError:
            pass
    last_activity = _last_activity(system_path) if os.path.isdir(system_path) else 0
    return render_template('system_detail.html', system_name=system_name,
                           documents=documents, uploads=uploads, progress=progress,
                           audit_lines=audit_lines,
                           last_activity=datetime.fromtimestamp(last_activity).strftime('%Y-%m-%d %H:%M') if last_activity else '')


@app.route('/systems/<system_name>/view/<doc_name>')
def view_document(system_name, doc_name):
    system_name = os.path.basename(system_name)
    doc_name = os.path.basename(doc_name)
    path = os.path.join(SYSTEMS_DIR, system_name, doc_name)
    if not os.path.isfile(path):
        abort(404)
    with open(path, 'r', errors='replace') as f:
        content = f.read()
    return render_template('view_document.html', system_name=system_name,
                           doc_name=doc_name, content=content)


@app.route('/systems/<system_name>/delete/<doc_name>', methods=['POST'])
def delete_document(system_name, doc_name):
    system_name = os.path.basename(system_name)
    doc_name = os.path.basename(doc_name)
    path = os.path.join(SYSTEMS_DIR, system_name, doc_name)
    if os.path.isfile(path):
        os.remove(path)
        flash(f'Document "{doc_name}" deleted', 'success')
    else:
        flash('Document not found', 'error')
    return redirect(url_for('system_detail', system_name=system_name))


# --- Prepare routes ---
@app.route('/prepare')
def prepare():
    return render_template('prepare.html')


@app.route('/prepare/scope', methods=['GET', 'POST'])
def prepare_scope():
    if request.method == 'POST':
        system = form_value('system')
        dod = form_value('dod') == 'on'
        il = form_value('dod_il', 'IL4')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('prepare_scope'))
        answers = [form_value('description'), form_value('boundary'),
                   form_value('components'), form_value('environment')]
        args = ['--system', system]
        if dod:
            args.append('--dod')
            answers.append(il)
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'prepare', 'scope.sh'),
               args=args, input_text=lines(*answers),
               ok_msg=f'Scope recorded for "{system}"')
        return redirect(url_for('prepare_scope'))
    return render_template('form_scope.html')


@app.route('/prepare/risk-score', methods=['GET', 'POST'])
def prepare_risk_score():
    if request.method == 'POST':
        system = form_value('system')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('prepare_risk_score'))
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'prepare', 'risk_score.sh'),
               args=['--system', system, '--vuln', form_value('vuln'),
                     '--asset', form_value('asset'), '--threat', form_value('threat')],
               ok_msg=f'Risk score calculated for "{system}"')
        return redirect(url_for('prepare_risk_score'))
    return render_template('form_risk_score.html')


@app.route('/prepare/risk-strategy', methods=['GET', 'POST'])
def prepare_risk_strategy():
    if request.method == 'POST':
        system = form_value('system')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('prepare_risk_strategy'))
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'prepare', 'risk_man_strategy.sh'),
               args=['--system', system],
               input_text=lines(form_value('tolerance'), form_value('acceptance'),
                                form_value('communication')),
               ok_msg=f'Risk strategy recorded for "{system}"')
        return redirect(url_for('prepare_risk_strategy'))
    return render_template('form_risk_strategy.html')


@app.route('/prepare/assess-plan', methods=['GET', 'POST'])
def prepare_assess_plan():
    if request.method == 'POST':
        system = form_value('system')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('prepare_assess_plan'))
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'prepare', 'risk_assess_plan.sh'),
               args=['--system', system],
               input_text=lines(form_value('objectives'), form_value('scope'),
                                form_value('methodology'), form_value('resources')),
               ok_msg=f'Assessment plan recorded for "{system}"')
        return redirect(url_for('prepare_assess_plan'))
    return render_template('form_assess_plan.html')


@app.route('/prepare/generate', methods=['GET', 'POST'])
def prepare_generate():
    if request.method == 'POST':
        system = form_value('system')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('prepare_generate'))
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'prepare', 'generate.sh'),
               args=['--system', system],
               ok_msg=f'Prepare documents generated for "{system}"')
        return redirect(url_for('prepare_generate'))
    return render_template('form_prepare_generate.html')


# --- Categorize routes ---
@app.route('/categorize')
def categorize():
    return render_template('categorize.html')


@app.route('/categorize/infotype', methods=['GET', 'POST'])
def categorize_infotype():
    if request.method == 'POST':
        system = form_value('system')
        file_path = save_upload(system, 'upload_file') or form_value('file_path')
        if not system or not file_path:
            flash('System and file path are required', 'error')
            return redirect(url_for('categorize_infotype'))
        if bad_path(file_path):
            flash('File path cannot contain ".."', 'error')
            return redirect(url_for('categorize_infotype'))
        type_choice = INFO_TYPE_CHOICES.get(form_value('info_type'), '2')
        level_choice = LEVEL_CHOICES.get(form_value('sensitivity'), '2')
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'categorize', 'infotype.sh'),
               args=['--system', system, '--file', file_path],
               input_text=lines(type_choice, level_choice),
               ok_msg=f'File classified for "{system}"')
        return redirect(url_for('categorize_infotype'))
    return render_template('form_infotype.html')


@app.route('/categorize/scan', methods=['GET', 'POST'])
def categorize_scan():
    if request.method == 'POST':
        system = form_value('system')
        scan_path = save_upload(system, 'upload_file') or form_value('scan_path')
        if not system or not scan_path:
            flash('System and scan path are required', 'error')
            return redirect(url_for('categorize_scan'))
        if bad_path(scan_path):
            flash('Scan path cannot contain ".."', 'error')
            return redirect(url_for('categorize_scan'))
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'categorize', 'autotypescan.sh'),
               args=['--system', system, scan_path],
               ok_msg=f'Scan completed for "{system}"')
        return redirect(url_for('categorize_scan'))
    return render_template('form_scan.html')


@app.route('/categorize/log-monit', methods=['GET', 'POST'])
def categorize_log_monit():
    if request.method == 'POST':
        system = form_value('system')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('categorize_log_monit'))
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'categorize', 'log_monit.sh'),
               args=['--system', system],
               ok_msg=f'Log monitoring checked for "{system}"')
        return redirect(url_for('categorize_log_monit'))
    return render_template('form_categorize_log_monit.html')


@app.route('/categorize/dod-impact', methods=['GET', 'POST'])
def categorize_dod_impact():
    if request.method == 'POST':
        system = form_value('system')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('categorize_dod_impact'))
        result = handle(
            os.path.join(SCRIPTS_DIR, 'rmf', 'categorize', 'dod_impact.sh'),
            args=['--system', system],
            input_text=lines(form_value('confidentiality'), form_value('integrity'),
                             form_value('availability')),
            ok_msg=f'DoD impact level assessed for "{system}"')
        return redirect(url_for('categorize_dod_impact'))
    return render_template('form_categorize_dod_impact.html')


@app.route('/categorize/generate', methods=['GET', 'POST'])
def categorize_generate():
    if request.method == 'POST':
        system = form_value('system')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('categorize_generate'))
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'categorize', 'generate.sh'),
               args=['--system', system],
               ok_msg=f'Categorize documents generated for "{system}"')
        return redirect(url_for('categorize_generate'))
    return render_template('form_categorize_generate.html')


# --- Select routes ---
@app.route('/select')
def select():
    return render_template('select.html')


@app.route('/select/baseline', methods=['GET', 'POST'])
def select_baseline():
    if request.method == 'POST':
        system = form_value('system')
        baseline = form_value('baseline')
        if not system or not baseline:
            flash('System and baseline are required', 'error')
            return redirect(url_for('select_baseline'))
        args = ['--system', system, '--baseline', baseline]
        if form_value('dod') == 'on':
            args.append('--dod')
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'select', 'control_base.sh'),
               args=args,
               ok_msg=f'{baseline} baseline generated for "{system}"')
        return redirect(url_for('select_baseline'))
    return render_template('form_baseline.html')


@app.route('/select/contin-monit', methods=['GET', 'POST'])
def select_contin_monit():
    if request.method == 'POST':
        system = form_value('system')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('select_contin_monit'))
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'select', 'contin_monit.sh'),
               args=['--system', system],
               input_text=lines(form_value('frequency'), form_value('tools'),
                                form_value('notification')),
               ok_msg=f'Continuous monitoring strategy recorded for "{system}"')
        return redirect(url_for('select_contin_monit'))
    return render_template('form_contin_monit.html')


@app.route('/select/generate', methods=['GET', 'POST'])
def select_generate():
    if request.method == 'POST':
        system = form_value('system')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('select_generate'))
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'select', 'generate.sh'),
               args=['--system', system],
               ok_msg=f'Select documents generated for "{system}"')
        return redirect(url_for('select_generate'))
    return render_template('form_select_generate.html')


# --- Implement routes ---
@app.route('/implement')
def implement():
    return render_template('implement.html')


@app.route('/implement/control-status', methods=['GET', 'POST'])
def implement_control_status():
    if request.method == 'POST':
        system = form_value('system')
        control_id = form_value('control_id')
        status = form_value('status')
        if not system or not control_id or not status:
            flash('System, control ID, and status are required', 'error')
            return redirect(url_for('implement_control_status'))
        args = ['--system', system, '--control', control_id, '--status', status]
        evidence_path = save_upload(system, 'upload_evidence') or form_value('evidence_path')
        if bad_path(evidence_path):
            flash('Evidence path cannot contain ".."', 'error')
            return redirect(url_for('implement_control_status'))
        if evidence_path:
            args += ['--evidence', evidence_path]
        if form_value('notes'):
            args += ['--notes', form_value('notes')]
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'implement', 'control_implementation.sh'),
               args=args,
               ok_msg=f'Control {control_id} status updated for "{system}"')
        return redirect(url_for('implement_control_status'))
    return render_template('form_control_status.html')


@app.route('/implement/evidence', methods=['GET', 'POST'])
def implement_evidence():
    if request.method == 'POST':
        system = form_value('system')
        control_id = form_value('control_id')
        source = save_upload(system, 'upload_file') or form_value('source_path')
        if not system or not control_id or not source:
            flash('System, control ID, and evidence source are required', 'error')
            return redirect(url_for('implement_evidence'))
        if bad_path(source):
            flash('Evidence path cannot contain ".."', 'error')
            return redirect(url_for('implement_evidence'))
        args = ['--system', system, '--control', control_id, '--source', source]
        if form_value('description'):
            args += ['--description', form_value('description')]
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'implement', 'evidence_collection.sh'),
               args=args,
               ok_msg=f'Evidence collected for {control_id}')
        return redirect(url_for('implement_evidence'))
    return render_template('form_evidence.html')


@app.route('/implement/evidence-auto', methods=['GET', 'POST'])
def implement_evidence_auto():
    if request.method == 'POST':
        system = form_value('system')
        control_id = form_value('control_id')
        if not system or not control_id:
            flash('System and control ID are required', 'error')
            return redirect(url_for('implement_evidence_auto'))
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'implement', 'evidence_auto_collect.sh'),
               args=['--system', system, '--control', control_id,
                     '--type', form_value('evidence_type') or 'config'],
               ok_msg=f'Auto evidence collected for {control_id}')
        return redirect(url_for('implement_evidence_auto'))
    return render_template('form_evidence_auto.html')


@app.route('/implement/harden', methods=['GET', 'POST'])
def implement_harden():
    if request.method == 'POST':
        system = form_value('system')
        control_id = form_value('control_id')
        if not system or not control_id:
            flash('System and control ID are required', 'error')
            return redirect(url_for('implement_harden'))
        args = ['--system', system, '--control', control_id]
        if form_value('apply') == 'on':
            args.append('--apply')
        elif form_value('dry_run') == 'on':
            args.append('--dry-run')
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'implement', 'control_hardener.sh'),
               args=args,
               ok_msg=f'Control {control_id} hardening run for "{system}"')
        return redirect(url_for('implement_harden'))
    return render_template('form_control_hardener.html')


@app.route('/implement/validate', methods=['GET', 'POST'])
def implement_validate():
    if request.method == 'POST':
        system = form_value('system')
        control_id = form_value('control_id')
        if not system or not control_id:
            flash('System and control ID are required', 'error')
            return redirect(url_for('implement_validate'))
        args = ['--system', system, '--control', control_id]
        if form_value('fix') == 'on':
            args.append('--fix')
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'implement', 'implementation_validator.sh'),
               args=args,
               ok_msg=f'Control {control_id} validated for "{system}"')
        return redirect(url_for('implement_validate'))
    return render_template('form_implementation_validator.html')


@app.route('/implement/generate', methods=['GET', 'POST'])
def implement_generate():
    if request.method == 'POST':
        system = form_value('system')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('implement_generate'))
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'implement', 'generate.sh'),
               args=['--system', system],
               ok_msg=f'Implement documents generated for "{system}"')
        return redirect(url_for('implement_generate'))
    return render_template('form_implement_generate.html')


# --- Assess routes ---
@app.route('/assess')
def assess():
    return render_template('assess.html')


@app.route('/assess/nist80053', methods=['GET', 'POST'])
def assess_nist80053():
    if request.method == 'POST':
        args = ['--apply'] if form_value('apply') == 'on' else []
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'assess', 'checker_script.sh'),
               args=args, ok_msg='NIST 800-53 compliance check completed')
        return redirect(url_for('assess_nist80053'))
    return render_template('form_nist80053.html')


@app.route('/assess/batch', methods=['GET', 'POST'])
def assess_batch():
    if request.method == 'POST':
        system = form_value('system')
        controls = form_value('controls')
        if not system or not controls:
            flash('System and control list are required', 'error')
            return redirect(url_for('assess_batch'))
        if bad_path(form_value('out_file')):
            flash('Output path cannot contain ".."', 'error')
            return redirect(url_for('assess_batch'))
        args = ['--system', system, '--controls', controls]
        if form_value('severity'):
            args += ['--severity', form_value('severity')]
        if form_value('out_file'):
            args += ['--out', form_value('out_file')]
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'assess', 'batch_assess.sh'),
               args=args,
               ok_msg=f'Batch assessment completed for "{system}"')
        return redirect(url_for('assess_batch'))
    return render_template('form_batch_assess.html')


@app.route('/assess/sar', methods=['GET', 'POST'])
def assess_sar():
    if request.method == 'POST':
        system = form_value('system')
        assessor = form_value('assessor')
        if not system or not assessor:
            flash('System and assessor name are required', 'error')
            return redirect(url_for('assess_sar'))
        if bad_path(form_value('out_file')):
            flash('Output path cannot contain ".."', 'error')
            return redirect(url_for('assess_sar'))
        args = ['--system', system, '--assessor', assessor]
        if form_value('assessment_date'):
            args += ['--assessment-date', form_value('assessment_date')]
        if form_value('out_file'):
            args += ['--out', form_value('out_file')]
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'assess', 'sar_generator.sh'),
               args=args,
               ok_msg=f'Security Assessment Report generated for "{system}"')
        return redirect(url_for('assess_sar'))
    return render_template('form_sar.html')


@app.route('/assess/map-findings', methods=['GET', 'POST'])
def assess_map_findings():
    if request.method == 'POST':
        system = form_value('system')
        findings = save_upload(system, 'upload_file') or form_value('findings_file')
        if not system or not findings:
            flash('System and findings file are required', 'error')
            return redirect(url_for('assess_map_findings'))
        if bad_path(findings):
            flash('Findings path cannot contain ".."', 'error')
            return redirect(url_for('assess_map_findings'))
        args = ['--system', system, '--findings', findings]
        if form_value('priority'):
            args += ['--priority', form_value('priority')]
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'assess', 'finding_mapper.sh'),
               args=args,
               ok_msg=f'Findings mapped to POA&M for "{system}"')
        return redirect(url_for('assess_map_findings'))
    return render_template('form_finding_mapper.html')


@app.route('/assess/generate', methods=['GET', 'POST'])
def assess_generate():
    if request.method == 'POST':
        system = form_value('system')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('assess_generate'))
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'assess', 'generate.sh'),
               args=['--system', system],
               ok_msg=f'Assess documents generated for "{system}"')
        return redirect(url_for('assess_generate'))
    return render_template('form_assess_generate.html')


# --- Authorize routes ---
@app.route('/authorize')
def authorize():
    return render_template('authorize.html')


@app.route('/authorize/package', methods=['GET', 'POST'])
def authorize_package():
    if request.method == 'POST':
        system = form_value('system')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('authorize_package'))
        dod = form_value('dod') == 'on'
        answers = [form_value('ao_name'), form_value('decision'),
                   form_value('auth_date'), form_value('conditions'),
                   form_value('next_review')]
        args = ['--system', system]
        if dod:
            args.append('--dod')
            answers.append(form_value('dod_il', 'IL4'))
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'authorize', 'auth_package.sh'),
               args=args, input_text=lines(*answers),
               ok_msg=f'Authorization package created for "{system}"')
        return redirect(url_for('authorize_package'))
    return render_template('form_auth_package.html')


@app.route('/authorize/poam', methods=['GET', 'POST'])
def authorize_poam():
    if request.method == 'POST':
        system = form_value('system')
        action = form_value('action', 'add')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('authorize_poam'))
        if action == 'list':
            handle(os.path.join(SCRIPTS_DIR, 'rmf', 'authorize', 'poam.sh'),
                   args=['--system', system, '--list'],
                   ok_msg=f'POA&M entries for "{system}"')
        else:
            handle(os.path.join(SCRIPTS_DIR, 'rmf', 'authorize', 'poam.sh'),
                   args=['--system', system, '--add'],
                   input_text=lines(form_value('control_id'), form_value('description'),
                                    form_value('remediation'), form_value('milestone'),
                                    form_value('responsible'), form_value('priority')),
                   ok_msg=f'POA&M entry added for "{system}"')
        return redirect(url_for('authorize_poam'))
    return render_template('form_poam.html')


@app.route('/authorize/generate', methods=['GET', 'POST'])
def authorize_generate():
    if request.method == 'POST':
        system = form_value('system')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('authorize_generate'))
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'authorize', 'generate.sh'),
               args=['--system', system],
               ok_msg=f'Authorize documents generated for "{system}"')
        return redirect(url_for('authorize_generate'))
    return render_template('form_authorize_generate.html')


# --- Monitor routes ---
@app.route('/monitor')
def monitor():
    return render_template('monitor.html', systems=list_systems())


@app.route('/monitor/continuous', methods=['GET', 'POST'])
def monitor_continuous():
    if request.method == 'POST':
        system = form_value('system')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('monitor_continuous'))
        args = ['--system', system]
        if form_value('control_id'):
            args += ['--control', form_value('control_id')]
        if form_value('check_type'):
            args += ['--check', form_value('check_type')]
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'monitor', 'continuous_monitor.sh'),
               args=args,
               ok_msg=f'Continuous monitoring check run for "{system}"')
        return redirect(url_for('monitor_continuous'))
    return render_template('form_continuous_monitor.html', systems=list_systems())


@app.route('/monitor/alerts', methods=['GET', 'POST'])
def monitor_alerts():
    if request.method == 'POST':
        system = form_value('system')
        action = form_value('action', 'list')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('monitor_alerts'))
        script = os.path.join(SCRIPTS_DIR, 'rmf', 'monitor', 'alert_management.sh')
        if action == 'add':
            handle(script, args=['--system', system, '--add'],
                   input_text=lines(form_value('title'), form_value('description'),
                                    form_value('severity'), form_value('source')),
                   ok_msg=f'Alert added for "{system}"')
        elif action == 'resolve':
            alert_id = form_value('alert_id')
            if not alert_id:
                flash('Alert ID is required to resolve', 'error')
                return redirect(url_for('monitor_alerts'))
            handle(script, args=['--system', system, '--resolve', alert_id],
                   ok_msg=f'Alert {alert_id} resolved')
        else:
            handle(script, args=['--system', system, '--list'],
                   ok_msg=f'Alerts for "{system}"')
        return redirect(url_for('monitor_alerts'))
    return render_template('form_alerts.html', systems=list_systems())


@app.route('/monitor/incidents', methods=['GET', 'POST'])
def monitor_incidents():
    if request.method == 'POST':
        system = form_value('system')
        action = form_value('action', 'list')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('monitor_incidents'))
        script = os.path.join(SCRIPTS_DIR, 'rmf', 'monitor', 'incident_tracking.sh')
        if action == 'add':
            handle(script, args=['--system', system, '--add'],
                   input_text=lines(form_value('title'), form_value('description'),
                                    form_value('severity'), form_value('detect_method')),
                   ok_msg=f'Incident added for "{system}"')
        elif action == 'update':
            incident_id = form_value('incident_id')
            if not incident_id:
                flash('Incident ID is required to update', 'error')
                return redirect(url_for('monitor_incidents'))
            handle(script, args=['--system', system, '--update', incident_id],
                   input_text=lines(form_value('new_status', 'Resolved')),
                   ok_msg=f'Incident {incident_id} updated')
        else:
            handle(script, args=['--system', system, '--list'],
                   ok_msg=f'Incidents for "{system}"')
        return redirect(url_for('monitor_incidents'))
    return render_template('form_incidents.html', systems=list_systems())


@app.route('/monitor/log-monitor', methods=['GET', 'POST'])
def monitor_log_monitor():
    if request.method == 'POST':
        system = form_value('system')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('monitor_log_monitor'))
        args = ['--system', system]
        log_file = save_upload(system, 'upload_log') or form_value('log_file')
        for field, flag in (('pattern', '--pattern'), ('hours', '--hours')):
            if form_value(field):
                args += [flag, form_value(field)]
        if bad_path(log_file):
            flash('Log file path cannot contain ".."', 'error')
            return redirect(url_for('monitor_log_monitor'))
        if log_file:
            args += ['--log-file', log_file]
        if form_value('alert') == 'on':
            args.append('--alert')
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'monitor', 'log_monitor_auto.sh'),
               args=args,
               ok_msg=f'Log monitor run for "{system}"')
        return redirect(url_for('monitor_log_monitor'))
    return render_template('form_log_monitor_auto.html', systems=list_systems())


@app.route('/monitor/config-drift', methods=['GET', 'POST'])
def monitor_config_drift():
    if request.method == 'POST':
        system = form_value('system')
        baseline = save_upload(system, 'upload_baseline') or form_value('baseline_file')
        if not system or not baseline:
            flash('System and baseline file are required', 'error')
            return redirect(url_for('monitor_config_drift'))
        args = ['--system', system, '--baseline', baseline]
        check_file = save_upload(system, 'upload_check') or form_value('check_file')
        if bad_path(baseline, check_file):
            flash('Config paths cannot contain ".."', 'error')
            return redirect(url_for('monitor_config_drift'))
        if check_file:
            args += ['--check', check_file]
        if form_value('alert') == 'on':
            args.append('--alert')
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'monitor', 'config_drift_detector.sh'),
               args=args,
               ok_msg=f'Config drift check run for "{system}"')
        return redirect(url_for('monitor_config_drift'))
    return render_template('form_config_drift.html', systems=list_systems())


@app.route('/monitor/access-review', methods=['GET', 'POST'])
def monitor_access_review():
    if request.method == 'POST':
        system = form_value('system')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('monitor_access_review'))
        args = ['--system', system]
        if form_value('stale_days'):
            args += ['--stale-days', form_value('stale_days')]
        if form_value('alert') == 'on':
            args.append('--alert')
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'monitor', 'access_review.sh'),
               args=args,
               ok_msg=f'Access review run for "{system}"')
        return redirect(url_for('monitor_access_review'))
    return render_template('form_access_review.html', systems=list_systems())


@app.route('/monitor/scheduler', methods=['GET', 'POST'])
def monitor_scheduler():
    if request.method == 'POST':
        system = form_value('system')
        action = form_value('action', 'list')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('monitor_scheduler'))
        args = ['--system', system]
        if action in ('install', 'remove', 'list'):
            args.append(f'--{action}')
        else:
            args.append('--list')
        if form_value('frequency'):
            args += ['--frequency', form_value('frequency')]
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'monitor', 'monitoring_scheduler.sh'),
               args=args,
               ok_msg=f'Monitoring scheduler "{action}" for "{system}"')
        return redirect(url_for('monitor_scheduler'))
    return render_template('form_monitoring_scheduler.html', systems=list_systems())


@app.route('/monitor/generate', methods=['GET', 'POST'])
def monitor_generate():
    if request.method == 'POST':
        system = form_value('system')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('monitor_generate'))
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'monitor', 'generate.sh'),
               args=['--system', system],
               ok_msg=f'Monitor documents generated for "{system}"')
        return redirect(url_for('monitor_generate'))
    return render_template('form_monitor_generate.html', systems=list_systems())


# --- Generate routes (SSP / SOP / SAP / full package) ---
@app.route('/generate')
def generate():
    return render_template('generate.html')


@app.route('/generate/full', methods=['GET', 'POST'])
def generate_full():
    if request.method == 'POST':
        system = form_value('system')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('generate_full'))
        args = ['--system', system]
        if form_value('output_dir'):
            if bad_path(form_value('output_dir')):
                flash('Output directory cannot contain ".."', 'error')
                return redirect(url_for('generate_full'))
            args += ['--output', form_value('output_dir')]
        handle(os.path.join(SCRIPTS_DIR, 'rmf', 'generate', 'full.sh'),
               args=args,
               ok_msg=f'Full RMF package generated for "{system}"')
        return redirect(url_for('generate_full'))
    return render_template('form_full_rmf.html')


@app.route('/generate/ssp', methods=['GET', 'POST'])
def generate_ssp():
    if request.method == 'POST':
        out_file = form_value('out_file') or 'System_Security_Plan.txt'
        if bad_path(out_file):
            flash('Output path cannot contain ".."', 'error')
            return redirect(url_for('generate_ssp'))
        answers = [form_value(name) for name in SSP_FIELDS]
        handle(os.path.join(SCRIPTS_DIR, 'ssp_generator.sh'),
               args=['--out', out_file],
               input_text=lines(*answers),
               ok_msg=f'System Security Plan written to {out_file}')
        return redirect(url_for('generate_ssp'))
    return render_template('form_ssp.html')


@app.route('/generate/sop', methods=['GET', 'POST'])
def generate_sop():
    if request.method == 'POST':
        out_file = form_value('out_file') or 'SOP_Plan.txt'
        if bad_path(out_file):
            flash('Output path cannot contain ".."', 'error')
            return redirect(url_for('generate_sop'))
        args = ['--out', out_file]
        if form_value('owner'):
            args += ['--owner', form_value('owner')]
        if form_value('version'):
            args += ['--version', form_value('version')]
        answers = [form_value(name) for name in SOP_FIELDS]
        handle(os.path.join(SCRIPTS_DIR, 'sop_generator.sh'),
               args=args, input_text=lines(*answers),
               ok_msg=f'Security Operations Plan written to {out_file}')
        return redirect(url_for('generate_sop'))
    return render_template('form_sop.html')


@app.route('/generate/sap', methods=['GET', 'POST'])
def generate_sap():
    if request.method == 'POST':
        out_dir = form_value('out_file') or '.'
        if bad_path(out_dir):
            flash('Output directory cannot contain ".."', 'error')
            return redirect(url_for('generate_sap'))
        answers = [form_value('name'), form_value('scope'), form_value('objectives'),
                   form_value('team'), form_value('start_date'), form_value('end_date')]
        handle(os.path.join(SCRIPTS_DIR, 'sap_generator.sh'),
               args=['--out', out_dir], input_text=lines(*answers),
               ok_msg='Security Assessment Plan generated')
        return redirect(url_for('generate_sap'))
    return render_template('form_sap.html')


# --- DoD setup preset ---
IL_IMPACT = {'IL2': 'Low', 'IL4': 'Moderate', 'IL5': 'High'}


@app.route('/prepare/dod-setup', methods=['GET', 'POST'])
def prepare_dod_setup():
    """One-click DoD RMF onboarding: scope + DoD impact + control baseline."""
    if request.method == 'POST':
        system = form_value('system')
        il = form_value('dod_il', 'IL4')
        if not system:
            flash('System name is required', 'error')
            return redirect(url_for('prepare_dod_setup'))
        impact = IL_IMPACT.get(il, 'Moderate')
        scope_script = os.path.join(SCRIPTS_DIR, 'rmf', 'prepare', 'scope.sh')
        impact_script = os.path.join(SCRIPTS_DIR, 'rmf', 'categorize', 'dod_impact.sh')
        baseline_script = os.path.join(SCRIPTS_DIR, 'rmf', 'select', 'control_base.sh')
        run_multi([
            (scope_script, ['--system', system, '--dod'],
             lines(SAMPLES['prepare/scope']['description'],
                   SAMPLES['prepare/scope']['boundary'],
                   SAMPLES['prepare/scope']['components'],
                   SAMPLES['prepare/scope']['environment'], il)),
            (impact_script, ['--system', system],
             lines(impact, impact, impact)),
            (baseline_script, ['--system', system, '--baseline', 'Moderate', '--dod'], None),
        ], ok_msg=f'DoD RMF setup complete for "{system}" ({il})')
        return redirect(url_for('system_detail', system_name=os.path.basename(system)))
    return render_template('form_dod_setup.html')


# --- Demo seed ---
@app.route('/demo/seed', methods=['POST'])
def demo_seed():
    """Populate a demo system with sample RMF records end-to-end."""
    system = form_value('system') or 'demo-system'
    sample_doc = os.path.join('webapp', 'samples', 'sample_document.txt').replace(os.sep, '/')
    findings = os.path.join('webapp', 'samples', 'sample_findings.txt').replace(os.sep, '/')
    s = SAMPLES
    steps = [
        (os.path.join(SCRIPTS_DIR, 'rmf', 'prepare', 'scope.sh'),
         ['--system', system, '--dod'],
         lines(s['prepare/scope']['description'], s['prepare/scope']['boundary'],
               s['prepare/scope']['components'], s['prepare/scope']['environment'], 'IL4')),
        (os.path.join(SCRIPTS_DIR, 'rmf', 'categorize', 'dod_impact.sh'),
         ['--system', system], lines('Moderate', 'High', 'Moderate')),
        (os.path.join(SCRIPTS_DIR, 'rmf', 'select', 'control_base.sh'),
         ['--system', system, '--baseline', 'Moderate', '--dod'], None),
        (os.path.join(SCRIPTS_DIR, 'rmf', 'implement', 'control_implementation.sh'),
         ['--system', system, '--control', 'AC-6', '--status', 'implemented',
          '--evidence', sample_doc, '--notes', 'Privileged access reviews completed quarterly.'], None),
        (os.path.join(SCRIPTS_DIR, 'rmf', 'implement', 'control_implementation.sh'),
         ['--system', system, '--control', 'SC-7', '--status', 'in-progress',
          '--notes', 'Boundary protection rules being validated.'], None),
        (os.path.join(SCRIPTS_DIR, 'rmf', 'implement', 'control_implementation.sh'),
         ['--system', system, '--control', 'SI-2', '--status', 'planned'], None),
        (os.path.join(SCRIPTS_DIR, 'rmf', 'implement', 'evidence_collection.sh'),
         ['--system', system, '--control', 'AC-6', '--source', sample_doc,
          '--description', 'Access control policy and review records'], None),
        (os.path.join(SCRIPTS_DIR, 'rmf', 'assess', 'finding_mapper.sh'),
         ['--system', system, '--findings', findings, '--priority', 'high'], None),
        (os.path.join(SCRIPTS_DIR, 'rmf', 'authorize', 'auth_package.sh'),
         ['--system', system, '--dod'],
         lines(s['authorize/package']['ao_name'], s['authorize/package']['decision'],
               s['authorize/package']['auth_date'], s['authorize/package']['conditions'],
               s['authorize/package']['next_review'], 'IL4')),
    ]
    run_multi(steps, ok_msg=f'Demo system "{system}" seeded with sample RMF records')
    return redirect(url_for('system_detail', system_name=os.path.basename(system)))


# --- Export ---
@app.route('/systems/<system_name>/export', methods=['POST'])
def export_system(system_name):
    system_name = os.path.basename(system_name)
    result = run_script(os.path.join(SCRIPTS_DIR, 'rmf', 'export.sh'),
                        args=['--system', system_name])
    if result['success']:
        archives = sorted(glob.glob(os.path.join(EXPORTS_DIR, f'{system_name}_*.tar.gz')),
                          key=os.path.getmtime)
        if archives:
            session['last_result'] = {
                'ok': True, 'label': f'Exported "{system_name}"',
                'script': 'export.sh', 'output': result['output'][-8000:],
                'error': '', 'when': datetime.now().strftime('%Y-%m-%d %H:%M:%S'),
            }
            flash(f'Package exported for "{system_name}" - downloading now', 'success')
            return send_from_directory(EXPORTS_DIR, os.path.basename(archives[-1]),
                                       as_attachment=True)
    detail = (result['error'] or result['output'] or 'export failed').strip()
    flash(f'Export failed: {detail}', 'error')
    return redirect(url_for('system_detail', system_name=system_name))


if __name__ == '__main__':
    if AUTH_DISABLED:
        print('Auth disabled (RMF_DASHBOARD_AUTH=off)')
    else:
        print('\n  Sentinel RMF Operations')
        print(f'  Open: http://127.0.0.1:5000/?key={DASHBOARD_TOKEN}')
        print('  Set RMF_DASHBOARD_TOKEN for a fixed key,')
        print('  or RMF_DASHBOARD_AUTH=off to disable the gate.\n')
    app.run(host='127.0.0.1', port=5000, debug=False)
