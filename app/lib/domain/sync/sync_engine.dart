import '../models.dart';
import 'sync_ports.dart';

class SyncReport {
  const SyncReport({
    this.pushed = 0,
    this.pulled = 0,
    this.overwrittenLocalEdits = 0,
    this.rejected = 0,
  });
  final int pushed;
  final int pulled;

  /// Local edits that lost last-write-wins.
  final int overwrittenLocalEdits;

  /// Records the server refused; they stay pending locally.
  final int rejected;

  @override
  String toString() =>
      'SyncReport(pushed: $pushed, pulled: $pulled, overwritten: $overwrittenLocalEdits, rejected: $rejected)';
}

/// One sync cycle: push local pending changes, then pull remote changes.
///
/// No Flutter, Drift or HTTP imports: depends only on the ports in
/// `sync_ports.dart`, so it is tested with in-memory fakes.
///
/// Guarantees:
///  * Local data is never deleted by a failed sync. Rows are marked synced
///    only after the server acknowledged exactly that version.
///  * Pushes go oldest-first, habits, then logs, goals, cards, marks and lessons, in chunks, so progress is
///    kept if a later chunk fails.
///  * The pull cursor advances only after the pulled data has been applied.
class SyncEngine {
  SyncEngine({
    required this.store,
    required this.remote,
    required this.cursor,
    this.batchSize = 100,
  });

  final SyncLocalStore store;
  final SyncRemote remote;
  final SyncCursorStore cursor;
  final int batchSize;

  Future<SyncReport> run() async {
    var pushed = 0, overwritten = 0, rejected = 0;

    // ---- push ----
    final habits = await store.pendingHabits();
    final logs = await store.pendingLogs();
    final goals = await store.pendingGoals();
    final cards = await store.pendingCards();
    final marks = await store.pendingMarks();
    final lessons = await store.pendingLessons();

    for (final chunk in _chunks(habits)) {
      final res = await remote.push(PushRequest(habits: chunk));
      final ok = chunk.where((h) => res.appliedHabits.contains(h.id)).toList();
      await store.markSynced(habits: ok);
      pushed += ok.length;
      rejected += chunk.where((h) => res.rejected.contains(h.id)).length;
      overwritten += await store.applyRemote(habits: res.conflictHabits);
    }
    for (final chunk in _chunks(logs)) {
      final res = await remote.push(PushRequest(logs: chunk));
      final ok = chunk.where((l) => res.appliedLogs.contains(l.id)).toList();
      await store.markSynced(logs: ok);
      pushed += ok.length;
      rejected += chunk.where((l) => res.rejected.contains(l.id)).length;
      overwritten += await store.applyRemote(logs: res.conflictLogs);
    }
    for (final chunk in _chunks(goals)) {
      final res = await remote.push(PushRequest(goals: chunk));
      final ok = chunk.where((g) => res.appliedGoals.contains(g.id)).toList();
      await store.markSynced(goals: ok);
      pushed += ok.length;
      rejected += chunk.where((g) => res.rejected.contains(g.id)).length;
      overwritten += await store.applyRemote(goals: res.conflictGoals);
    }

    for (final chunk in _chunks(cards)) {
      final res = await remote.push(PushRequest(cards: chunk));
      final ok = chunk.where((c) => res.appliedCards.contains(c.id)).toList();
      await store.markSynced(cards: ok);
      pushed += ok.length;
      rejected += chunk.where((c) => res.rejected.contains(c.id)).length;
      overwritten += await store.applyRemote(cards: res.conflictCards);
    }

    for (final chunk in _chunks(marks)) {
      final res = await remote.push(PushRequest(marks: chunk));
      final ok = chunk.where((m) => res.appliedMarks.contains(m.id)).toList();
      await store.markSynced(marks: ok);
      pushed += ok.length;
      rejected += chunk.where((m) => res.rejected.contains(m.id)).length;
      overwritten += await store.applyRemote(marks: res.conflictMarks);
    }
    for (final chunk in _chunks(lessons)) {
      final res = await remote.push(PushRequest(lessons: chunk));
      final ok = chunk.where((l) => res.appliedLessons.contains(l.id)).toList();
      await store.markSynced(lessons: ok);
      pushed += ok.length;
      rejected += chunk.where((l) => res.rejected.contains(l.id)).length;
      overwritten += await store.applyRemote(lessons: res.conflictLessons);
    }

    // ---- pull ----
    final since = await cursor.read();
    final pull = await remote.pull(since);
    overwritten += await store.applyRemote(
        habits: pull.habits,
        logs: pull.logs,
        goals: pull.goals,
        cards: pull.cards,
        marks: pull.marks,
        lessons: pull.lessons);
    final next = pull.serverTime;
    if (next != null) await cursor.write(next);

    return SyncReport(
      pushed: pushed,
      pulled: pull.habits.length +
          pull.logs.length +
          pull.goals.length +
          pull.cards.length +
          pull.marks.length +
          pull.lessons.length,
      overwrittenLocalEdits: overwritten,
      rejected: rejected,
    );
  }

  Iterable<List<T>> _chunks<T extends SyncRecord>(List<T> items) sync* {
    for (var i = 0; i < items.length; i += batchSize) {
      yield items.sublist(
          i, i + batchSize > items.length ? items.length : i + batchSize);
    }
  }
}
