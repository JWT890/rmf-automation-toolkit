"""Webapp smoke tests: auth gate, token flow, rate limiting, core routes,
and one real script POST end-to-end (writes into a throwaway system)."""
import os
import sys

os.environ['RMF_DASHBOARD_TOKEN'] = 'test-token-123'
os.environ.pop('RMF_DASHBOARD_AUTH', None)

sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'webapp'))
os.environ['RMF_ROOT'] = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))

import app as webapp  # noqa: E402

import pytest  # noqa: E402


@pytest.fixture(autouse=True)
def _clean_rate_limit():
    webapp._login_failures.clear()
    yield
    webapp._login_failures.clear()


client = webapp.app.test_client()


def test_unauthenticated_redirects_to_login():
    resp = client.get('/')
    assert resp.status_code == 302
    assert '/login' in resp.headers['Location']


def test_bad_key_rejected():
    resp = client.get('/?key=wrong-key')
    assert resp.status_code == 302
    assert '/login' in resp.headers['Location']


def test_token_key_authenticates():
    resp = client.get('/?key=test-token-123')
    assert resp.status_code == 302
    assert resp.headers['Location'].endswith('/')
    # session cookie now set - follow-up request works
    assert client.get('/').status_code == 200


def test_login_form_wrong_key():
    c = webapp.app.test_client()
    resp = c.post('/login', data={'key': 'nope'})
    assert resp.status_code == 200
    assert b'Invalid access key' in resp.data


def test_login_form_good_key():
    c = webapp.app.test_client()
    resp = c.post('/login', data={'key': 'test-token-123'})
    assert resp.status_code == 302
    assert c.get('/').status_code == 200


def test_login_rate_limit():
    c = webapp.app.test_client()
    for _ in range(webapp.LOGIN_MAX_FAILURES):
        c.post('/login', data={'key': 'bad'})
    resp = c.post('/login', data={'key': 'test-token-123'})
    # even the correct key is refused while the IP is throttled
    assert b'Too many failed attempts' in resp.data


def test_security_headers_present():
    c = webapp.app.test_client()
    c.post('/login', data={'key': 'test-token-123'})
    resp = c.get('/')
    assert resp.headers['Content-Security-Policy']
    assert resp.headers['X-Frame-Options'] == 'DENY'
    assert resp.headers['X-Content-Type-Options'] == 'nosniff'


def test_logout_all_revokes_sessions():
    c = webapp.app.test_client()
    c.post('/login', data={'key': 'test-token-123'})
    assert c.get('/').status_code == 200
    c.get('/logout-all')
    assert c.get('/') .status_code == 302  # back to login


def test_index_and_step_pages():
    c = webapp.app.test_client()
    c.post('/login', data={'key': 'test-token-123'})
    for path in ['/', '/prepare', '/categorize', '/select', '/implement',
                 '/assess', '/authorize', '/monitor', '/generate', '/upload']:
        resp = c.get(path)
        assert resp.status_code == 200, path


def test_scope_post_creates_system_and_audit():
    c = webapp.app.test_client()
    c.post('/login', data={'key': 'test-token-123'})
    name = 'pytest-sys'
    # clean slate
    import shutil
    shutil.rmtree(os.path.join(webapp.SYSTEMS_DIR, name), ignore_errors=True)
    resp = c.post('/prepare/scope', data={
        'system': name,
        'description': 'pytest test system',
        'boundary': 'test boundary',
        'components': 'test components',
        'environment': 'test',
    }, follow_redirects=False)
    assert resp.status_code == 302
    sdir = os.path.join(webapp.SYSTEMS_DIR, name)
    assert os.path.isfile(os.path.join(sdir, 'scope.txt'))
    assert os.path.isfile(os.path.join(sdir, 'audit.log'))
    # system detail + export routes render
    assert c.get(f'/systems/{name}').status_code == 200


def test_path_traversal_rejected():
    c = webapp.app.test_client()
    c.post('/login', data={'key': 'test-token-123'})
    resp = c.post('/prepare/scope', data={
        'system': '../evil',
        'description': 'x', 'boundary': 'x', 'components': 'x', 'environment': 'x',
    })
    assert resp.status_code in (302, 400)
    assert not os.path.exists(os.path.join(webapp.REPO_DIR, 'evil'))
