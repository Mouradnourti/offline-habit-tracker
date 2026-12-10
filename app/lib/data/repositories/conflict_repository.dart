import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/models.dart';
import '../db/app_database.dart';

/// One field that differs between the user's lost edit and the server version.
class FieldDiff {
  const FieldDiff(this.label, this.mine, this.server);
  final String label;
  final String mine;
  final String server;
  bool get differs => mine != server;
}

class ConflictItem {
  const ConflictItem({
    required this.key,
    required this.kind,
    required this.recordId,
    required this.title,
    required this.fields,
    required this.mineUpdatedAt,
    required this.serverUpdatedAt,
  });
  final String key;
  final String kind; // 'habit' | 'log'
  final String recordId;
  final String title;
  final List<FieldDiff> fields;
  final DateTime mineUpdatedAt;
  final DateTime serverUpdatedAt;
}

/// Lists and resolves rows where a local edit lost last-write-wins.
///
/// The server's version is already stored locally (status `conflict`); the
/// user's lost version lives in `conflict_backups`.
class ConflictRepository {
  ConflictRepository(this._db, {DateTime Function()? now})
      : _now = now ?? (() => DateTime.now().toUtc());
  final AppDatabase _db;
  final DateTime Function() _now;

  Stream<List<ConflictItem>> watchConflicts() {
    final q = _db.select(_db.conflictBackups).join([
      leftOuterJoin(
          _db.habits,
          _db.habits.id.equalsExp(_db.conflictBackups.recordId) &
              _db.conflictBackups.kind.equals('habit')),
      leftOuterJoin(
          _db.habitLogs,
          _db.habitLogs.id.equalsExp(_db.conflictBackups.recordId) &
              _db.conflictBackups.kind.equals('log')),
      leftOuterJoin(
          _db.goals,
          _db.goals.id.equalsExp(_db.conflictBackups.recordId) &
              _db.conflictBackups.kind.equals('goal')),
    ])
      ..orderBy([OrderingTerm.asc(_db.conflictBackups.detectedAt)]);
    return q.watch().asyncMap((rows) async {
      final out = <ConflictItem>[];
      for (final r in rows) {
        final b = r.readTable(_db.conflictBackups);
        final mine = jsonDecode(b.localJson) as Map<String, dynamic>;
        if (b.kind == 'habit') {
          final cur = r.readTableOrNull(_db.habits);
          if (cur == null || cur.syncStatus != SyncStatus.conflict) continue;
          out.add(_habitItem(b, Habit.fromWire(mine), cur.toDomain()));
        } else if (b.kind == 'goal') {
          final cur = r.readTableOrNull(_db.goals);
          if (cur == null || cur.syncStatus != SyncStatus.conflict) continue;
          out.add(_goalItem(b, Goal.fromWire(mine), cur.toDomain()));
        } else {
          final cur = r.readTableOrNull(_db.habitLogs);
          if (cur == null || cur.syncStatus != SyncStatus.conflict) continue;
          final habit = await (_db.select(_db.habits)
                ..where((h) => h.id.equals(cur.habitId)))
              .getSingleOrNull();
          out.add(_logItem(
              b, HabitLog.fromWire(mine), cur.toDomain(), habit?.name ?? 'Habit'));
        }
      }
      return out;
    });
  }

  Stream<int> watchCount() => watchConflicts().map((l) => l.length);

  ConflictItem _habitItem(ConflictBackupRow b, Habit mine, Habit server) =>
      ConflictItem(
        key: b.key,
        kind: 'habit',
        recordId: b.recordId,
        title: server.name,
        mineUpdatedAt: mine.updatedAt,
        serverUpdatedAt: server.updatedAt,
        fields: [
          FieldDiff('Name', mine.name, server.name),
          FieldDiff('Description', mine.description, server.description),
          FieldDiff('Frequency', mine.frequency, server.frequency),
          FieldDiff('Deleted', mine.isDeleted ? 'yes' : 'no',
              server.isDeleted ? 'yes' : 'no'),
        ],
      );

  ConflictItem _goalItem(ConflictBackupRow b, Goal mine, Goal server) =>
      ConflictItem(
        key: b.key,
        kind: 'goal',
        recordId: b.recordId,
        title: server.title,
        mineUpdatedAt: mine.updatedAt,
        serverUpdatedAt: server.updatedAt,
        fields: [
          FieldDiff('Title', mine.title, server.title),
          FieldDiff('Target', '${mine.targetValue} ${mine.unit}'.trim(),
              '${server.targetValue} ${server.unit}'.trim()),
          FieldDiff('Deadline', mine.deadline ?? 'none', server.deadline ?? 'none'),
          FieldDiff('Deleted', mine.isDeleted ? 'yes' : 'no',
              server.isDeleted ? 'yes' : 'no'),
        ],
      );

  ConflictItem _logItem(
          ConflictBackupRow b, HabitLog mine, HabitLog server, String habit) =>
      ConflictItem(
        key: b.key,
        kind: 'log',
        recordId: b.recordId,
        title: '$habit · ${server.date}',
        mineUpdatedAt: mine.updatedAt,
        serverUpdatedAt: server.updatedAt,
        fields: [
          FieldDiff('Done', mine.completed ? 'yes' : 'no',
              server.completed ? 'yes' : 'no'),
          FieldDiff('Note', mine.note, server.note),
          FieldDiff('Deleted', mine.isDeleted ? 'yes' : 'no',
              server.isDeleted ? 'yes' : 'no'),
        ],
      );

  /// Accept the server's version: nothing to push, just clear the marker.
  Future<void> keepServer(ConflictItem c) => _db.transaction(() async {
        if (c.kind == 'habit') {
          await (_db.update(_db.habits)..where((h) => h.id.equals(c.recordId)))
              .write(const HabitsCompanion(syncStatus: Value(SyncStatus.synced)));
        } else if (c.kind == 'goal') {
          await (_db.update(_db.goals)..where((g) => g.id.equals(c.recordId)))
              .write(const GoalsCompanion(syncStatus: Value(SyncStatus.synced)));
        } else {
          await (_db.update(_db.habitLogs)
                ..where((l) => l.id.equals(c.recordId)))
              .write(
                  const HabitLogsCompanion(syncStatus: Value(SyncStatus.synced)));
        }
        await _drop(c.key);
      });

  /// Restore the user's version as a brand-new edit. It is stamped newer than
  /// the server's row so it wins last-write-wins on the next push.
  Future<void> keepMine(ConflictItem c) => _db.transaction(() async {
        final b = await (_db.select(_db.conflictBackups)
              ..where((x) => x.key.equals(c.key)))
            .getSingleOrNull();
        if (b == null) return;
        final mine = jsonDecode(b.localJson) as Map<String, dynamic>;
        var stamp = _now();
        final floor = c.serverUpdatedAt.add(const Duration(milliseconds: 1));
        if (stamp.isBefore(floor)) stamp = floor;
        if (c.kind == 'habit') {
          final h = Habit.fromWire(mine);
          await _db.into(_db.habits).insertOnConflictUpdate(
              h.copyWith(updatedAt: stamp).toCompanion(SyncStatus.pending));
        } else if (c.kind == 'goal') {
          final g = Goal.fromWire(mine);
          await _db.into(_db.goals).insertOnConflictUpdate(
              g.copyWith(updatedAt: stamp).toCompanion(SyncStatus.pending));
        } else {
          final l = HabitLog.fromWire(mine);
          await _db.into(_db.habitLogs).insertOnConflictUpdate(
              l.copyWith(updatedAt: stamp).toCompanion(SyncStatus.pending));
        }
        await _drop(c.key);
      });

  Future<void> _drop(String key) =>
      (_db.delete(_db.conflictBackups)..where((b) => b.key.equals(key))).go();
}
