import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../domain/models.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Habits, HabitLogs, ConflictBackups, Goals, Cards, Marks, Lessons])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// On-device database file.
  AppDatabase.onDevice()
      : super(driftDatabase(
          name: 'habit_tracker',
          // Web: sqlite compiled to WebAssembly, stored in the browser (IndexedDB/OPFS).
          web: DriftWebOptions(
            sqlite3Wasm: Uri.parse('sqlite3.wasm'),
            driftWorker: Uri.parse('drift_worker.js'),
          ),
        ));

  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) async {
          if (from < 2) await m.createTable(conflictBackups);
          if (from < 3) {
            await m.addColumn(habits, habits.kind);
            await m.addColumn(habits, habits.target);
            await m.addColumn(habits, habits.unit);
            await m.addColumn(habits, habits.category);
            await m.addColumn(habits, habits.icon);
            await m.addColumn(habits, habits.sortOrder);
            await m.addColumn(habits, habits.archivedAt);
            await m.addColumn(habitLogs, habitLogs.value);
            await m.addColumn(habitLogs, habitLogs.skipped);
            await m.createTable(goals);
          }
          if (from < 4) await m.addColumn(habits, habits.afterHabitId);
          if (from < 5) await m.createTable(cards);
          if (from < 6) {
            await m.createTable(marks);
            await m.createTable(lessons);
          }
        },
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
        kind: kind,
        target: target,
        unit: unit,
        category: category,
        icon: icon,
        sortOrder: sortOrder,
        archivedAt: archivedAt?.toUtc(),
        afterHabitId: afterHabitId,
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
        value: value,
        skipped: skipped,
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
        kind: Value(kind),
        target: Value(target),
        unit: Value(unit),
        category: Value(category),
        icon: Value(icon),
        sortOrder: Value(sortOrder),
        archivedAt: Value(archivedAt?.toUtc()),
        afterHabitId: Value(afterHabitId),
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
        value: Value(value),
        skipped: Value(skipped),
        updatedAt: Value(updatedAt.toUtc()),
        deletedAt: Value(deletedAt?.toUtc()),
        syncStatus: Value(status ?? syncStatus),
      );
}

extension GoalRowX on GoalRow {
  Goal toDomain() => Goal(
        id: id,
        habitId: habitId,
        title: title,
        unit: unit,
        targetValue: targetValue,
        deadline: deadline,
        createdAt: createdAt.toUtc(),
        updatedAt: updatedAt.toUtc(),
        deletedAt: deletedAt?.toUtc(),
        syncStatus: syncStatus,
      );
}

extension GoalX on Goal {
  GoalsCompanion toCompanion([SyncStatus? status]) => GoalsCompanion(
        id: Value(id),
        habitId: Value(habitId),
        title: Value(title),
        unit: Value(unit),
        targetValue: Value(targetValue),
        deadline: Value(deadline),
        createdAt: Value(createdAt.toUtc()),
        updatedAt: Value(updatedAt.toUtc()),
        deletedAt: Value(deletedAt?.toUtc()),
        syncStatus: Value(status ?? syncStatus),
      );
}

extension CardRowX on CardRow {
  Flashcard toDomain() => Flashcard(
        id: id,
        deck: deck,
        front: front,
        back: back,
        ease: ease,
        intervalDays: intervalDays,
        reps: reps,
        lapses: lapses,
        due: due,
        createdAt: createdAt.toUtc(),
        updatedAt: updatedAt.toUtc(),
        deletedAt: deletedAt?.toUtc(),
        syncStatus: syncStatus,
      );
}

extension FlashcardX on Flashcard {
  CardsCompanion toCompanion([SyncStatus? status]) => CardsCompanion(
        id: Value(id),
        deck: Value(deck),
        front: Value(front),
        back: Value(back),
        ease: Value(ease),
        intervalDays: Value(intervalDays),
        reps: Value(reps),
        lapses: Value(lapses),
        due: Value(due),
        createdAt: Value(createdAt.toUtc()),
        updatedAt: Value(updatedAt.toUtc()),
        deletedAt: Value(deletedAt?.toUtc()),
        syncStatus: Value(status ?? syncStatus),
      );
}

extension MarkRowX on MarkRow {
  Mark toDomain() => Mark(
        id: id,
        subject: subject,
        title: title,
        score: score,
        maxScore: maxScore,
        weight: weight,
        date: date,
        createdAt: createdAt.toUtc(),
        updatedAt: updatedAt.toUtc(),
        deletedAt: deletedAt?.toUtc(),
        syncStatus: syncStatus,
      );
}

extension MarkX on Mark {
  MarksCompanion toCompanion([SyncStatus? status]) => MarksCompanion(
        id: Value(id),
        subject: Value(subject),
        title: Value(title),
        score: Value(score),
        maxScore: Value(maxScore),
        weight: Value(weight),
        date: Value(date),
        createdAt: Value(createdAt.toUtc()),
        updatedAt: Value(updatedAt.toUtc()),
        deletedAt: Value(deletedAt?.toUtc()),
        syncStatus: Value(status ?? syncStatus),
      );
}

extension LessonRowX on LessonRow {
  Lesson toDomain() => Lesson(
        id: id,
        subject: subject,
        weekday: weekday,
        startMin: startMin,
        endMin: endMin,
        room: room,
        createdAt: createdAt.toUtc(),
        updatedAt: updatedAt.toUtc(),
        deletedAt: deletedAt?.toUtc(),
        syncStatus: syncStatus,
      );
}

extension LessonX on Lesson {
  LessonsCompanion toCompanion([SyncStatus? status]) => LessonsCompanion(
        id: Value(id),
        subject: Value(subject),
        weekday: Value(weekday),
        startMin: Value(startMin),
        endMin: Value(endMin),
        room: Value(room),
        createdAt: Value(createdAt.toUtc()),
        updatedAt: Value(updatedAt.toUtc()),
        deletedAt: Value(deletedAt?.toUtc()),
        syncStatus: Value(status ?? syncStatus),
      );
}
