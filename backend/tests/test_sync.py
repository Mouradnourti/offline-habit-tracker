import uuid

from tests.conftest import register

T0 = "2026-01-01T10:00:00+00:00"
T1 = "2026-01-01T11:00:00+00:00"
T2 = "2026-01-01T12:00:00+00:00"


def habit(id_, name="Read", updated=T0, deleted=None):
    return {"id": str(id_), "name": name, "description": "", "frequency": "daily", "color": 1,
            "created_at": T0, "updated_at": updated, "deleted_at": deleted}


def log(id_, habit_id, updated=T0, completed=True, deleted=None):
    return {"id": str(id_), "habit_id": str(habit_id), "date": "2026-01-01",
            "completed": completed, "note": "", "updated_at": updated, "deleted_at": deleted}


def test_auth_flow(client):
    register(client)
    assert client.post("/auth/register", json={"email": "a@example.com", "password": "password123"}).status_code == 409
    assert client.post("/auth/login", json={"email": "a@example.com", "password": "wrongpass1"}).status_code == 401
    assert client.post("/auth/login", json={"email": "a@example.com", "password": "password123"}).status_code == 200
    assert client.get("/sync").status_code == 401


def test_push_then_pull_roundtrip(client):
    h = register(client)
    hid, lid = uuid.uuid4(), uuid.uuid4()
    r = client.post("/sync", headers=h, json={"habits": [habit(hid)], "logs": [log(lid, hid)]})
    assert r.status_code == 200
    body = r.json()
    assert body["applied_habits"] == [str(hid)] and body["applied_logs"] == [str(lid)]
    pulled = client.get("/sync", headers=h).json()
    assert [x["id"] for x in pulled["habits"]] == [str(hid)]
    assert [x["id"] for x in pulled["logs"]] == [str(lid)]
    # cursor: nothing new after server_time
    again = client.get("/sync", headers=h, params={"since": pulled["server_time"]}).json()
    assert again["habits"] == [] and again["logs"] == []


def test_last_write_wins_newer_overwrites(client):
    h = register(client)
    hid = uuid.uuid4()
    client.post("/sync", headers=h, json={"habits": [habit(hid, "Old", T0)]})
    r = client.post("/sync", headers=h, json={"habits": [habit(hid, "New", T1)]}).json()
    assert r["applied_habits"] == [str(hid)]
    assert client.get("/sync", headers=h).json()["habits"][0]["name"] == "New"


def test_last_write_wins_stale_loses_and_returns_server_version(client):
    h = register(client)
    hid = uuid.uuid4()
    client.post("/sync", headers=h, json={"habits": [habit(hid, "Server", T2)]})
    r = client.post("/sync", headers=h, json={"habits": [habit(hid, "Stale", T1)]}).json()
    assert r["applied_habits"] == []
    assert r["conflicts"]["habits"][0]["name"] == "Server"
    assert client.get("/sync", headers=h).json()["habits"][0]["name"] == "Server"


def test_retry_of_identical_push_is_idempotent(client):
    h = register(client)
    hid = uuid.uuid4()
    payload = {"habits": [habit(hid)]}
    client.post("/sync", headers=h, json=payload)
    r = client.post("/sync", headers=h, json=payload).json()
    assert r["applied_habits"] == [str(hid)] and r["conflicts"]["habits"] == []


def test_soft_delete_syncs_and_is_returned_on_pull(client):
    h = register(client)
    hid = uuid.uuid4()
    client.post("/sync", headers=h, json={"habits": [habit(hid)]})
    client.post("/sync", headers=h, json={"habits": [habit(hid, updated=T1, deleted=T1)]})
    got = client.get("/sync", headers=h).json()["habits"][0]
    assert got["deleted_at"] is not None


def test_pull_cursor_uses_server_time_not_client_clock(client):
    """An offline device pushing an *old* updated_at must still be visible to others."""
    h = register(client)
    first = client.get("/sync", headers=h).json()
    client.post("/sync", headers=h, json={"habits": [habit(uuid.uuid4(), updated="2020-01-01T00:00:00+00:00")]})
    since = first["server_time"]
    assert len(client.get("/sync", headers=h, params={"since": since} if since else None).json()["habits"]) == 1


def test_users_are_isolated(client):
    a, b = register(client, "a@example.com"), register(client, "b@example.com")
    hid = uuid.uuid4()
    client.post("/sync", headers=a, json={"habits": [habit(hid)]})
    assert client.get("/sync", headers=b).json()["habits"] == []
    r = client.post("/sync", headers=b, json={"habits": [habit(hid, "Hijack", T2)]}).json()
    assert r["rejected"] == [str(hid)]
    assert client.get("/sync", headers=a).json()["habits"][0]["name"] == "Read"


def test_log_for_unknown_habit_is_rejected(client):
    h = register(client)
    lid = uuid.uuid4()
    r = client.post("/sync", headers=h, json={"logs": [log(lid, uuid.uuid4())]}).json()
    assert r["rejected"] == [str(lid)] and r["applied_logs"] == []
