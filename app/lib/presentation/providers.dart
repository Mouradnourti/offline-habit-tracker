import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart' show Locale, ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/db/app_database.dart';
import '../data/remote/api_client.dart';
import '../data/remote/session_store.dart';
import '../data/reminders/reminder_service.dart';
import '../data/repositories/conflict_repository.dart';
import '../data/repositories/habit_repository.dart';
import '../data/repositories/local_sync_store.dart';
import '../domain/planner.dart';
import '../domain/achievements.dart';
import '../domain/assignments.dart';
import '../domain/challenges.dart';
import '../domain/insights.dart';
import '../domain/level.dart';
import '../domain/mood.dart';
import '../domain/models.dart';
import '../domain/review.dart';
import '../domain/school.dart';
import '../domain/study_history.dart';
import '../domain/stats.dart';
import '../domain/sync/sync_coordinator.dart';
import '../domain/sync/sync_engine.dart';

// ---- infrastructure (overridden in main()) ----

final databaseProvider =
    Provider<AppDatabase>((ref) => throw UnimplementedError('override in main'));
final prefsProvider = Provider<SharedPreferences>(
    (ref) => throw UnimplementedError('override in main'));

final sessionStoreProvider = Provider((ref) => SessionStore());
final cursorStoreProvider =
    Provider((ref) => PrefsCursorStore(ref.watch(prefsProvider)));

final habitRepositoryProvider =
    Provider((ref) => HabitRepository(ref.watch(databaseProvider)));

final apiClientProvider = Provider((ref) {
  final session = ref.watch(sessionStoreProvider);
  return ApiClient(
    tokenReader: session.readToken,
    refreshTokenReader: session.readRefreshToken,
    onTokens: session.saveTokens,
  );
});

// ---- sync ----

final syncCoordinatorProvider = Provider<SyncCoordinator>((ref) {
  final session = ref.watch(sessionStoreProvider);
  final engine = SyncEngine(
    store: LocalSyncStore(ref.watch(databaseProvider)),
    remote: ref.watch(apiClientProvider),
    cursor: ref.watch(cursorStoreProvider),
  );
  final coordinator = SyncCoordinator(
    engine: engine,
    hasSession: () async => (await session.readToken()) != null,
    connectivity: Connectivity()
        .onConnectivityChanged
        .map((r) => !r.contains(ConnectivityResult.none)),
  );
  ref.onDispose(coordinator.dispose);
  coordinator.start(); // sync on app start
  return coordinator;
});

final syncStateProvider = StreamProvider<SyncState>((ref) async* {
  final c = ref.watch(syncCoordinatorProvider);
  yield c.state;
  yield* c.states;
});

final pendingCountProvider = StreamProvider<int>(
    (ref) => ref.watch(habitRepositoryProvider).watchPendingCount());

/// Bumped after sign-in/out so UI re-reads the session.
class SessionNotifier extends Notifier<bool?> {
  @override
  bool? build() {
    _load();
    return null;
  }

  Future<void> _load() async {
    state = (await ref.read(sessionStoreProvider).readToken()) != null;
  }

  Future<void> signIn(String token) async {
    await ref.read(sessionStoreProvider).saveToken(token);
    await ref.read(cursorStoreProvider).reset(); // full pull for the account
    state = true;
    ref.read(syncCoordinatorProvider).requestSync();
  }

  Future<void> signOut() async {
    await ref.read(sessionStoreProvider).clear();
    state = false;
    ref.read(syncCoordinatorProvider).requestSync(); // -> "local only"
  }
}

final sessionProvider =
    NotifierProvider<SessionNotifier, bool?>(SessionNotifier.new);

// ---- data ----

final habitsProvider = StreamProvider<List<Habit>>(
    (ref) => ref.watch(habitRepositoryProvider).watchHabits());
final logsProvider = StreamProvider<List<HabitLog>>(
    (ref) => ref.watch(habitRepositoryProvider).watchLogs());

class HabitSummary {
  HabitSummary(this.habit, this.logsByDate, this.today)
      : completedDays = {
          for (final l in logsByDate.values)
            if (l.completed) l.date
        },
        skippedDays = {
          for (final l in logsByDate.values)
            if (l.skipped) l.date
        };
  final Habit habit;
  final Map<String, HabitLog> logsByDate;
  final Set<String> completedDays;
  final Set<String> skippedDays;
  final DateTime today;

  HabitLog? get todayLog => logsByDate[dateKey(today)];
  bool get doneToday => completedDays.contains(dateKey(today));
  bool get skippedToday => skippedDays.contains(dateKey(today));

  /// Counts towards today's "x of y done": done already, or scheduled today
  /// and not skipped (a Mon/Wed/Fri habit on a Thursday is not due).
  bool get dueToday =>
      doneToday || (isScheduled(habit.frequency, today) && !skippedToday);
  int get todayValue => todayLog?.value ?? 0;
  int? get weekly => weeklyTarget(habit.frequency);

  int get doneThisWeek {
    final w = weekStart(today);
    return completedDays.where((k) => !parseDateKey(k).isBefore(w)).length;
  }

  int get streak => weekly != null
      ? currentWeeklyStreak(
          target: weekly!, completed: completedDays, today: today)
      : currentStreak(
          frequency: habit.frequency,
          completed: completedDays,
          today: today,
          skipped: skippedDays);
  int get longest => weekly != null
      ? longestWeeklyStreak(target: weekly!, completed: completedDays)
      : longestStreak(
          frequency: habit.frequency,
          completed: completedDays,
          skipped: skippedDays);
  String get streakUnit => weekly != null ? 'week' : 'day';

  double? rate(int days) => completionRate(
      frequency: habit.frequency,
      completed: completedDays,
      today: today,
      days: days,
      createdAt: habit.createdAt.toLocal(),
      skipped: skippedDays);
}

final summariesProvider = Provider<AsyncValue<List<HabitSummary>>>((ref) {
  final habits = ref.watch(habitsProvider);
  final logs = ref.watch(logsProvider);
  if (habits.hasError) return AsyncError(habits.error!, habits.stackTrace!);
  if (logs.hasError) return AsyncError(logs.error!, logs.stackTrace!);
  if (!habits.hasValue || !logs.hasValue) return const AsyncLoading();

  final byHabit = <String, Map<String, HabitLog>>{};
  for (final l in logs.requireValue) {
    (byHabit[l.habitId] ??= {})[l.date] = l;
  }
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return AsyncData([
    for (final h in habits.requireValue)
      HabitSummary(h, byHabit[h.id] ?? {}, today),
  ]);
});

// ---- categories ----

/// Selected category filter on the home screen; null = all.
class CategoryFilter extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? v) => state = v;
}

final categoryFilterProvider =
    NotifierProvider<CategoryFilter, String?>(CategoryFilter.new);

final categoriesProvider = Provider<List<String>>((ref) {
  final items = ref.watch(summariesProvider).value ?? const [];
  return {
    for (final s in items)
      if (s.habit.category.isNotEmpty) s.habit.category
  }.toList()
    ..sort();
});

// ---- archive and goals ----

final archivedHabitsProvider = StreamProvider<List<Habit>>(
    (ref) => ref.watch(habitRepositoryProvider).watchArchived());
final goalsProvider = StreamProvider<List<Goal>>(
    (ref) => ref.watch(habitRepositoryProvider).watchGoals());

class GoalProgress {
  GoalProgress(this.goal, this.progress);
  final Goal goal;
  final int progress;
  double get fraction => (progress / goal.targetValue).clamp(0.0, 1.0);
  bool get reached => progress >= goal.targetValue;
}

/// Goals as shown on the Goals tab (exams live in the study planner instead).
final goalProgressProvider = Provider<List<GoalProgress>>((ref) {
  final goals = (ref.watch(goalsProvider).value ?? const [])
      .where((g) => g.unit != examUnit &&
          g.unit != challengeUnit &&
          !isAssignmentUnit(g.unit))
      .toList();
  final logs = ref.watch(logsProvider).value ?? const [];
  final habits = ref.watch(habitsProvider).value ?? const [];
  final measured = {for (final h in habits) h.id: h.isMeasured};
  final minutes = {for (final h in habits) h.id: h.kind == HabitKind.duration};
  return [
    for (final g in goals)
      GoalProgress(g, () {
        if (g.habitId == null) return 0;
        final isMeasured = measured[g.habitId] ?? false;
        final byDate = <String, int>{};
        for (final l in logs) {
          if (l.habitId != g.habitId || l.skipped) continue;
          final v = isMeasured ? l.value : (l.completed ? 1 : 0);
          if (v > 0) byDate[l.date] = v;
        }
        final c = g.createdAt.toLocal();
        final total = goalProgress(
            valueByDate: byDate,
            since: dateKey(DateTime(c.year, c.month, c.day)));
        return (minutes[g.habitId] ?? false)
            ? minutesInGoalUnit(total, g.unit)
            : total;
      }()),
  ];
});

// ---- assignments ----

/// All assignments (open first, soonest due), read from the goals table.
final assignmentsProvider = Provider<List<Assignment>>((ref) {
  final goals = ref.watch(goalsProvider).value ?? const <Goal>[];
  return sortAssignments([
    for (final g in goals) ?assignmentFromGoal(g),
  ]);
});

/// Overdue or due within 3 days.
final dueSoonProvider = Provider<List<Assignment>>((ref) =>
    dueSoon(ref.watch(assignmentsProvider), dateKey(DateTime.now())));

// ---- study history, deck stats, achievements ----

final studyEntriesProvider = Provider<List<StudyEntry>>((ref) {
  final items = ref.watch(summariesProvider).value ?? const [];
  return [
    for (final s in items)
      if (s.habit.kind == HabitKind.duration)
        for (final l in s.logsByDate.values)
          if (l.value > 0 && !l.skipped)
            (date: l.date, habitId: s.habit.id, minutes: l.value)
  ];
});

final deckStatsProvider = Provider<DeckStats>((ref) => deckStats(
    ref.watch(cardsProvider).value ?? const <Flashcard>[],
    dateKey(DateTime.now())));

final achievementsProvider = Provider<List<Achievement>>((ref) {
  final items = ref.watch(summariesProvider).value ?? const [];
  final logs = ref.watch(logsProvider).value ?? const <HabitLog>[];
  final cards = ref.watch(cardsProvider).value ?? const <Flashcard>[];
  var best = 0, checkIns = 0, minutes = 0;
  for (final s in items) {
    if (s.weekly == null && s.longest > best) best = s.longest;
    checkIns += s.completedDays.length;
    if (s.habit.kind == HabitKind.duration) {
      for (final l in s.logsByDate.values) {
        if (!l.skipped && l.value > 0) minutes += l.value;
      }
    }
  }
  final assignments = ref.watch(assignmentsProvider);
  return achievements(AchievementStats(
    bestStreak: best,
    checkIns: checkIns,
    habits: items.length,
    cardsReviewed: cards.fold(0, (n, c) => n + c.reps),
    cards: cards.length,
    studyMinutes: minutes,
    examsDone: [
      for (final e in ref.watch(examsProvider))
        if (e.plan.status == ExamStatus.done) e
    ].length,
    challengesDone: [
      for (final c in ref.watch(challengesProvider))
        if (c.progress.finished) c
    ].length,
    marks: (ref.watch(marksProvider).value ?? const <Mark>[]).length,
    assignmentsDone: assignments.where((a) => a.done).length,
    moodDays: logs.where((l) => l.habitId == moodHabitId && l.value > 0).length,
  ));
});

// ---- challenges ----

class ChallengeEntry {
  ChallengeEntry(this.goal, this.progress, this.habit);
  final Goal goal;
  final ChallengeProgress progress;
  final Habit? habit;
}

/// Challenges that were started (goals with unit 'challenge'), newest first.
final challengesProvider = Provider<List<ChallengeEntry>>((ref) {
  final goals = (ref.watch(goalsProvider).value ?? const <Goal>[])
      .where((g) => g.unit == challengeUnit && g.deadline != null)
      .toList();
  final logs = ref.watch(logsProvider).value ?? const <HabitLog>[];
  final habits = {
    for (final h in ref.watch(habitsProvider).value ?? const <Habit>[]) h.id: h
  };
  final today = dateKey(DateTime.now());
  return [
    for (final g in goals)
      () {
        final end = parseDateKey(g.deadline!);
        final start = dateKey(addDays(end, -(g.targetValue - 1)));
        final done = {
          for (final l in logs)
            if (l.habitId == g.habitId && l.completed && !l.skipped && l.deletedAt == null)
              l.date
        };
        return ChallengeEntry(
            g,
            challengeProgress(
                total: g.targetValue,
                completedDays: done,
                startDay: start,
                today: today),
            habits[g.habitId]);
      }()
  ]..sort((a, b) => b.goal.createdAt.compareTo(a.goal.createdAt));
});

// ---- study planner and flashcards ----

class ExamEntry {
  ExamEntry(this.goal, this.plan, this.habit);
  final Goal goal;
  final ExamPlan plan;
  final Habit? habit;
}

/// Exams (goals with unit 'exam'), soonest first, with their daily plan.
final examsProvider = Provider<List<ExamEntry>>((ref) {
  final goals = (ref.watch(goalsProvider).value ?? const [])
      .where((g) => g.unit == examUnit && g.deadline != null)
      .toList();
  final logs = ref.watch(logsProvider).value ?? const [];
  final habits = {
    for (final h in ref.watch(habitsProvider).value ?? const <Habit>[]) h.id: h
  };
  final today = dateKey(DateTime.now());
  final out = [
    for (final g in goals)
      () {
        final c = g.createdAt.toLocal();
        final start = dateKey(DateTime(c.year, c.month, c.day));
        var done = 0;
        for (final l in logs) {
          if (l.habitId != g.habitId || l.skipped || l.deletedAt != null) continue;
          if (l.date.compareTo(start) >= 0) done += l.value;
        }
        return ExamEntry(
            g,
            examPlan(
                totalMinutes: g.targetValue,
                doneMinutes: done,
                startDay: start,
                examDay: g.deadline!,
                today: today),
            habits[g.habitId]);
      }()
  ]..sort((a, b) => a.goal.deadline!.compareTo(b.goal.deadline!));
  return out;
});

final cardsProvider = StreamProvider<List<Flashcard>>(
    (ref) => ref.watch(habitRepositoryProvider).watchCards());

/// Cards to review today (new and due), oldest due first.
final dueCardsProvider = Provider<List<Flashcard>>((ref) {
  final today = dateKey(DateTime.now());
  final cards = ref.watch(cardsProvider).value ?? const [];
  return [
    for (final c in cards)
      if (c.due.compareTo(today) <= 0) c
  ]..sort((a, b) => a.due.compareTo(b.due));
});

// ---- marks and timetable ----

final marksProvider = StreamProvider<List<Mark>>(
    (ref) => ref.watch(habitRepositoryProvider).watchMarks());

final lessonsProvider = StreamProvider<List<Lesson>>(
    (ref) => ref.watch(habitRepositoryProvider).watchLessons());

final subjectAveragesProvider = Provider<List<SubjectAverage>>((ref) {
  final marks = ref.watch(marksProvider).value ?? const <Mark>[];
  return subjectAverages([
    for (final m in marks) MarkInput(m.subject, m.score, m.maxScore, m.weight)
  ]);
});

// ---- milestones ----

final milestonesProvider = Provider<List<Milestone>>((ref) {
  final items = ref.watch(summariesProvider).value ?? const [];
  var best = 0, total = 0;
  for (final s in items) {
    if (s.longest > best && s.weekly == null) best = s.longest;
    total += s.completedDays.length;
  }
  final today = items.isEmpty ? DateTime.now() : items.first.today;
  final perfect = items.isNotEmpty &&
      items.every((s) => [
            for (var i = 0; i < 7; i++)
              dateKey(addDays(today, -i))
          ].every((d) =>
              s.completedDays.contains(d) ||
              s.skippedDays.contains(d) ||
              !isScheduled(s.habit.frequency, parseDateKey(d)) ||
              parseDateKey(d).isBefore(DateTime(s.habit.createdAt.toLocal().year,
                  s.habit.createdAt.toLocal().month, s.habit.createdAt.toLocal().day))));
  return computeBadges(
      bestStreak: best,
      totalCompletions: total,
      perfectWeek: perfect,
      habitCount: items.length);
});

/// note per (habitId|date) for the daily log screen.
final logIndexProvider = Provider<Map<String, HabitLog>>((ref) {
  final logs = ref.watch(logsProvider).value ?? const [];
  return {for (final l in logs) '${l.habitId}|${l.date}': l};
});

// ---- appearance ----

class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const _key = 'theme_mode';

  @override
  ThemeMode build() {
    final name = ref.read(prefsProvider).getString(_key);
    return ThemeMode.values.firstWhere((m) => m.name == name,
        orElse: () => ThemeMode.system);
  }

  void set(ThemeMode mode) {
    state = mode;
    ref.read(prefsProvider).setString(_key, mode.name);
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

// ---- export ----

/// All live habits, logs, goals (incl. exams) and flashcards as pretty JSON (wire format, no sync metadata).
final exportJsonProvider = Provider<String>((ref) {
  final habits = ref.watch(habitsProvider).value ?? const [];
  final logs = ref.watch(logsProvider).value ?? const [];
  final goals = ref.watch(goalsProvider).value ?? const <Goal>[];
  final cards = ref.watch(cardsProvider).value ?? const <Flashcard>[];
  final marks = ref.watch(marksProvider).value ?? const <Mark>[];
  final lessons = ref.watch(lessonsProvider).value ?? const <Lesson>[];
  return const JsonEncoder.withIndent('  ').convert({
    'exported_at': DateTime.now().toUtc().toIso8601String(),
    'habits': [for (final h in habits) h.toWire()],
    'logs': [for (final l in logs) l.toWire()],
    'goals': [for (final g in goals) g.toWire()],
    'cards': [for (final c in cards) c.toWire()],
    'marks': [for (final m in marks) m.toWire()],
    'lessons': [for (final l in lessons) l.toWire()],
  });
});

// ---- conflicts ----

final conflictRepositoryProvider =
    Provider((ref) => ConflictRepository(ref.watch(databaseProvider)));

final conflictsProvider = StreamProvider<List<ConflictItem>>(
    (ref) => ref.watch(conflictRepositoryProvider).watchConflicts());

// ---- reminders ----

final reminderServiceProvider =
    Provider((ref) => ReminderService(ref.watch(prefsProvider)));

/// habitId -> "HH:mm" for habits that have a daily reminder on this device.
class RemindersNotifier extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() => ref.read(reminderServiceProvider).all();

  /// Returns false when the user denied the notification permission.
  Future<bool> set(Habit habit, int hour, int minute, String body) async {
    final svc = ref.read(reminderServiceProvider);
    if (!await svc.requestPermission()) return false;
    await svc.set(habit.id, habit.name, hour, minute, body: body);
    state = svc.all();
    return true;
  }

  Future<void> clear(String habitId) async {
    final svc = ref.read(reminderServiceProvider);
    await svc.clear(habitId);
    state = svc.all();
  }
}

final remindersProvider =
    NotifierProvider<RemindersNotifier, Map<String, String>>(
        RemindersNotifier.new);

// ---- language ----

/// English unless the user picks another language in Profile (never follows the device).
class LocaleNotifier extends Notifier<Locale?> {
  static const _key = 'locale';

  @override
  Locale? build() =>
      Locale(ref.read(prefsProvider).getString(_key) ?? 'en');

  void set(Locale? locale) {
    final l = locale ?? const Locale('en');
    state = l;
    ref.read(prefsProvider).setString(_key, l.languageCode);
  }
}

final localeProvider =
    NotifierProvider<LocaleNotifier, Locale?>(LocaleNotifier.new);

// ---- search and sort ----

enum HabitSort { manual, name, streak }

class SearchQuery extends Notifier<String> {
  @override
  String build() => '';
  void set(String v) => state = v;
}

final searchQueryProvider =
    NotifierProvider<SearchQuery, String>(SearchQuery.new);

class SortMode extends Notifier<HabitSort> {
  @override
  HabitSort build() => HabitSort.manual;
  void set(HabitSort v) => state = v;
}

final sortModeProvider =
    NotifierProvider<SortMode, HabitSort>(SortMode.new);

/// Case-insensitive match on name, category and description.
bool matchesQuery(Habit h, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  return h.name.toLowerCase().contains(q) ||
      h.category.toLowerCase().contains(q) ||
      h.description.toLowerCase().contains(q);
}

List<HabitSummary> sortSummaries(List<HabitSummary> items, HabitSort mode) {
  final out = [...items];
  switch (mode) {
    case HabitSort.manual:
      break; // already in manual order
    case HabitSort.name:
      out.sort((a, b) =>
          a.habit.name.toLowerCase().compareTo(b.habit.name.toLowerCase()));
    case HabitSort.streak:
      out.sort((a, b) => b.streak.compareTo(a.streak));
  }
  return out;
}

// ---- review and study time ----

final weekReviewProvider = Provider<WeekReview>((ref) {
  final items = ref.watch(summariesProvider).value ?? const [];
  final today = items.isEmpty ? DateTime.now() : items.first.today;
  return weeklyReview(
    completed: {for (final s in items) s.habit.name: s.completedDays},
    frequency: {for (final s in items) s.habit.name: s.habit.frequency},
    today: today,
  );
});

/// Minutes logged on Minutes habits, per day, for the last 14 days.
final studyMinutesProvider =
    Provider<List<({DateTime day, int minutes})>>((ref) {
  final items = ref.watch(summariesProvider).value ?? const [];
  final byDate = <String, int>{};
  for (final s in items) {
    if (s.habit.kind != HabitKind.duration) continue;
    for (final l in s.logsByDate.values) {
      if (l.value > 0 && !l.skipped) {
        byDate[l.date] = (byDate[l.date] ?? 0) + l.value;
      }
    }
  }
  final today = items.isEmpty ? DateTime.now() : items.first.today;
  return minutesPerDay(minutesByDate: byDate, today: today, days: 14);
});

/// Study minutes per category (all time), for the "by subject" chart.
final minutesBySubjectProvider = Provider<List<({String category, int minutes})>>((ref) {
  final items = ref.watch(summariesProvider).value ?? const [];
  return minutesByCategory([
    for (final s in items)
      if (s.habit.kind == HabitKind.duration)
        (
          category: s.habit.category,
          minutes: s.logsByDate.values
              .where((l) => !l.skipped)
              .fold(0, (a, l) => a + l.value)
        )
  ]);
});

// ---- accent colour ----

class AccentNotifier extends Notifier<int> {
  static const _key = 'accent_index';

  @override
  int build() => ref.read(prefsProvider).getInt(_key) ?? 0;

  void set(int i) {
    state = i;
    ref.read(prefsProvider).setInt(_key, i);
  }
}

final accentProvider = NotifierProvider<AccentNotifier, int>(AccentNotifier.new);

// ---- mood ----

final moodByDateProvider = Provider<Map<String, int>>((ref) {
  final logs = ref.watch(logsProvider).value ?? const [];
  return {
    for (final l in logs)
      if (l.habitId == moodHabitId && l.value > 0) l.date: l.value
  };
});

/// Longest current streak among the user's habits (for the share card).
final bestStreakNowProvider = Provider<int>((ref) {
  final items = ref.watch(summariesProvider).value ?? const [];
  var best = 0;
  for (final s in items) {
    if (s.weekly == null && s.streak > best) best = s.streak;
  }
  return best;
});

/// Plain-language observations about the user's own history.
final insightsProvider = Provider<List<Insight>>((ref) {
  final items = ref.watch(summariesProvider).value ?? const [];
  if (items.isEmpty) return const [];
  final logs = ref.watch(logsProvider).value ?? const [];
  final minutes = <String, int>{};
  final durationIds = {
    for (final s in items)
      if (s.habit.kind == HabitKind.duration) s.habit.id
  };
  for (final l in logs) {
    if (durationIds.contains(l.habitId) && !l.skipped && l.value > 0) {
      minutes[l.date] = (minutes[l.date] ?? 0) + l.value;
    }
  }
  return buildInsights(
    completedByHabit: {for (final s in items) s.habit.name: s.completedDays},
    studyMinutesByDate: minutes,
    moodByDate: ref.watch(moodByDateProvider),
    today: dateKey(items.first.today),
  );
});

final moodInsightProvider = Provider<MoodInsight?>((ref) {
  final items = ref.watch(summariesProvider).value ?? const [];
  if (items.isEmpty) return null;
  final done = <String, int>{};
  for (final s in items) {
    for (final d in s.completedDays) {
      done[d] = (done[d] ?? 0) + 1;
    }
  }
  return moodInsight(
    moodByDate: ref.watch(moodByDateProvider),
    completionByDate: {for (final e in done.entries) e.key: e.value / items.length},
  );
});

// ---- app lock ----

/// Whether the app asks for device authentication (biometrics, PIN, pattern)
/// on launch and when coming back from the background. Stored on-device only.
class AppLockNotifier extends Notifier<bool> {
  static const _key = 'app_lock';

  @override
  bool build() => ref.read(prefsProvider).getBool(_key) ?? false;

  void set(bool v) {
    state = v;
    ref.read(prefsProvider).setBool(_key, v);
  }
}

final appLockProvider = NotifierProvider<AppLockNotifier, bool>(AppLockNotifier.new);

/// Whether the user has Pro. Billing is not connected yet, so this only changes
/// in debug builds; limits are off anyway (see lib/domain/pro.dart).
class ProNotifier extends Notifier<bool> {
  static const _key = 'is_pro';

  @override
  bool build() => ref.read(prefsProvider).getBool(_key) ?? false;

  void set(bool v) {
    state = v;
    ref.read(prefsProvider).setBool(_key, v);
  }
}

final proProvider = NotifierProvider<ProNotifier, bool>(ProNotifier.new);

/// Sunday-evening summary notification. Device-only setting.
class WeeklySummaryNotifier extends Notifier<bool> {
  static const _key = 'weekly_summary';

  @override
  bool build() => ref.read(prefsProvider).getBool(_key) ?? false;

  void set(bool v) {
    state = v;
    ref.read(prefsProvider).setBool(_key, v);
  }
}

final weeklySummaryProvider =
    NotifierProvider<WeeklySummaryNotifier, bool>(WeeklySummaryNotifier.new);

/// Whether to notify a few minutes before each class. Device-only setting.
class ClassRemindersNotifier extends Notifier<bool> {
  static const _key = 'class_reminders';

  @override
  bool build() => ref.read(prefsProvider).getBool(_key) ?? false;

  void set(bool v) {
    state = v;
    ref.read(prefsProvider).setBool(_key, v);
  }
}

final classRemindersProvider =
    NotifierProvider<ClassRemindersNotifier, bool>(ClassRemindersNotifier.new);

/// Evening "habits left today" nudge. Device-only setting.
class StreakNudgeNotifier extends Notifier<bool> {
  static const _key = 'streak_nudge';

  @override
  bool build() => ref.read(prefsProvider).getBool(_key) ?? false;

  void set(bool v) {
    state = v;
    ref.read(prefsProvider).setBool(_key, v);
  }
}

final streakNudgeProvider =
    NotifierProvider<StreakNudgeNotifier, bool>(StreakNudgeNotifier.new);

/// Daily habits still open today and the longest streak among them.
final openTodayProvider = Provider<({int count, int streak})>((ref) {
  final items = ref.watch(summariesProvider).value ?? const [];
  var count = 0, streak = 0;
  for (final s in items) {
    if (s.weekly != null) continue;
    if (s.doneToday || s.skippedToday) continue;
    if (!isScheduled(s.habit.frequency, s.today)) continue;
    count++;
    if (s.streak > streak) streak = s.streak;
  }
  return (count: count, streak: streak);
});
