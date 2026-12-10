import '../models.dart';

/// Thrown when the server can't be reached (no connectivity, timeout, 5xx).
class NetworkSyncException implements Exception {
  NetworkSyncException(this.message);
  final String message;
  @override
  String toString() => 'NetworkSyncException: $message';
}

/// Thrown on 401: the user must sign in again. Retrying won't help.
class AuthSyncException implements Exception {
  @override
  String toString() => 'AuthSyncException';
}

class PushRequest {
  PushRequest(
      {this.habits = const [],
      this.logs = const [],
      this.goals = const [],
      this.cards = const [],
      this.marks = const [],
      this.lessons = const []});
  final List<Habit> habits;
  final List<HabitLog> logs;
  final List<Goal> goals;
  final List<Flashcard> cards;
  final List<Mark> marks;
  final List<Lesson> lessons;
}

class PushResponse {
  PushResponse({
    this.appliedHabits = const {},
    this.appliedLogs = const {},
    this.appliedGoals = const {},
    this.appliedCards = const {},
    this.appliedMarks = const {},
    this.appliedLessons = const {},
    this.conflictHabits = const [],
    this.conflictLogs = const [],
    this.conflictGoals = const [],
    this.conflictCards = const [],
    this.conflictMarks = const [],
    this.conflictLessons = const [],
    this.rejected = const {},
  });
  final Set<String> appliedHabits;
  final Set<String> appliedLogs;
  final Set<String> appliedGoals;
  final Set<String> appliedCards;
  final Set<String> appliedMarks;
  final Set<String> appliedLessons;

  /// Server versions that beat ours.
  final List<Habit> conflictHabits;
  final List<HabitLog> conflictLogs;
  final List<Goal> conflictGoals;
  final List<Flashcard> conflictCards;
  final List<Mark> conflictMarks;
  final List<Lesson> conflictLessons;
  final Set<String> rejected;
}

class PullResponse {
  PullResponse(
      {this.habits = const [],
      this.logs = const [],
      this.goals = const [],
      this.cards = const [],
      this.marks = const [],
      this.lessons = const [],
      this.serverTime});
  final List<Habit> habits;
  final List<HabitLog> logs;
  final List<Goal> goals;
  final List<Flashcard> cards;
  final List<Mark> marks;
  final List<Lesson> lessons;

  /// New cursor; null if the server had nothing and we had no cursor.
  final DateTime? serverTime;
}

/// The server, as the sync engine sees it.
abstract interface class SyncRemote {
  Future<PushResponse> push(PushRequest request);
  Future<PullResponse> pull(DateTime? since);
}

/// The local database, as the sync engine sees it.
abstract interface class SyncLocalStore {
  /// Rows with [SyncStatus.pending], oldest `updatedAt` first.
  Future<List<Habit>> pendingHabits();
  Future<List<HabitLog>> pendingLogs();
  Future<List<Goal>> pendingGoals();
  Future<List<Flashcard>> pendingCards();
  Future<List<Mark>> pendingMarks();
  Future<List<Lesson>> pendingLessons();

  /// Marks rows synced **only if** their `updatedAt` still equals the pushed
  /// one, so an edit made while the push was in flight stays pending.
  Future<void> markSynced({
    List<Habit> habits = const [],
    List<HabitLog> logs = const [],
    List<Goal> goals = const [],
    List<Flashcard> cards = const [],
    List<Mark> marks = const [],
    List<Lesson> lessons = const [],
  });

  /// Applies server records atomically using [resolveLww]. Returns how many
  /// unsynced local edits were overwritten.
  Future<int> applyRemote({
    List<Habit> habits = const [],
    List<HabitLog> logs = const [],
    List<Goal> goals = const [],
    List<Flashcard> cards = const [],
    List<Mark> marks = const [],
    List<Lesson> lessons = const [],
  });
}

/// Persists the pull cursor (the server's `server_time`).
abstract interface class SyncCursorStore {
  Future<DateTime?> read();
  Future<void> write(DateTime cursor);
}
