import uuid

from app.core.ratelimit import RateLimiter
from tests.conftest import register

PW = "password123"


def signup(client, email="u@x.io"):
    r = client.post("/auth/register", json={"email": email, "password": PW})
    assert r.status_code == 201
    return r.json()


def test_register_returns_access_and_refresh_tokens(client):
    t = signup(client)
    assert t["access_token"] and t["refresh_token"]


def test_refresh_issues_new_pair_and_rejects_wrong_token_types(client):
    t = signup(client)
    r = client.post("/auth/refresh", json={"refresh_token": t["refresh_token"]})
    assert r.status_code == 200
    new = r.json()
    h = {"Authorization": f"Bearer {new['access_token']}"}
    assert client.get("/sync", headers=h).status_code == 200
    # an access token is not a refresh token, and vice versa
    assert client.post("/auth/refresh", json={"refresh_token": t["access_token"]}).status_code == 401
    bad = {"Authorization": f"Bearer {t['refresh_token']}"}
    assert client.get("/sync", headers=bad).status_code == 401
    assert client.post("/auth/refresh", json={"refresh_token": "garbage"}).status_code == 401


def test_password_reset_flow_is_one_time(client):
    signup(client)
    r = client.post("/auth/password-reset/request", json={"email": "u@x.io"})
    assert r.status_code == 202
    token = r.json()["reset_token"]
    ok = client.post("/auth/password-reset/confirm", json={"token": token, "new_password": "newpassword1"})
    assert ok.status_code == 204
    assert client.post("/auth/login", json={"email": "u@x.io", "password": PW}).status_code == 401
    assert client.post("/auth/login", json={"email": "u@x.io", "password": "newpassword1"}).status_code == 200
    again = client.post("/auth/password-reset/confirm", json={"token": token, "new_password": "another-pass1"})
    assert again.status_code == 400  # the old token died with the old password


def test_password_reset_does_not_reveal_unknown_emails(client):
    r = client.post("/auth/password-reset/request", json={"email": "nobody@x.io"})
    assert r.status_code == 202
    assert r.json()["reset_token"] is None


def test_delete_account_removes_everything(client):
    h = register(client, "del@x.io")
    hid = str(uuid.uuid4())
    t0 = "2026-01-01T10:00:00+00:00"
    client.post("/sync", headers=h, json={
        "habits": [{"id": hid, "name": "A", "created_at": t0, "updated_at": t0}],
        "goals": [{"id": str(uuid.uuid4()), "habit_id": hid, "title": "G", "created_at": t0, "updated_at": t0}],
    })
    assert client.post("/auth/delete-account", headers=h, json={"password": "wrong-pass"}).status_code == 403
    assert client.post("/auth/delete-account", headers=h, json={"password": PW}).status_code == 204
    assert client.get("/sync", headers=h).status_code == 401  # user is gone
    assert client.post("/auth/login", json={"email": "del@x.io", "password": PW}).status_code == 401


def test_rate_limiter_sliding_window():
    now = [0.0]
    rl = RateLimiter(clock=lambda: now[0])
    assert all(rl.allow("k", 3) for _ in range(3))
    assert not rl.allow("k", 3)
    assert rl.allow("other", 3)
    now[0] = 61.0
    assert rl.allow("k", 3)


def test_login_endpoint_is_rate_limited(client, monkeypatch):
    from app.core import ratelimit
    from app.core.config import settings

    monkeypatch.setattr(settings, "rate_limit_enabled", True)
    monkeypatch.setattr(settings, "auth_rate_per_minute", 3)
    ratelimit.limiter.reset()
    codes = [client.post("/auth/login", json={"email": "x@x.io", "password": PW}).status_code for _ in range(5)]
    assert codes[:3] == [401, 401, 401]
    assert codes[3:] == [429, 429]
    ratelimit.limiter.reset()
