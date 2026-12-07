# Offline-first Habit & Study Tracker

A Flutter app that works fully offline and syncs to a FastAPI backend when
connectivity returns.

Create habits and study goals, tick them off every day, keep notes, and watch
your streaks and completion rates. Every change is saved on the phone first, so
the app works the same on a plane as on Wi-Fi. When the connection comes back,
the changes sync to the server and to your other devices.

**Flutter · Dart · Drift (SQLite) · Riverpod · FastAPI · SQLAlchemy · Alembic · PostgreSQL**

![Today screen: offline with 2 pending changes, then synced](docs/screenshots/home.jpg)

▶ **[Watch the 65-second demo](docs/demo.mp4)**: a real run on an Android
emulator. It ticks a habit online, turns on airplane mode, adds and ticks a habit
offline ("Offline · 2 pending"), reconnects and syncs, then back-fills yesterday
in the daily log.

| Stats | Daily log with notes |
|---|---|
| ![Stats for 7 and 30 days](docs/screenshots/stats.jpg) | ![Daily log and note dialog](docs/screenshots/daily-log.jpg) |

| New habit | Onboarding and sign-in |
|---|---|
| ![New habit form](docs/screenshots/new-habit.jpg) | ![Onboarding and optional sign-in](docs/screenshots/onboarding.jpg) |

**Tests:** 35 Flutter tests (streaks, sync engine, coordinator, Drift store),
9 backend tests, and an end-to-end smoke test of two simulated devices against a
running server.

```
/app      Flutter (Drift, Riverpod, connectivity_plus)
/backend  FastAPI + SQLAlchemy + Alembic + PostgreSQL
```

## Architecture

```
app/lib
  domain/         pure Dart, no Flutter/Drift/HTTP
    models.dart             Habit, HabitLog, SyncStatus
    stats.dart              streaks + completion rate (pure functions)
    sync/
      sync_ports.dart       interfaces: SyncRemote, SyncLocalStore, SyncCursorStore
      sync_engine.dart      one sync cycle: push, then pull
      sync_coordinator.dart when to sync, retry/backoff, UI state
      conflict_resolution.dart  last-write-wins rule
  data/           Drift DB, repositories, HTTP client, secure storage
  presentation/   screens, widgets, Riverpod providers
```

Every UI read and write goes through Drift. Nothing in the UI waits on the
network; sync is a background concern that only moves rows between Drift and
the server.

## Sync strategy

Each record (habit, log) carries `updated_at` (client clock), `deleted_at`
(soft delete) and, locally, `sync_status` = `synced | pending | conflict`.

**Local writes** set `updated_at = now` and `sync_status = pending`. Deleting a
habit sets `deleted_at` (and soft-deletes its logs) so the deletion can sync.

**A sync cycle** (`SyncEngine.run`):

1. **Push.** Read all `pending` rows, oldest first. Send habits before logs (a
   log references its habit), in chunks of 100. For each acknowledged row, mark
   it `synced` *only if its `updated_at` still equals the pushed value*. An edit
   made while the request was in flight stays `pending` and goes out next time.
2. **Resolve push conflicts.** If the server already has a newer version, it
   returns it; the client applies it with the same last-write-wins rule.
3. **Pull.** `GET /sync?since=<last_synced_at>`, apply the records atomically,
   then (and only then) store the new cursor.

**Last-write-wins** (`resolveLww`, used by both the server and the client):
the larger `updated_at` wins; a tie goes to the server. If a pending local edit
loses and its content differed, the row is stored as `conflict` (it already
matches the server) and counted in the sync report, so an overwritten edit is
never silent.

**Why the pull cursor is server time, not `updated_at`.** If a phone has been
offline for a week and pushes a change with an old `updated_at`, a second device
that synced yesterday would never see it if the cursor were based on
`updated_at`. So the server stamps `server_modified_at` on every accepted write,
`GET /sync` filters on that, and returns the max value as the next cursor.
`updated_at` is used only to decide who wins a conflict.

**Idempotent pushes.** Re-sending a change the server already applied returns
"applied", so a retry after a lost response is safe.

**Duplicate-proof logs.** A log's id is a UUIDv5 of `habit_id + date`, so two
offline devices that log the same habit on the same day produce the same row,
not two.

**Failure handling** (`SyncCoordinator`):

| Event | Behaviour |
|---|---|
| App start, connectivity regained, pull-to-refresh, local write | request a sync (overlapping requests coalesce into one extra run) |
| Network error / 5xx | state = Offline, retry after 2s, 4s, 8s ... capped at 5 min |
| Other error | state = Error, same backoff |
| 401 / no token | state = Local only, no retry until signed in |
| Any failure | local data is untouched; rows stay `pending` |

The AppBar chip shows Synced / Syncing / Offline (with pending count) / Local only.

### Known limits (deliberate, for a v1)
- Last-write-wins is per whole record, not per field. Two devices editing
  different fields of the same habit: the later edit overwrites the other.
- It trusts device clocks for conflict ordering. A badly wrong clock can win
  conflicts it shouldn't (the pull cursor is immune, since it uses server time).
- Sign-out keeps local data. Signing in as a *different* account afterwards
  would upload that data to the new account.
- A rejected record (e.g. a log whose habit the server doesn't know) stays
  `pending` and is retried each cycle; it is reported but not auto-repaired.

## Run the backend

Requires Python 3.11+ and PostgreSQL.

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\python -m pip install -r requirements.txt
copy .env.example .env        # then edit DATABASE_URL and JWT_SECRET
.\.venv\Scripts\python -m alembic upgrade head
.\.venv\Scripts\python -m uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Create the database first, e.g. `createdb habit_tracker` (user/password must match
`DATABASE_URL`). Interactive docs: http://localhost:8000/docs

Tests (use in-memory SQLite, no Postgres needed):

```powershell
.\.venv\Scripts\python -m pytest
```

Endpoints: `POST /auth/register`, `POST /auth/login`, `GET /sync?since=`, `POST /sync`.

## Run the app

Requires the Flutter SDK and an Android emulator (or device).

```powershell
cd app
flutter pub get
dart run build_runner build      # generates Drift code (app_database.g.dart)
flutter run
```

The emulator reaches your computer's backend at `http://10.0.2.2:8000` (the
default). For a physical device or iOS simulator:

```powershell
flutter run --dart-define=API_BASE_URL=http://<your-computer-ip>:8000
```

The app is fully usable without signing in. Open the account icon to register and
start syncing.

Tests:

```powershell
flutter test                          # stats, sync engine, coordinator, Drift store
dart run tool/e2e_smoke.dart http://127.0.0.1:8000   # real client vs a running backend
```

### Try the offline behaviour
1. Sign in, add a habit, confirm the chip says **Synced**.
2. Turn on airplane mode, add habits and tick some off. The chip shows
   **Offline · N pending** and everything keeps working.
3. Turn airplane mode off. The chip goes **Syncing**, then **Synced**.

## Notes
- Debug and profile builds allow cleartext HTTP (`usesCleartextTraffic`, set in
  their own manifests) so the emulator can reach a local server. Release builds
  don't: they need an HTTPS server.
- To try the backend without PostgreSQL, set
  `DATABASE_URL=sqlite:///./demo.db` before `alembic upgrade head`.

## Fixes in this version
- Saving a note in the daily log crashed the screen: the dialog's text
  controller was disposed while the dialog was still closing. The dialog now
  owns its controller.
- Separators showed as `Â·` on the Today and daily-log screens (a file had been
  re-saved with the wrong encoding).
- Release builds no longer allow plain HTTP.
- `flutter analyze` is clean (moved to the `material_ui` package import).

## Author

**Mourad Nourti** — [Portfolio](https://mouradnourti.github.io/Portfolio/) · [LinkedIn](https://www.linkedin.com/in/mourad-nourti-106b57246/)
