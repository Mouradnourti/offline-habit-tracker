# Play Store listing draft

**App name:** Habit Tracker: Offline Study & Habits

**Short description (80 chars):**
Track habits and study time offline. Sync across devices when you want.

**Full description:**
Build habits that stick, with or without internet.

- Offline first: everything works without a connection and syncs when you are back online
- Daily check-ins for yes/no, count and minutes habits, flexible schedules and weekly targets
- Streaks, streak freezes, levels and milestones
- Goals with deadlines and progress
- Focus timer (Pomodoro) with ambient sounds that logs study minutes
- Weekly review, calendar per habit, mood tracking and insights
- Reminders with snooze, home-screen widget, optional app lock
- Export to JSON or CSV, backup and restore
- English, Français, العربية

**Category:** Productivity
**Content rating:** Everyone (complete the questionnaire in Play Console)
**Data safety form:** data collected only if the user creates an account (email, user content); encrypted in transit; user can request deletion; no data shared with third parties.

**Screenshots to take (phone, 1080x2400):** Today with hero card, habit detail calendar, Insights, Focus timer, Profile. Sample captures from testing are in `docs/`.

**Release checklist**
1. Deploy the API over HTTPS (see README: Fly.io / Render) and rebuild with `--dart-define=API_BASE_URL=https://your-server`.
2. Host the privacy policy at a public URL and enter it in Play Console.
3. Create a Play Console developer account (one-off fee) and upload `app-release.aab`.
4. Back up `app/android/upload-keystore.jks` and `key.properties` somewhere safe.
5. Replace the placeholder icon if you want a custom design.
