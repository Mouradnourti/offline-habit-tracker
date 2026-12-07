import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models.dart';
import '../db/app_database.dart';

const _logNamespace = '6ba7b810-9dad-11d1-80b4-00c04fd430c8'; // Namespace.url

/// Deterministic log id: the same habit+day always maps to the same id on every
/// device, so two offline devices can never create duplicate logs.
String logIdFor(String habitId, String date) =>
    const Uuid().v5(_logNamespace, 'habit-log:$habitId:$date');

/// All UI reads and writes go through here, against Drift only (zero network).
/// Every write stamps `updatedAt` and sets [SyncStatus.pending].
class HabitRepository {
  HabitRepository(this._db, {DateTime Function()? now})
      : _now = now ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final DateTime Function() _now;

  // ---- reads (reactive) ----

  Stream<List<Habit>> watchHabits() {
    final q = _db.select(_db.habits)
      ..where((h) => h.deletedAt.isNull())
      ..orderBy([(h) => OrderingTerm.asc(h.createdAt)]);
    return q.watch().map((rows) => rows.map((r) => r.toDomain()).toList());
  }

  Stream<List<HabitLog>> watchLogs() {
    final q = _db.select(_db.habitLogs)..where((l) => l.deletedAt.isNull());
    return q.watch().map((rows) => rows.map((r) => r.toDomain()).toList());
  }

  /// Rows waiting to be pushed (habits + logs), as a live count.
  Stream<int> watchPendingCount() => _db
      .customSelect(
        'SELECT (SELECT COUNT(*) FROM habits WHERE sync_status = ?) + '
        '(SELECT COUNT(*) FROM habit_logs WHERE sync_status = ?) AS c',
        variables: [
          Variable.withInt(SyncStatus.pending.index),
          Variable.withInt(SyncStatus.pending.index),
        ],
        readsFrom: {_db.habits, _db.habitLogs},
      )
      .watchSingle()
      .map((r) => r.read<int>('c'));
  Future<Habit?> getHabit(String id) async {
    final row = await (_db.select(_db.habits)..where((h) => h.id.equals(id)))
        .getSingleOrNull();
    return row?.toDomain();
  }

  // ---- writes ----

  Future<Habit> createHabit({
    required String name,
    String description = '',
    String frequency = 'daily',
    int color = 0,
  }) async {
    final now = _now();
    final habit = Habit(
      id: const Uuid().v4(),
      name: name.trim(),
      description: description.trim(),
      frequency: frequency,
      color: color,
      createdAt: now,
      updatedAt: now,
    );
    await _db.into(_db.habits).insert(habit.toCompanion(SyncStatus.pending));
    return habit;
  }

  Future<void> updateHabit(Habit habit) async {
    final updated = habit.copyWith(
      name: habit.name.trim(),
      description: habit.description.trim(),
      updatedAt: _now(),
    );
    await (_db.update(_db.habits)..where((h) => h.id.equals(habit.id)))
        .write(updated.toCompanion(SyncStatus.pending));
  }

  /// Soft delete: the row stays so the deletion can sync. Its logs are
  /// soft-deleted too.
  Future<void> deleteHabit(String habitId) => _db.transaction(() async {
        final now = _now();
        await (_db.update(_db.habits)..where((h) => h.id.equals(habitId)))
            .write(HabitsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
          syncStatus: const Value(SyncStatus.pending),
        ));
        await (_db.update(_db.habitLogs)
              ..where((l) => l.habitId.equals(habitId) & l.deletedAt.isNull()))
            .write(HabitLogsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
          syncStatus: const Value(SyncStatus.pending),
        ));
      });

  /// Create or update the log for [habitId] on [date] ('yyyy-MM-dd').
  Future<void> setLog({
    required String habitId,
    required String date,
    required bool completed,
    String? note,
  }) async {
    final id = logIdFor(habitId, date);
    final existing = await (_db.select(_db.habitLogs)
          ..where((l) => l.id.equals(id)))
        .getSingleOrNull();
    final log = HabitLog(
      id: id,
      habitId: habitId,
      date: date,
      completed: completed,
      note: note ?? existing?.note ?? '',
      updatedAt: _now(),
      deletedAt: null, // writing a log un-deletes it
    );
    await _db
        .into(_db.habitLogs)
        .insertOnConflictUpdate(log.toCompanion(SyncStatus.pending));
  }
}

