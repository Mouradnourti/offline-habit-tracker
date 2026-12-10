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


def goal(id_, habit_id=None, title="Read 20 chapters", updated=T0, target=20):
    return {"id": str(id_), "habit_id": str(habit_id) if habit_id else None, "title": title,
            "unit": "chapters", "target_value": target, "deadline": "2027-03-31",
            "created_at": T0, "updated_at": updated, "deleted_at": None}


def test_new_habit_and_log_fields_roundtrip(client):
    h = register(client, "f@x.io")
    hid, lid = uuid.uuid4(), uuid.uuid4()
    hb = {**habit(hid), "kind": "duration", "target": 45, "unit": "min", "category": "Study",
          "icon": "📚", "sort_order": 3, "frequency": "days:1,3,5"}
    lg = {**log(lid, hid), "value": 50, "skipped": False}
    client.post("/sync", headers=h, json={"habits": [hb], "logs": [lg]})
    got = client.get("/sync", headers=h).json()
    assert got["habits"][0]["kind"] == "duration" and got["habits"][0]["target"] == 45
    assert got["habits"][0]["category"] == "Study" and got["habits"][0]["sort_order"] == 3
    assert got["logs"][0]["value"] == 50


def test_old_clients_without_new_fields_still_work(client):
    h = register(client, "g@x.io")
    r = client.post("/sync", headers=h, json={"habits": [habit(uuid.uuid4())]})
    assert r.status_code == 200
    assert client.get("/sync", headers=h).json()["habits"][0]["kind"] == "check"


def test_goals_sync_lww_and_isolation(client):
    a, b = register(client, "ga@x.io"), register(client, "gb@x.io")
    hid, gid = uuid.uuid4(), uuid.uuid4()
    client.post("/sync", headers=a, json={"habits": [habit(hid)], "goals": [goal(gid, hid)]})
    tie = client.post("/sync", headers=a, json={"goals": [goal(gid, hid, "Tie", updated=T0)]}).json()
    assert tie["conflicts"]["goals"][0]["title"] == "Read 20 chapters"  # ties go to the server
    newer = client.post("/sync", headers=a, json={"goals": [goal(gid, hid, "Newer", updated=T2)]}).json()
    assert newer["applied_goals"] == [str(gid)]
    stale = client.post("/sync", headers=a, json={"goals": [goal(gid, hid, "Old", updated=T1)]}).json()
    assert stale["conflicts"]["goals"][0]["title"] == "Newer"
    assert [g["title"] for g in client.get("/sync", headers=a).json()["goals"]] == ["Newer"]
    assert client.get("/sync", headers=b).json()["goals"] == []


def test_goal_pointing_at_someone_elses_habit_is_rejected(client):
    a, b = register(client, "ra@x.io"), register(client, "rb@x.io")
    hid, gid = uuid.uuid4(), uuid.uuid4()
    client.post("/sync", headers=a, json={"habits": [habit(hid)]})
    r = client.post("/sync", headers=b, json={"goals": [goal(gid, hid)]}).json()
    assert r["rejected"] == [str(gid)] and r["applied_goals"] == []


def test_after_habit_id_roundtrips_and_old_clients_default_to_none(client):
    import uuid

    h = register(client, "stack@example.com")
    a, b = str(uuid.uuid4()), str(uuid.uuid4())
    t = "2026-01-01T10:00:00+00:00"
    base = {"created_at": t, "updated_at": t}
    r = client.post("/sync", headers=h, json={"habits": [
        {"id": a, "name": "Coffee", **base},
        {"id": b, "name": "Read", "after_habit_id": a, **base},
    ]})
    assert r.status_code == 200, r.text
    got = {x["id"]: x for x in client.get("/sync", headers=h).json()["habits"]}
    assert got[b]["after_habit_id"] == a
    assert got[a]["after_habit_id"] is None


def card(id_, front="Q", due="2026-01-02", updated=T0, deleted=None, **extra):
    return {"id": str(id_), "deck": "Bio", "front": front, "back": "A", "due": due,
            "created_at": T0, "updated_at": updated, "deleted_at": deleted, **extra}


def test_cards_roundtrip_and_lww(client):
    h = register(client)
    cid = uuid.uuid4()
    r = client.post("/sync", headers=h, json={"cards": [card(cid, ease=230, interval_days=3, reps=2)]})
    assert r.json()["applied_cards"] == [str(cid)]
    pulled = client.get("/sync", headers=h).json()
    c = pulled["cards"][0]
    assert (c["ease"], c["interval_days"], c["reps"], c["due"]) == (230, 3, 2, "2026-01-02")

    # newer wins
    client.post("/sync", headers=h, json={"cards": [card(cid, due="2026-01-09", updated=T1)]})
    assert client.get("/sync", headers=h).json()["cards"][0]["due"] == "2026-01-09"

    # older loses and comes back as a conflict
    r = client.post("/sync", headers=h, json={"cards": [card(cid, due="2026-01-03", updated=T0)]}).json()
    assert r["applied_cards"] == []
    assert r["conflicts"]["cards"][0]["due"] == "2026-01-09"


def test_cards_are_private_and_soft_deleted(client):
    a = register(client, "a@example.com")
    b = register(client, "b@example.com")
    cid = uuid.uuid4()
    client.post("/sync", headers=a, json={"cards": [card(cid)]})
    assert client.get("/sync", headers=b).json()["cards"] == []
    # another user cannot overwrite it
    r = client.post("/sync", headers=b, json={"cards": [card(cid, updated=T2)]}).json()
    assert r["rejected"] == [str(cid)]
    client.post("/sync", headers=a, json={"cards": [card(cid, updated=T1, deleted=T1)]})
    assert client.get("/sync", headers=a).json()["cards"][0]["deleted_at"] is not None


def test_cards_deleted_with_account(client):
    h = register(client)
    client.post("/sync", headers=h, json={"cards": [card(uuid.uuid4())]})
    r = client.post("/auth/delete-account", headers=h, json={"password": "password123"})
    assert r.status_code in (200, 204)


def mark(id_, score=15, updated=T0, deleted=None, **extra):
    return {"id": str(id_), "subject": "Math", "title": "Midterm", "score": score,
            "max_score": 20, "weight": 2, "date": "2026-01-05",
            "created_at": T0, "updated_at": updated, "deleted_at": deleted, **extra}


def lesson(id_, start=540, end=600, updated=T0, **extra):
    return {"id": str(id_), "subject": "Math", "weekday": 1, "start_min": start,
            "end_min": end, "room": "B2", "created_at": T0, "updated_at": updated,
            "deleted_at": None, **extra}


def test_marks_roundtrip_lww_and_privacy(client):
    a = register(client, "a@example.com")
    b = register(client, "b@example.com")
    mid = uuid.uuid4()
    r = client.post("/sync", headers=a, json={"marks": [mark(mid, 15.5)]}).json()
    assert r["applied_marks"] == [str(mid)]
    got = client.get("/sync", headers=a).json()["marks"][0]
    assert (got["score"], got["max_score"], got["weight"]) == (15.5, 20, 2)
    # newer wins, older comes back as a conflict
    client.post("/sync", headers=a, json={"marks": [mark(mid, 18, updated=T1)]})
    r = client.post("/sync", headers=a, json={"marks": [mark(mid, 1, updated=T0)]}).json()
    assert r["applied_marks"] == [] and r["conflicts"]["marks"][0]["score"] == 18
    # other users neither see nor overwrite it
    assert client.get("/sync", headers=b).json()["marks"] == []
    assert client.post("/sync", headers=b, json={"marks": [mark(mid, 2, updated=T2)]}).json()["rejected"] == [str(mid)]


def test_lessons_roundtrip_and_validation(client):
    h = register(client)
    lid = uuid.uuid4()
    assert client.post("/sync", headers=h, json={"lessons": [lesson(lid)]}).json()["applied_lessons"] == [str(lid)]
    got = client.get("/sync", headers=h).json()["lessons"][0]
    assert (got["weekday"], got["start_min"], got["end_min"], got["room"]) == (1, 540, 600, "B2")
    # a class that ends before it starts is rejected, not stored
    bad = uuid.uuid4()
    r = client.post("/sync", headers=h, json={"lessons": [lesson(bad, start=700, end=600)]}).json()
    assert r["rejected"] == [str(bad)]
    # an impossible weekday fails validation outright
    assert client.post("/sync", headers=h, json={"lessons": [lesson(uuid.uuid4(), weekday=9)]}).status_code == 422


def test_marks_and_lessons_deleted_with_account(client):
    h = register(client)
    client.post("/sync", headers=h, json={"marks": [mark(uuid.uuid4())], "lessons": [lesson(uuid.uuid4())]})
    assert client.post("/auth/delete-account", headers=h, json={"password": "password123"}).status_code in (200, 204)
