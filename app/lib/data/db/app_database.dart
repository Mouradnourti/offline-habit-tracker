import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../domain/models.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Habits, HabitLogs])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// On-device database file.
  AppDatabase.onDevice() : super(driftDatabase(name: 'habit_tracker'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}

// ---- row <-> domain mapping ----

extension HabitRowX on HabitRow {
  Habit toDomain() => Habit(
        id: id,
        name: name,
        description: description,
        frequency: frequency,
        color: color,
        createdAt: createdAt.toUtc(),
        updatedAt: updatedAt.toUtc(),
        deletedAt: deletedAt?.toUtc(),
        syncStatus: syncStatus,
      );
}

extension HabitLogRowX on HabitLogRow {
  HabitLog toDomain() => HabitLog(
        id: id,
        habitId: habitId,
        date: date,
        completed: completed,
        note: note,
        updatedAt: updatedAt.toUtc(),
        deletedAt: deletedAt?.toUtc(),
        syncStatus: syncStatus,
      );
}

extension HabitX on Habit {
  HabitsCompanion toCompanion([SyncStatus? status]) => HabitsCompanion(
        id: Value(id),
        name: Value(name),
        description: Value(description),
        frequency: Value(frequency),
        color: Value(color),
        createdAt: Value(createdAt.toUtc()),
        updatedAt: Value(updatedAt.toUtc()),
        deletedAt: Value(deletedAt?.toUtc()),
        syncStatus: Value(status ?? syncStatus),
      );
}

extension HabitLogX on HabitLog {
  HabitLogsCompanion toCompanion([SyncStatus? status]) => HabitLogsCompanion(
        id: Value(id),
        habitId: Value(habitId),
        date: Value(date),
        completed: Value(completed),
        note: Value(note),
        updatedAt: Value(updatedAt.toUtc()),
        deletedAt: Value(deletedAt?.toUtc()),
        syncStatus: Value(status ?? syncStatus),
      );
}
