# Offline-first Habit & Study Tracker

A Flutter app that works fully offline and syncs to a FastAPI backend when
connectivity returns.

Create habits and study goals, tick them off every day, keep notes, and watch
your streaks and completion rates. Every change is saved on the phone first, so
the app works the same on a plane as on Wi-Fi. When the connection comes back,
the changes sync to the server and to your other devices.

**Flutter · Dart · Drift (SQLite) · Riverpod · FastAPI · SQLAlchemy · Alembic · PostgreSQL**

![Today offline with 2 pending changes, Today synced, and the Study tab](docs/screenshots/home.jpg)

▶ **[Watch the 78-second demo](docs/demo.mp4)**: a real run on an Android
emulator. It logs habits, turns on airplane mode and keeps logging
("Offline · 2 pending"), reconnects and syncs, then tours Insights, Goals, the
Study tab (flashcard review), Plan my day, grades and homework.

### What's in the app

- **Today**: habits that are ticked (*Done*), counted (8 glasses) or timed
  (90 minutes), with schedules (daily, Mon-Fri, chosen days, N times a week),
  streaks, streak freezes, XP levels, a mood check-in and reminders for exams
  and homework due soon.
- **Insights**: completion over 7/30 days, a 12-week (or 1-year) heatmap, study
  minutes per day and per subject, mood vs habits, weekly review, achievements.
- **Goals**: "Read 2,000 pages", "Study 150 hours", filled from a habit's logs.
- **Study**: exam planner with an adaptive daily target, flashcards with spaced
  repetition (Again/Hard/Good/Easy), *Plan my day* (study blocks fitted around
  classes), grades with averages per subject, homework with priorities, a
  weekly timetable and a study history.
- **Focus timer** (Pomodoro, ambient sounds) that logs minutes to a habit.
- English, French and Arabic (right-to-left), dark mode and accent colours, app
  lock, home-screen widget, backup/restore, vacation mode.
- **Everything works offline.** Habits, logs, goals, cards, grades and classes
  are saved on the phone first and synced later (last write wins, with a
  conflict screen for the losing side).

| Offline, then synced | Insights and habit detail |
|---|---|
| ![Offline with 2 pending changes, then synced](docs/screenshots/sync.jpg) | ![Insights and habit detail calendar](docs/screenshots/stats.jpg) |

| Study tab and a flashcard | Plan my day and timetable |
|---|---|
| ![Study tab with cards to review, and a flashcard question](docs/screenshots/flashcards.jpg) | ![Plan my day and weekly timetable](docs/screenshots/planner.jpg) |

| Grades and homework | Goals and achievements |
|---|---|
| ![Grades by subject and homework list](docs/screenshots/grades.jpg) | ![Goals and achievements](docs/screenshots/goals.jpg) |

| Focus timer and Arabic |
|---|
| ![Focus timer and the Today screen in Arabic](docs/screenshots/focus.jpg) |

**Tests:** 216 Flutter tests (streaks, schedules, sync engine and coordinator,
a three-device convergence test, Drift store, planner, flashcards, grades) and
27 backend tests, plus an end-to-end smoke test of two simulated devices against
a running server.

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

## Fixes in this update
- Signing in from the Profile tab left a blank screen: the account screen
  closed itself, but it is now a tab, not a pushed page. It now stays and
  shows the signed-in state.
- "x of y done" and the progress ring counted habits that aren't due today
  (a Mon/Wed/Fri habit on a Thursday, a skipped day), so the ring could never
  fill. The home-screen widget had the same bug. Both now count only habits
  due today.
- A goal in *hours* linked to a *Minutes* habit added up minutes
  ("3953 / 150 hours"). Minutes are now converted to whole hours.
- In Arabic, amounts like "60 / 90 min" were reordered to "min 90 / 60".

## Fixes in the first version
- Saving a note in the daily log crashed the screen: the dialog's text
  controller was disposed while the dialog was still closing. The dialog now
  owns its controller.
- Separators showed as `Â·` on the Today and daily-log screens (a file had been
  re-saved with the wrong encoding).
- Release builds no longer allow plain HTTP.
- `flutter analyze` is clean (moved to the `material_ui` package import).

## Author

**Mourad Nourti** — [Portfolio](https://mouradnourti.github.io/Portfolio/) · [LinkedIn](https://www.linkedin.com/in/mourad-nourti-106b57246/)

## Extras

- **Stats charts**: weekly bars and a 12-week activity heatmap (plain `CustomPainter`, no chart package).
- **Undo** snackbar after checking a habit on/off.
- **Dark mode**: System / Light / Dark, saved on the device (Account screen).
- **Export**: copy all habits and logs as JSON from the Account screen.
- **Convergence test** (`app/test/convergence_test.dart`): three simulated devices make random offline edits, sync at random moments with random network failures, and must all end up equal to the newest edit per record, across 8 seeds.
- **Postgres**: `docker compose up --build` runs the API on real PostgreSQL; CI (`.github/workflows/ci.yml`) runs pytest, the Postgres migration up/down/up, `flutter analyze` and `flutter test`. Neither has been run locally (no Docker or Postgres here).
- **Conflict screen**: when a pending offline edit loses last-write-wins, the losing version is kept in a local-only `conflict_backups` table (schema v2, migrated). A badge on the home screen opens a screen that shows both versions field by field; "Keep newer" accepts the server's, "Restore mine" re-saves yours as a new edit stamped newer than the server row so it wins on the next push.

## More features

- **Habit kinds**: *Done* (check), *Count* (e.g. 8 glasses) and *Minutes*. A day is complete when the logged amount reaches the daily target. `+` buttons on the home card and +/- in the daily log.
- **Schedules**: every day, Mon-Fri, chosen weekdays (`days:1,3,5`) or *N times a week* (`weekly:N`, with weekly streaks). Stored in the existing `frequency` string.
- **Skip day**: long-press a habit (or the daily log menu). A skipped day neither counts nor breaks a streak and is excluded from completion rates.
- **Goals**: e.g. "Study 100 hours by 31 March". A goal can be linked to a habit and fills up from its logs since the goal was created. Goals are a third synced entity (push after habits and logs, same LWW rules).
- **Focus timer**: finished (or stopped) sessions add minutes to a *Minutes* habit; it syncs like any log.
- **Categories** with filter chips, **emoji icons**, **drag to reorder**, **archive/restore** (keeps history), a **journal** of all notes and **milestones** (badges computed from the logs, nothing stored).
- Database schema v3 (Drift migration keeps existing data) and Alembic revision `0002`.

Not done because they need a new package (ask first): local notification reminders, home-screen widget, file sharing/export (JSON copy to clipboard exists), French localization (`intl`). Pausing a habit for a period is covered by archive and per-day skips rather than a separate pause range.

## Even more

- **Habit detail**: streaks, 30-day and all-time rates and a month calendar. Tap a day to edit it (amount dialog for count/minute habits), long-press to skip it.
- **Templates** (study session, read, water, exercise, meditate…) on the new-habit form and the empty home screen. **Search**, **sort** (my order / name / longest streak) and **undo** after deleting a habit or goal.
- **Weekly review**: this week vs last week, strongest and weakest habit. **Study time chart** (last 14 days) on the stats screen.
- **Pomodoro focus timer**: focus, short break, long break after every 4th session; focus minutes are logged to a *Minutes* habit.
- **Sync status** screen (state, last run, pending, last error, "sync now"). Goals now take part in the conflict screen too.
- **Reminders** (daily, per habit, on-device only), **home-screen widget**, **share JSON/CSV**, **English/French** (home, habit form, account and stats screens; newer screens are English only).
- **Backend**: short-lived access token + refresh token (`POST /auth/refresh`, the app refreshes silently on 401), password reset (`/auth/password-reset/request|confirm`; there is no mail server, so the token is logged, set `DEV_RETURN_RESET_TOKEN=true` to also return it in dev), `POST /auth/delete-account`, and an in-memory rate limiter (per process; use a gateway or Redis when running several instances).

## Not built, and why

- **Deployment** needs a hosting account (Fly.io, Render, etc.); `docker-compose.yml` and the Dockerfile are ready for it.
- **AI coach** needs an API key and a product decision; **social/accountability** needs a different backend design; **iOS** can't be built or tested from this Windows machine.

## App lock, design and release

- **App lock** (Profile → App lock): fingerprint, face or screen lock on open and after 15 s in the background (`local_auth`).
- **Design**: bottom navigation (Today, Insights, Goals, Study, Profile), a Today hero card (greeting, progress ring, best streak, level and XP, daily quote), softer inputs, floating snackbars, adaptive launcher icon.
- **Level / XP**: each completed check-in is 1 XP (`lib/domain/level.dart`).
- **Release build**: `cd app && flutter build apk --release --dart-define=API_BASE_URL=https://your-server`. Signing reads `app/android/key.properties` and `upload-keystore.jks` (both git-ignored; **back them up**, you need the same key for every Play Store update). Without them the build falls back to debug signing.

## Restore and deploy

- **Backup/restore**: Profile → Copy JSON, then on another device Restore from backup (paste JSON). Existing items are kept; missing ones are added and synced.
- **Deploy the API**: `backend/fly.toml` (Fly.io) and `render.yaml` (Render) are ready; `postgres://` URLs from the host are converted automatically. Set a strong `JWT_SECRET`. These files have not been run against a real host.

## Latest additions

- **Streak freezes**: earn one per 7 completed check-ins; long-pressing a missed day (skip) spends one and keeps the streak. Shown on the habit detail screen.
- **Study time by subject** (Insights): minutes per category on Minutes habits.
- **Accent colour** picker (Profile), saved on-device.
- **Mood tracking**: five-emoji check-in on Today, a 14-day mood chart and a habits-vs-mood insight on Insights. Mood is stored as a log of one hidden system habit, so it syncs, resolves conflicts and restores with no extra table or endpoint.
- **Tablet / landscape**: content is kept in a centred 720 px column.
- **Habit stacking**: "Do this after…" anchor on the habit form, shown on the card (DB schema v4, `after_habit_id` on the server, Alembic `0003`).
- **Arabic** (right-to-left) for the same screens as French. Navigation, the Today hero card, mood row, and Insights titles are translated too. Goals, timer, review, sync status, journal, conflicts, detail and the sync chip are still English only.

- **Ambient sounds** in the focus timer (rain, fan, deep noise): short loops generated locally and bundled as assets, played only during focus phases (`audioplayers`).
- **Language**: English by default, never follows the device language. Switch to Français or العربية in Profile → Language.
- **Reminder snooze**: reminders have a "Snooze 10 min" button that schedules a one-off repeat (not tested on a real notification yet).

- **Study tab**: exam planner (days left, adaptive daily target, progress from your minutes habit; stored as a goal with unit exam) and flashcards with spaced repetition (simplified SM-2: Again/Hard/Good/Easy). Cards sync like other records (migration 0004) and are included in backup/restore.

See [docs/COMPARISON.md](docs/COMPARISON.md) for how the app compares with other habit and study apps.
