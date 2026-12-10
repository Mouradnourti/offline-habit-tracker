import 'package:habit_tracker/domain/models.dart';
import 'package:habit_tracker/domain/sync/conflict_resolution.dart';
import 'package:habit_tracker/domain/sync/sync_ports.dart';

DateTime t(int minutes) => DateTime.utc(2026, 1, 1, 0, minutes);

Habit habit(String id,
        {String name = 'Read',
        int updated = 0,
        SyncStatus status = SyncStatus.pending,
        DateTime? deletedAt}) =>
    Habit(
      id: id,
      name: name,
      createdAt: t(0),
      updatedAt: t(updated),
      deletedAt: deletedAt,
      syncStatus: status,
    );

HabitLog log(String id, String habitId,
        {bool completed = true,
        int updated = 0,
        SyncStatus status = SyncStatus.pending}) =>
    HabitLog(
      id: id,
      habitId: habitId,
      date: '2026-01-01',
      completed: completed,
      updatedAt: t(updated),
      syncStatus: status,
    );

Flashcard card(String id,
        {String front = 'Q',
        String back = 'A',
        int updated = 0,
        String due = '2026-01-01',
        SyncStatus status = SyncStatus.pending}) =>
    Flashcard(
      id: id,
      front: front,
      back: back,
      due: due,
      createdAt: t(0),
      updatedAt: t(updated),
      syncStatus: status,
    );

Mark mark(String id,
        {String subject = 'Math',
        double score = 15,
        double max = 20,
        int updated = 0,
        SyncStatus status = SyncStatus.pending}) =>
    Mark(
      id: id,
      subject: subject,
      score: score,
      maxScore: max,
      date: '2026-01-01',
      createdAt: t(0),
      updatedAt: t(updated),
      syncStatus: status,
    );

Lesson lesson(String id,
        {String subject = 'Math',
        int weekday = 1,
        int updated = 0,
        SyncStatus status = SyncStatus.pending}) =>
    Lesson(
      id: id,
      subject: subject,
      weekday: weekday,
      startMin: 540,
      endMin: 600,
      createdAt: t(0),
      updatedAt: t(updated),
      syncStatus: status,
    );

/// In-memory stand-in for the Drift store; uses the same [resolveLww].
class InMemoryStore implements SyncLocalStore {
  final habits = <String, Habit>{};
  final logs = <String, HabitLog>{};
  final goals = <String, Goal>{};
  final cards = <String, Flashcard>{};
  final marks = <String, Mark>{};
  final lessons = <String, Lesson>{};

  @override
  Future<List<Mark>> pendingMarks() async => (marks.values
          .where((m) => m.syncStatus == SyncStatus.pending)
          .toList()
        ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt)));

  @override
  Future<List<Lesson>> pendingLessons() async => (lessons.values
          .where((l) => l.syncStatus == SyncStatus.pending)
          .toList()
        ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt)));

  @override
  Future<List<Flashcard>> pendingCards() async => (cards.values
          .where((c) => c.syncStatus == SyncStatus.pending)
          .toList()
        ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt)));

  @override
  Future<List<Goal>> pendingGoals() async => (goals.values
          .where((g) => g.syncStatus == SyncStatus.pending)
          .toList()
        ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt)));

  @override
  Future<List<Habit>> pendingHabits() async => (habits.values
          .where((h) => h.syncStatus == SyncStatus.pending)
          .toList()
        ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt)));

  @override
  Future<List<HabitLog>> pendingLogs() async => (logs.values
          .where((l) => l.syncStatus == SyncStatus.pending)
          .toList()
        ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt)));

  @override
  Future<void> markSynced(
      {List<Habit> habits = const [],
      List<HabitLog> logs = const [],
      List<Goal> goals = const [],
      List<Flashcard> cards = const [],
      List<Mark> marks = const [],
      List<Lesson> lessons = const []}) async {
    for (final m in marks) {
      final cur = this.marks[m.id];
      if (cur != null && cur.updatedAt == m.updatedAt) {
        this.marks[m.id] = cur.copyWith(syncStatus: SyncStatus.synced);
      }
    }
    for (final l in lessons) {
      final cur = this.lessons[l.id];
      if (cur != null && cur.updatedAt == l.updatedAt) {
        this.lessons[l.id] = cur.copyWith(syncStatus: SyncStatus.synced);
      }
    }
    for (final c in cards) {
      final cur = this.cards[c.id];
      if (cur != null && cur.updatedAt == c.updatedAt) {
        this.cards[c.id] = cur.copyWith(syncStatus: SyncStatus.synced);
      }
    }
    for (final g in goals) {
      final cur = this.goals[g.id];
      if (cur != null && cur.updatedAt == g.updatedAt) {
        this.goals[g.id] = cur.copyWith(syncStatus: SyncStatus.synced);
      }
    }
    for (final h in habits) {
      final cur = this.habits[h.id];
      if (cur != null && cur.updatedAt == h.updatedAt) {
        this.habits[h.id] = cur.copyWith(syncStatus: SyncStatus.synced);
      }
    }
    for (final l in logs) {
      final cur = this.logs[l.id];
      if (cur != null && cur.updatedAt == l.updatedAt) {
        this.logs[l.id] = cur.copyWith(syncStatus: SyncStatus.synced);
      }
    }
  }

  @override
  Future<int> applyRemote(
      {List<Habit> habits = const [],
      List<HabitLog> logs = const [],
      List<Goal> goals = const [],
      List<Flashcard> cards = const [],
      List<Mark> marks = const [],
      List<Lesson> lessons = const []}) async {
    var overwritten = 0;
    for (final r in marks) {
      final res = resolveLww(local: this.marks[r.id], remote: r);
      if (res == Resolution.keepLocal) continue;
      if (res == Resolution.takeRemoteAsConflict) overwritten++;
      this.marks[r.id] = r.copyWith(syncStatus: SyncStatus.synced);
    }
    for (final r in lessons) {
      final res = resolveLww(local: this.lessons[r.id], remote: r);
      if (res == Resolution.keepLocal) continue;
      if (res == Resolution.takeRemoteAsConflict) overwritten++;
      this.lessons[r.id] = r.copyWith(syncStatus: SyncStatus.synced);
    }
    for (final r in cards) {
      final res = resolveLww(local: this.cards[r.id], remote: r);
      if (res == Resolution.keepLocal) continue;
      if (res == Resolution.takeRemoteAsConflict) overwritten++;
      this.cards[r.id] = r.copyWith(syncStatus: SyncStatus.synced);
    }
    for (final r in goals) {
      final res = resolveLww(local: this.goals[r.id], remote: r);
      if (res == Resolution.keepLocal) continue;
      if (res == Resolution.takeRemoteAsConflict) overwritten++;
      this.goals[r.id] = r.copyWith(
          syncStatus: res == Resolution.takeRemoteAsConflict
              ? SyncStatus.conflict
              : SyncStatus.synced);
    }
    for (final r in habits) {
      final res = resolveLww(local: this.habits[r.id], remote: r);
      if (res == Resolution.keepLocal) continue;
      if (res == Resolution.takeRemoteAsConflict) overwritten++;
      this.habits[r.id] = r.copyWith(
          syncStatus: res == Resolution.takeRemoteAsConflict
              ? SyncStatus.conflict
              : SyncStatus.synced);
    }
    for (final r in logs) {
      final res = resolveLww(local: this.logs[r.id], remote: r);
      if (res == Resolution.keepLocal) continue;
      if (res == Resolution.takeRemoteAsConflict) overwritten++;
      this.logs[r.id] = r.copyWith(
          syncStatus: res == Resolution.takeRemoteAsConflict
              ? SyncStatus.conflict
              : SyncStatus.synced);
    }
    return overwritten;
  }
}

class MemoryCursor implements SyncCursorStore {
  DateTime? value;
  @override
  Future<DateTime?> read() async => value;
  @override
  Future<void> write(DateTime cursor) async => value = cursor;
}

/// Mirrors the FastAPI server's rules (LWW push, server-time pull cursor).
class FakeServer implements SyncRemote {
  final habits = <String, Habit>{};
  final logs = <String, HabitLog>{};
  final goals = <String, Goal>{};
  final cards = <String, Flashcard>{};
  final marks = <String, Mark>{};
  final lessons = <String, Lesson>{};
  final _modified = <String, int>{};
  var _clock = 0;

  /// Optional hook run at the start of each push (e.g. to simulate a local
  /// edit made while the request is in flight).
  void Function()? onPush;
  Object? failNextPush;
  Object? failNextPull;
  final pushLog = <PushRequest>[];

  /// Put a record on the server as if another device had pushed it.
  void seedHabit(Habit h) {
    habits[h.id] = h.copyWith(syncStatus: SyncStatus.synced);
    _modified['h${h.id}'] = ++_clock;
  }

  DateTime _stamp(int n) => DateTime.utc(2030).add(Duration(microseconds: n));

  @override
  Future<PushResponse> push(PushRequest r) async {
    onPush?.call();
    if (failNextPush != null) {
      final e = failNextPush!;
      failNextPush = null;
      throw e;
    }
    pushLog.add(r);
    final appliedH = <String>{}, appliedL = <String>{}, rejected = <String>{};
    final appliedG = <String>{}, appliedC = <String>{};
    final cH = <Habit>[], cL = <HabitLog>[], cG = <Goal>[];
    final cC = <Flashcard>[];
    final appliedM = <String>{}, appliedLe = <String>{};
    final cM = <Mark>[], cLe = <Lesson>[];
    for (final h in r.habits) {
      final cur = habits[h.id];
      if (cur == null || h.updatedAt.isAfter(cur.updatedAt)) {
        habits[h.id] = h.copyWith(syncStatus: SyncStatus.synced);
        _modified['h${h.id}'] = ++_clock;
        appliedH.add(h.id);
      } else if (cur.sameContentAs(h)) {
        appliedH.add(h.id);
      } else {
        cH.add(cur);
      }
    }
    for (final l in r.logs) {
      if (!habits.containsKey(l.habitId)) {
        rejected.add(l.id);
        continue;
      }
      final cur = logs[l.id];
      if (cur == null || l.updatedAt.isAfter(cur.updatedAt)) {
        logs[l.id] = l.copyWith(syncStatus: SyncStatus.synced);
        _modified['l${l.id}'] = ++_clock;
        appliedL.add(l.id);
      } else if (cur.sameContentAs(l)) {
        appliedL.add(l.id);
      } else {
        cL.add(cur);
      }
    }
    for (final g in r.goals) {
      if (g.habitId != null && !habits.containsKey(g.habitId)) {
        rejected.add(g.id);
        continue;
      }
      final cur = goals[g.id];
      if (cur == null || g.updatedAt.isAfter(cur.updatedAt)) {
        goals[g.id] = g.copyWith(syncStatus: SyncStatus.synced);
        _modified['g${g.id}'] = ++_clock;
        appliedG.add(g.id);
      } else if (cur.sameContentAs(g)) {
        appliedG.add(g.id);
      } else {
        cG.add(cur);
      }
    }
    for (final c in r.cards) {
      final cur = cards[c.id];
      if (cur == null || c.updatedAt.isAfter(cur.updatedAt)) {
        cards[c.id] = c.copyWith(syncStatus: SyncStatus.synced);
        _modified['c${c.id}'] = ++_clock;
        appliedC.add(c.id);
      } else if (cur.sameContentAs(c)) {
        appliedC.add(c.id);
      } else {
        cC.add(cur);
      }
    }
    for (final m in r.marks) {
      final cur = marks[m.id];
      if (cur == null || m.updatedAt.isAfter(cur.updatedAt)) {
        marks[m.id] = m.copyWith(syncStatus: SyncStatus.synced);
        _modified['m${m.id}'] = ++_clock;
        appliedM.add(m.id);
      } else if (cur.sameContentAs(m)) {
        appliedM.add(m.id);
      } else {
        cM.add(cur);
      }
    }
    for (final l in r.lessons) {
      final cur = lessons[l.id];
      if (cur == null || l.updatedAt.isAfter(cur.updatedAt)) {
        lessons[l.id] = l.copyWith(syncStatus: SyncStatus.synced);
        _modified['e${l.id}'] = ++_clock;
        appliedLe.add(l.id);
      } else if (cur.sameContentAs(l)) {
        appliedLe.add(l.id);
      } else {
        cLe.add(cur);
      }
    }
    return PushResponse(
        appliedMarks: appliedM,
        conflictMarks: cM,
        appliedLessons: appliedLe,
        conflictLessons: cLe,
        appliedCards: appliedC,
        conflictCards: cC,
        appliedHabits: appliedH,
        appliedLogs: appliedL,
        appliedGoals: appliedG,
        conflictHabits: cH,
        conflictLogs: cL,
        conflictGoals: cG,
        rejected: rejected);
  }

  var pullCount = 0;

  @override
  Future<PullResponse> pull(DateTime? since) async {
    pullCount++;
    if (failNextPull != null) {
      final e = failNextPull!;
      failNextPull = null;
      throw e;
    }
    final s = since == null ? 0 : since.difference(_stamp(0)).inMicroseconds;
    final hs = habits.values.where((h) => _modified['h${h.id}']! > s).toList();
    final ls = logs.values.where((l) => _modified['l${l.id}']! > s).toList();
    final gs = goals.values.where((g) => _modified['g${g.id}']! > s).toList();
    final cs = cards.values.where((c) => _modified['c${c.id}']! > s).toList();
    final ms = marks.values.where((m) => _modified['m${m.id}']! > s).toList();
    final les = lessons.values.where((l) => _modified['e${l.id}']! > s).toList();
    final stamps = [
      ...ms.map((m) => _modified['m${m.id}']!),
      ...les.map((l) => _modified['e${l.id}']!),
      ...cs.map((c) => _modified['c${c.id}']!),
      ...hs.map((h) => _modified['h${h.id}']!),
      ...ls.map((l) => _modified['l${l.id}']!),
      ...gs.map((g) => _modified['g${g.id}']!),
    ];
    return PullResponse(
      habits: hs,
      logs: ls,
      goals: gs,
      cards: cs,
      marks: ms,
      lessons: les,
      serverTime: stamps.isEmpty
          ? since
          : _stamp(stamps.reduce((a, b) => a > b ? a : b)),
    );
  }
}
