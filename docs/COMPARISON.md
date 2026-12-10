# How this app compares

This is written from general knowledge of these products, not from testing
their latest versions, so details may be out of date. Treat it as a positioning
sketch and re-check a competitor before quoting it publicly.

## The idea

Habit apps (Streaks, Loop, Habitica) and study apps (Anki, MyStudyLife, Forest)
are separate. A student ends up with four apps that know nothing about each
other. This app puts habits, exams, homework, timetable, grades and flashcards
in one place that works fully offline, and lets them talk to each other: an
exam's daily target is met by logging study time, homework and exams feed a
daily plan, and mood is correlated with habits.

## Where it is stronger

| Capability | This app | Typical alternatives |
| --- | --- | --- |
| Works offline, sync is optional | Yes, local database first, sync is a background job with last-write-wins | Streaks/Loop: local only. Habitica/Quizlet: need an account and network |
| Habits and studying together | One app | Separate apps |
| Plan my day | Fits exam targets, homework and card reviews into the free time between classes | MyStudyLife shows the timetable but does not plan study time |
| Exam planner | Daily target that adapts as days pass, fed by logged study time | Usually just a countdown |
| Spaced-repetition flashcards | Built in, cloze deletions, CSV/Anki-style import and export, cram mode | Anki is a separate app and a different workflow |
| Insights | Plain-language findings: best weekday, slipping habit, mood link | Mostly charts |
| Homework quick add | "Math sheet 4 friday !high #Maths" | Form fields |
| Streak reminder | At 20:00 only if habits are still open, with a generic fallback on days the app is not opened | Fixed-time reminders |
| Data ownership | JSON backup, CSV for logs and grades, flashcards as TSV | Often locked in |
| Languages | English, French, Arabic (RTL) | Frequently English only |

## Where others are stronger (be honest about it)

- **Anki** has a far larger card ecosystem: images and audio, add-ons, FSRS
  scheduling, shared decks. This app uses a simplified SM-2 and text cards.
- **Habitica** has a social side (parties, guilds, challenges with friends).
  This app has none yet because it needs a deployed server and accounts at scale.
- **Forest** makes focus sessions emotionally sticky (a tree that dies if you
  leave). The focus timer here is functional, not gamified.
- **Streaks** is a polished iOS-native app with Apple Watch and Siri. This app is
  Flutter: Android native, iPhone through the web version only.
- **MyStudyLife** supports rotating week schedules and a mature calendar sync.

## Known gaps

- No cloud server deployed yet; sync works against a local FastAPI instance.
- No billing: the Pro layer exists but limits are switched off.
- iOS App Store build needs a Mac and a paid developer account.
- No image or audio flashcards, no widgets beyond the Android one.
