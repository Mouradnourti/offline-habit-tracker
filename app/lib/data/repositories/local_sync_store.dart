import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/models.dart';
import '../../domain/sync/conflict_resolution.dart';
import '../../domain/sync/sync_ports.dart';
import '../db/app_database.dart';

/// Drift implementation of the sync engine's local port.
class LocalSyncStore implements SyncLocalStore {
  LocalSyncStore(this._db);
  final AppDatabase _db;

  @override
  Future<List<Habit>> pendingHabits() async {
    final rows = await (_db.select(_db.habits)
          ..where((h) => h.syncStatus.equals(SyncStatus.pending.index))
          ..orderBy([(h) => OrderingTerm.asc(h.updatedAt)]))
        .get();
    return rows.map((r) => r.toDomain()).toList();
  }

  @override
  Future<List<HabitLog>> pendingLogs() async {
    final rows = await (_db.select(_db.habitLogs)
          ..where((l) => l.syncStatus.equals(SyncStatus.pending.index))
          ..orderBy([(l) => OrderingTerm.asc(l.updatedAt)]))
        .get();
    return rows.map((r) => r.toDomain()).toList();
  }

  @override
  Future<List<Goal>> pendingGoals() async {
    final rows = await (_db.select(_db.goals)
          ..where((g) => g.syncStatus.equals(SyncStatus.pending.index))
          ..orderBy([(g) => OrderingTerm.asc(g.updatedAt)]))
        .get();
    return rows.map((r) => r.toDomain()).toList();
  }

  @override
  Future<List<Flashcard>> pendingCards() async {
    final rows = await (_db.select(_db.cards)
          ..where((c) => c.syncStatus.equals(SyncStatus.pending.index))
          ..orderBy([(c) => OrderingTerm.asc(c.updatedAt)]))
        .get();
    return rows.map((r) => r.toDomain()).toList();
  }

  @override
  Future<List<Mark>> pendingMarks() async {
    final rows = await (_db.select(_db.marks)
          ..where((m) => m.syncStatus.equals(SyncStatus.pending.index))
          ..orderBy([(m) => OrderingTerm.asc(m.updatedAt)]))
        .get();
    return rows.map((r) => r.toDomain()).toList();
  }

  @override
  Future<List<Lesson>> pendingLessons() async {
    final rows = await (_db.select(_db.lessons)
          ..where((l) => l.syncStatus.equals(SyncStatus.pending.index))
          ..orderBy([(l) => OrderingTerm.asc(l.updatedAt)]))
        .get();
    return rows.map((r) => r.toDomain()).toList();
  }

  @override
  Future<void> markSynced({
    List<Habit> habits = const [],
    List<HabitLog> logs = const [],
    List<Goal> goals = const [],
    List<Flashcard> cards = const [],
    List<Mark> marks = const [],
    List<Lesson> lessons = const [],
  }) =>
      _db.transaction(() async {
        for (final h in habits) {
          // Only if untouched since we read it; otherwise it stays pending.
          await (_db.update(_db.habits)
                ..where((r) =>
                    r.id.equals(h.id) & r.updatedAt.equals(h.updatedAt.toUtc())))
              .write(const HabitsCompanion(syncStatus: Value(SyncStatus.synced)));
        }
        for (final l in logs) {
          await (_db.update(_db.habitLogs)
                ..where((r) =>
                    r.id.equals(l.id) & r.updatedAt.equals(l.updatedAt.toUtc())))
              .write(
                  const HabitLogsCompanion(syncStatus: Value(SyncStatus.synced)));
        }
        for (final g in goals) {
          await (_db.update(_db.goals)
                ..where((r) =>
                    r.id.equals(g.id) & r.updatedAt.equals(g.updatedAt.toUtc())))
              .write(const GoalsCompanion(syncStatus: Value(SyncStatus.synced)));
        }
        for (final c in cards) {
          await (_db.update(_db.cards)
                ..where((r) =>
                    r.id.equals(c.id) & r.updatedAt.equals(c.updatedAt.toUtc())))
              .write(const CardsCompanion(syncStatus: Value(SyncStatus.synced)));
        }
        for (final m in marks) {
          await (_db.update(_db.marks)
                ..where((r) =>
                    r.id.equals(m.id) & r.updatedAt.equals(m.updatedAt.toUtc())))
              .write(const MarksCompanion(syncStatus: Value(SyncStatus.synced)));
        }
        for (final l in lessons) {
          await (_db.update(_db.lessons)
                ..where((r) =>
                    r.id.equals(l.id) & r.updatedAt.equals(l.updatedAt.toUtc())))
              .write(const LessonsCompanion(syncStatus: Value(SyncStatus.synced)));
        }
      });

  @override
  Future<int> applyRemote({
    List<Habit> habits = const [],
    List<HabitLog> logs = const [],
    List<Goal> goals = const [],
    List<Flashcard> cards = const [],
    List<Mark> marks = const [],
    List<Lesson> lessons = const [],
  }) =>
      _db.transaction(() async {
        var overwritten = 0;
        for (final remote in habits) {
          final row = await (_db.select(_db.habits)
                ..where((h) => h.id.equals(remote.id)))
              .getSingleOrNull();
          final res = resolveLww(local: row?.toDomain(), remote: remote);
          if (res == Resolution.keepLocal) continue;
          if (res == Resolution.takeRemoteAsConflict) {
            overwritten++;
            await _backup('habit', remote.id, row!.toDomain().toWire());
          } else {
            await _dropBackup('habit', remote.id);
          }
          await _db.into(_db.habits).insertOnConflictUpdate(remote.toCompanion(
              res == Resolution.takeRemoteAsConflict
                  ? SyncStatus.conflict
                  : SyncStatus.synced));
        }
        for (final remote in logs) {
          final row = await (_db.select(_db.habitLogs)
                ..where((l) => l.id.equals(remote.id)))
              .getSingleOrNull();
          final res = resolveLww(local: row?.toDomain(), remote: remote);
          if (res == Resolution.keepLocal) continue;
          if (res == Resolution.takeRemoteAsConflict) {
            overwritten++;
            await _backup('log', remote.id, row!.toDomain().toWire());
          } else {
            await _dropBackup('log', remote.id);
          }
          await _db.into(_db.habitLogs).insertOnConflictUpdate(
              remote.toCompanion(res == Resolution.takeRemoteAsConflict
                  ? SyncStatus.conflict
                  : SyncStatus.synced));
        }
        for (final remote in goals) {
          final row = await (_db.select(_db.goals)
                ..where((g) => g.id.equals(remote.id)))
              .getSingleOrNull();
          final res = resolveLww(local: row?.toDomain(), remote: remote);
          if (res == Resolution.keepLocal) continue;
          if (res == Resolution.takeRemoteAsConflict) {
            overwritten++;
            await _backup('goal', remote.id, row!.toDomain().toWire());
          } else {
            await _dropBackup('goal', remote.id);
          }
          await _db.into(_db.goals).insertOnConflictUpdate(remote.toCompanion(
              res == Resolution.takeRemoteAsConflict
                  ? SyncStatus.conflict
                  : SyncStatus.synced));
        }
        // Cards: last-write-wins like everything else, but a losing local review
        // is simply replaced (no restore screen; review state isn't worth one).
        for (final remote in cards) {
          final row = await (_db.select(_db.cards)
                ..where((c) => c.id.equals(remote.id)))
              .getSingleOrNull();
          final res = resolveLww(local: row?.toDomain(), remote: remote);
          if (res == Resolution.keepLocal) continue;
          if (res == Resolution.takeRemoteAsConflict) overwritten++;
          await _db
              .into(_db.cards)
              .insertOnConflictUpdate(remote.toCompanion(SyncStatus.synced));
        }
        // Marks and lessons: last-write-wins; a losing local edit is replaced.
        for (final remote in marks) {
          final row = await (_db.select(_db.marks)
                ..where((m) => m.id.equals(remote.id)))
              .getSingleOrNull();
          final res = resolveLww(local: row?.toDomain(), remote: remote);
          if (res == Resolution.keepLocal) continue;
          if (res == Resolution.takeRemoteAsConflict) overwritten++;
          await _db
              .into(_db.marks)
              .insertOnConflictUpdate(remote.toCompanion(SyncStatus.synced));
        }
        for (final remote in lessons) {
          final row = await (_db.select(_db.lessons)
                ..where((l) => l.id.equals(remote.id)))
              .getSingleOrNull();
          final res = resolveLww(local: row?.toDomain(), remote: remote);
          if (res == Resolution.keepLocal) continue;
          if (res == Resolution.takeRemoteAsConflict) overwritten++;
          await _db
              .into(_db.lessons)
              .insertOnConflictUpdate(remote.toCompanion(SyncStatus.synced));
        }
        return overwritten;
      });

  Future<void> _backup(String kind, String id, Map<String, Object?> wire) =>
      _db.into(_db.conflictBackups).insertOnConflictUpdate(
            ConflictBackupsCompanion.insert(
              key: '$kind:$id',
              kind: kind,
              recordId: id,
              localJson: jsonEncode(wire),
              detectedAt: DateTime.now().toUtc(),
            ),
          );

  Future<void> _dropBackup(String kind, String id) => (_db.delete(
          _db.conflictBackups)
        ..where((b) => b.key.equals('$kind:$id')))
      .go();
}
