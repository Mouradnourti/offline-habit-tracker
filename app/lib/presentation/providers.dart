import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/db/app_database.dart';
import '../data/remote/api_client.dart';
import '../data/remote/session_store.dart';
import '../data/repositories/habit_repository.dart';
import '../data/repositories/local_sync_store.dart';
import '../domain/models.dart';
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

final apiClientProvider = Provider(
    (ref) => ApiClient(tokenReader: ref.watch(sessionStoreProvider).readToken));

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
  HabitSummary(this.habit, this.completedDays, this.today);
  final Habit habit;
  final Set<String> completedDays;
  final DateTime today;

  bool get doneToday => completedDays.contains(dateKey(today));
  int get streak => currentStreak(
      frequency: habit.frequency, completed: completedDays, today: today);
  int get longest =>
      longestStreak(frequency: habit.frequency, completed: completedDays);
  double? rate(int days) => completionRate(
      frequency: habit.frequency,
      completed: completedDays,
      today: today,
      days: days,
      createdAt: habit.createdAt.toLocal());
}

final summariesProvider = Provider<AsyncValue<List<HabitSummary>>>((ref) {
  final habits = ref.watch(habitsProvider);
  final logs = ref.watch(logsProvider);
  if (habits.hasError) return AsyncError(habits.error!, habits.stackTrace!);
  if (logs.hasError) return AsyncError(logs.error!, logs.stackTrace!);
  if (!habits.hasValue || !logs.hasValue) return const AsyncLoading();

  final byHabit = <String, Set<String>>{};
  for (final l in logs.requireValue) {
    if (l.completed) (byHabit[l.habitId] ??= {}).add(l.date);
  }
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return AsyncData([
    for (final h in habits.requireValue)
      HabitSummary(h, byHabit[h.id] ?? {}, today),
  ]);
});

/// note per (habitId|date) for the daily log screen.
final logIndexProvider = Provider<Map<String, HabitLog>>((ref) {
  final logs = ref.watch(logsProvider).value ?? const [];
  return {for (final l in logs) '${l.habitId}|${l.date}': l};
});
