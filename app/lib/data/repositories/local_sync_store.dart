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
  Future<void> markSynced({
    List<Habit> habits = const [],
    List<HabitLog> logs = const [],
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
      });

  @override
  Future<int> applyRemote({
    List<Habit> habits = const [],
    List<HabitLog> logs = const [],
  }) =>
      _db.transaction(() async {
        var overwritten = 0;
        for (final remote in habits) {
          final row = await (_db.select(_db.habits)
                ..where((h) => h.id.equals(remote.id)))
              .getSingleOrNull();
          final res = resolveLww(local: row?.toDomain(), remote: remote);
          if (res == Resolution.keepLocal) continue;
          if (res == Resolution.takeRemoteAsConflict) overwritten++;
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
          if (res == Resolution.takeRemoteAsConflict) overwritten++;
          await _db.into(_db.habitLogs).insertOnConflictUpdate(
              remote.toCompanion(res == Resolution.takeRemoteAsConflict
                  ? SyncStatus.conflict
                  : SyncStatus.synced));
        }
        return overwritten;
      });
}
