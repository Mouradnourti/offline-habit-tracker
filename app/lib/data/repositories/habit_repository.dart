import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/assignments.dart';
import '../../domain/challenges.dart';
import '../../domain/mood.dart';
import '../../domain/models.dart';
import '../../domain/srs.dart';
import '../../domain/school.dart';
import '../../domain/stats.dart' show addDays, dateKey, parseDateKey;
import '../db/app_database.dart';

const _logNamespace = '6ba7b810-9dad-11d1-80b4-00c04fd430c8'; // Namespace.url

/// Deterministic log id: the same habit+day always maps to the same id on every
/// device, so two offline devices can never create duplicate logs.
String logIdFor(String habitId, String date) =>
    const Uuid().v5(_logNamespace, 'habit-log:$habitId:$date');

/// Id of the hidden system habit that holds mood entries (same on every device).
final moodHabitId = const Uuid().v5(_logNamespace, 'system:mood');

/// All UI reads and writes go through here, against Drift only (zero network).
/// Every write stamps `updatedAt` and sets [SyncStatus.pending].
class HabitRepository {
  HabitRepository(this._db, {DateTime Function()? now})
      : _now = now ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final DateTime Function() _now;

  /// Restores an export made by the app. Existing ids are never overwritten
  /// (the device copy wins); new rows are stored as pending so they sync.
  /// Throws [FormatException] on anything that is not a valid backup.
  Future<({int habits, int logs, int goals, int cards})> importBackup(String json) async {
    final Object? root;
    try {
      root = jsonDecode(json);
    } on FormatException {
      throw const FormatException('Not valid JSON');
    }
    if (root is! Map || root['habits'] is! List || root['logs'] is! List) {
      throw const FormatException('Not a Habit Tracker backup');
    }
    final habits = [
      for (final h in root['habits'] as List)
        Habit.fromWire((h as Map).cast<String, dynamic>())
    ];
    final logs = [
      for (final l in root['logs'] as List)
        HabitLog.fromWire((l as Map).cast<String, dynamic>())
    ];
    // Goals (incl. exams) and cards are optional so older backups still load.
    final goals = [
      for (final g in (root['goals'] as List? ?? const []))
        Goal.fromWire((g as Map).cast<String, dynamic>())
    ];
    final cards = [
      for (final c in (root['cards'] as List? ?? const []))
        Flashcard.fromWire((c as Map).cast<String, dynamic>())
    ];
    final marks = [
      for (final m in (root['marks'] as List? ?? const []))
        Mark.fromWire((m as Map).cast<String, dynamic>())
    ];
    final lessons = [
      for (final l in (root['lessons'] as List? ?? const []))
        Lesson.fromWire((l as Map).cast<String, dynamic>())
    ];
    var nh = 0, nl = 0, ng = 0, nc = 0;
    await _db.transaction(() async {
      for (final h in habits) {
        final have = await (_db.select(_db.habits)
              ..where((r) => r.id.equals(h.id)))
            .getSingleOrNull();
        if (have != null) continue;
        await _db.into(_db.habits).insert(h.toCompanion(SyncStatus.pending));
        nh++;
      }
      for (final l in logs) {
        final have = await (_db.select(_db.habitLogs)
              ..where((r) => r.id.equals(l.id)))
            .getSingleOrNull();
        if (have != null) continue;
        await _db.into(_db.habitLogs).insert(l.toCompanion(SyncStatus.pending));
        nl++;
      }
      for (final g in goals) {
        final have = await (_db.select(_db.goals)
              ..where((r) => r.id.equals(g.id)))
            .getSingleOrNull();
        if (have != null) continue;
        await _db.into(_db.goals).insert(g.toCompanion(SyncStatus.pending));
        ng++;
      }
      for (final c in cards) {
        final have = await (_db.select(_db.cards)
              ..where((r) => r.id.equals(c.id)))
            .getSingleOrNull();
        if (have != null) continue;
        await _db.into(_db.cards).insert(c.toCompanion(SyncStatus.pending));
        nc++;
      }
      for (final m in marks) {
        final have = await (_db.select(_db.marks)
              ..where((r) => r.id.equals(m.id)))
            .getSingleOrNull();
        if (have != null) continue;
        await _db.into(_db.marks).insert(m.toCompanion(SyncStatus.pending));
      }
      for (final l in lessons) {
        final have = await (_db.select(_db.lessons)
              ..where((r) => r.id.equals(l.id)))
            .getSingleOrNull();
        if (have != null) continue;
        await _db.into(_db.lessons).insert(l.toCompanion(SyncStatus.pending));
      }
    });
    return (habits: nh, logs: nl, goals: ng, cards: nc);
  }

  // ---- reads (reactive) ----

  Stream<List<Habit>> watchHabits() {
    final q = _db.select(_db.habits)
      ..where((h) =>
          h.deletedAt.isNull() &
          h.archivedAt.isNull() &
          h.category.equals(moodCategory).not())
      ..orderBy([
        (h) => OrderingTerm.asc(h.sortOrder),
        (h) => OrderingTerm.asc(h.createdAt),
      ]);
    return q.watch().map((rows) => rows.map((r) => r.toDomain()).toList());
  }

  Stream<List<Habit>> watchArchived() {
    final q = _db.select(_db.habits)
      ..where((h) =>
          h.deletedAt.isNull() &
          h.archivedAt.isNotNull() &
          h.category.equals(moodCategory).not())
      ..orderBy([(h) => OrderingTerm.asc(h.name)]);
    return q.watch().map((rows) => rows.map((r) => r.toDomain()).toList());
  }

  Stream<List<Goal>> watchGoals() {
    final q = _db.select(_db.goals)
      ..where((g) => g.deletedAt.isNull())
      ..orderBy([(g) => OrderingTerm.asc(g.createdAt)]);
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
        '(SELECT COUNT(*) FROM habit_logs WHERE sync_status = ?) + '
        '(SELECT COUNT(*) FROM goals WHERE sync_status = ?) + '
        '(SELECT COUNT(*) FROM cards WHERE sync_status = ?) + '
        '(SELECT COUNT(*) FROM marks WHERE sync_status = ?) + '
        '(SELECT COUNT(*) FROM lessons WHERE sync_status = ?) AS c',
        variables: [
          Variable.withInt(SyncStatus.pending.index),
          Variable.withInt(SyncStatus.pending.index),
          Variable.withInt(SyncStatus.pending.index),
          Variable.withInt(SyncStatus.pending.index),
          Variable.withInt(SyncStatus.pending.index),
          Variable.withInt(SyncStatus.pending.index),
        ],
        readsFrom: {
          _db.habits,
          _db.habitLogs,
          _db.goals,
          _db.cards,
          _db.marks,
          _db.lessons,
        },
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
    String kind = HabitKind.check,
    int target = 1,
    String unit = '',
    String category = '',
    String icon = '',
    String? afterHabitId,
  }) async {
    final now = _now();
    final maxOrder = await (_db.selectOnly(_db.habits)
          ..addColumns([_db.habits.sortOrder.max()]))
        .map((r) => r.read(_db.habits.sortOrder.max()))
        .getSingleOrNull();
    final habit = Habit(
      id: const Uuid().v4(),
      name: name.trim(),
      description: description.trim(),
      frequency: frequency,
      color: color,
      kind: kind,
      target: kind == HabitKind.check ? 1 : target.clamp(1, 100000),
      unit: unit.trim(),
      category: category.trim(),
      icon: icon.trim(),
      afterHabitId: afterHabitId,
      sortOrder: (maxOrder ?? -1) + 1,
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
      unit: habit.unit.trim(),
      category: habit.category.trim(),
      icon: habit.icon.trim(),
      updatedAt: _now(),
    );
    await (_db.update(_db.habits)..where((h) => h.id.equals(habit.id)))
        .write(updated.toCompanion(SyncStatus.pending));
  }

  /// Soft delete: the row stays so the deletion can sync. Its logs are
  /// soft-deleted too.
  Future<DateTime> deleteHabit(String habitId) => _db.transaction(() async {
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
        return now;
      });

  /// Undo [deleteHabit]: brings back the habit and exactly the logs that were
  /// deleted with it ([deletedAt] is the value `deleteHabit` returned).
  Future<void> restoreHabit(String habitId, DateTime deletedAt) =>
      _db.transaction(() async {
        final now = _now();
        await (_db.update(_db.habits)..where((h) => h.id.equals(habitId)))
            .write(HabitsCompanion(
          deletedAt: const Value(null),
          updatedAt: Value(now),
          syncStatus: const Value(SyncStatus.pending),
        ));
        await (_db.update(_db.habitLogs)
              ..where((l) =>
                  l.habitId.equals(habitId) &
                  l.deletedAt.equals(deletedAt.toUtc())))
            .write(HabitLogsCompanion(
          deletedAt: const Value(null),
          updatedAt: Value(now),
          syncStatus: const Value(SyncStatus.pending),
        ));
      });

  Future<void> restoreGoal(String goalId) =>
      (_db.update(_db.goals)..where((g) => g.id.equals(goalId))).write(
          GoalsCompanion(
              deletedAt: const Value(null),
              updatedAt: Value(_now()),
              syncStatus: const Value(SyncStatus.pending)));

  Future<void> setArchived(String habitId, bool archived) async {
    final h = await getHabit(habitId);
    if (h == null) return;
    final now = _now();
    await (_db.update(_db.habits)..where((r) => r.id.equals(habitId))).write(
        h
            .copyWith(
                updatedAt: now,
                archivedAt: archived ? now : null,
                clearArchivedAt: !archived)
            .toCompanion(SyncStatus.pending));
  }

  /// Persist a new order. Only habits whose position changed are re-stamped,
  /// so reordering one item does not rewrite (and re-sync) the whole list.
  Future<void> reorder(List<String> orderedIds) => _db.transaction(() async {
        for (var i = 0; i < orderedIds.length; i++) {
          final h = await getHabit(orderedIds[i]);
          if (h == null || h.sortOrder == i) continue;
          await (_db.update(_db.habits)
                ..where((r) => r.id.equals(h.id)))
              .write(h
                  .copyWith(sortOrder: i, updatedAt: _now())
                  .toCompanion(SyncStatus.pending));
        }
      });

  /// Set the amount for a count/duration habit on [date]. The day is complete
  /// when it reaches the habit's target.
  Future<void> setValue({
    required String habitId,
    required String date,
    required int value,
  }) async {
    final habit = await getHabit(habitId);
    if (habit == null) return;
    final v = value < 0 ? 0 : value;
    await _writeLog(habitId, date,
        completed: v >= habit.target, value: v, skipped: false);
  }

  /// Add to today's amount (used by the focus timer and the +1 button).
  Future<void> addValue({
    required String habitId,
    required String date,
    required int delta,
  }) async {
    final id = logIdFor(habitId, date);
    final row = await (_db.select(_db.habitLogs)..where((l) => l.id.equals(id)))
        .getSingleOrNull();
    final current = (row == null || row.deletedAt != null) ? 0 : row.value;
    await setValue(habitId: habitId, date: date, value: current + delta);
  }

  /// Excuse a day: it neither counts nor breaks the streak.
  Future<void> setSkipped({
    required String habitId,
    required String date,
    required bool skipped,
  }) =>
      _writeLog(habitId, date,
          completed: false, value: skipped ? 0 : null, skipped: skipped);

  /// Vacation mode: excuse every habit in [habitIds] on every day in [dates].
  /// A day the habit was already completed is left alone, so real check-ins
  /// are never overwritten. Returns how many days were excused.
  Future<int> skipDays({
    required List<String> habitIds,
    required List<String> dates,
  }) async {
    var n = 0;
    for (final h in habitIds) {
      for (final d in dates) {
        final row = await (_db.select(_db.habitLogs)
              ..where((l) => l.id.equals(logIdFor(h, d))))
            .getSingleOrNull();
        if (row != null && row.deletedAt == null && (row.completed || row.value > 0)) {
          continue;
        }
        await setSkipped(habitId: h, date: d, skipped: true);
        n++;
      }
    }
    return n;
  }

  Future<void> setNote({
    required String habitId,
    required String date,
    required String note,
  }) async {
    final id = logIdFor(habitId, date);
    final row = await (_db.select(_db.habitLogs)..where((l) => l.id.equals(id)))
        .getSingleOrNull();
    await _writeLog(habitId, date,
        completed: row?.completed ?? false,
        value: row?.value,
        skipped: row?.skipped ?? false,
        note: note);
  }

  Future<void> _writeLog(
    String habitId,
    String date, {
    required bool completed,
    int? value,
    required bool skipped,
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
      value: value ?? existing?.value ?? 0,
      skipped: skipped,
      updatedAt: _now(),
      deletedAt: null,
    );
    await _db
        .into(_db.habitLogs)
        .insertOnConflictUpdate(log.toCompanion(SyncStatus.pending));
  }

  // ---- mood ----

  /// Records today's mood (1..5). Creates the hidden mood habit on first use.
  Future<void> setMood(String date, int mood) async {
    if (mood < 1 || mood > 5) throw ArgumentError.value(mood, 'mood', '1..5');
    final have = await (_db.select(_db.habits)
          ..where((h) => h.id.equals(moodHabitId)))
        .getSingleOrNull();
    if (have == null) {
      final t = _now();
      await _db.into(_db.habits).insert(Habit(
            id: moodHabitId,
            name: 'Mood',
            kind: HabitKind.count,
            target: 5,
            category: moodCategory,
            createdAt: t,
            updatedAt: t,
          ).toCompanion(SyncStatus.pending));
    }
    await _writeLog(moodHabitId, date,
        completed: true, value: mood, skipped: false);
  }

  // ---- goals ----

  Future<Goal> createGoal({
    required String title,
    String? habitId,
    String unit = '',
    required int targetValue,
    String? deadline,
  }) async {
    final now = _now();
    final goal = Goal(
      id: const Uuid().v4(),
      habitId: habitId,
      title: title.trim(),
      unit: unit.trim(),
      targetValue: targetValue.clamp(1, 10000000),
      deadline: deadline,
      createdAt: now,
      updatedAt: now,
    );
    await _db.into(_db.goals).insert(goal.toCompanion(SyncStatus.pending));
    return goal;
  }

  Future<void> updateGoal(Goal goal) =>
      (_db.update(_db.goals)..where((g) => g.id.equals(goal.id))).write(goal
          .copyWith(title: goal.title.trim(), updatedAt: _now())
          .toCompanion(SyncStatus.pending));

  Future<void> deleteGoal(String goalId) {
    final now = _now();
    return (_db.update(_db.goals)..where((g) => g.id.equals(goalId))).write(
        GoalsCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
            syncStatus: const Value(SyncStatus.pending)));
  }

  // ---- assignments (stored as goals, see domain/assignments.dart) ----

  Future<Goal> createAssignment({
    required String subject,
    required String task,
    int priority = 2,
    required String due,
  }) =>
      createGoal(
        title: encodeAssignmentTitle(subject, task),
        unit: assignmentUnit,
        targetValue: priority.clamp(1, 3),
        deadline: due,
      );

  Future<void> updateAssignment(
    Goal goal, {
    required String subject,
    required String task,
    required int priority,
    required String due,
  }) =>
      updateGoal(goal.copyWith(
        title: encodeAssignmentTitle(subject, task),
        targetValue: priority.clamp(1, 3),
        deadline: due,
      ));

  Future<void> setAssignmentDone(Goal goal, bool done) =>
      updateGoal(goal.copyWith(unit: done ? assignmentDoneUnit : assignmentUnit));

  // ---- marks (grades) ----

  Stream<List<Mark>> watchMarks() {
    final q = _db.select(_db.marks)
      ..where((m) => m.deletedAt.isNull())
      ..orderBy([(m) => OrderingTerm.desc(m.date), (m) => OrderingTerm.desc(m.createdAt)]);
    return q.watch().map((rows) => rows.map((r) => r.toDomain()).toList());
  }

  Future<Mark> createMark({
    required String subject,
    String title = '',
    required double score,
    double maxScore = 100,
    int weight = 1,
    required String date,
  }) async {
    final now = _now();
    final mark = Mark(
      id: const Uuid().v4(),
      subject: subject.trim(),
      title: title.trim(),
      score: score,
      maxScore: maxScore <= 0 ? 100 : maxScore,
      weight: weight.clamp(1, 100),
      date: date,
      createdAt: now,
      updatedAt: now,
    );
    await _db.into(_db.marks).insert(mark.toCompanion(SyncStatus.pending));
    return mark;
  }

  Future<void> updateMark(Mark mark) =>
      (_db.update(_db.marks)..where((m) => m.id.equals(mark.id))).write(mark
          .copyWith(
              subject: mark.subject.trim(),
              title: mark.title.trim(),
              weight: mark.weight.clamp(1, 100),
              updatedAt: _now())
          .toCompanion(SyncStatus.pending));

  Future<void> deleteMark(String id) {
    final now = _now();
    return (_db.update(_db.marks)..where((m) => m.id.equals(id))).write(
        MarksCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
            syncStatus: const Value(SyncStatus.pending)));
  }

  // ---- timetable ----

  Stream<List<Lesson>> watchLessons() {
    final q = _db.select(_db.lessons)
      ..where((l) => l.deletedAt.isNull())
      ..orderBy([(l) => OrderingTerm.asc(l.weekday), (l) => OrderingTerm.asc(l.startMin)]);
    return q.watch().map((rows) => rows.map((r) => r.toDomain()).toList());
  }

  /// Throws [ArgumentError] if the end is not after the start, or if the class
  /// overlaps another one on the same day.
  Future<Lesson> createLesson({
    required String subject,
    required int weekday,
    required int startMin,
    required int endMin,
    String room = '',
  }) async {
    await _checkLesson(null, weekday, startMin, endMin);
    final now = _now();
    final lesson = Lesson(
      id: const Uuid().v4(),
      subject: subject.trim(),
      weekday: weekday,
      startMin: startMin,
      endMin: endMin,
      room: room.trim(),
      createdAt: now,
      updatedAt: now,
    );
    await _db.into(_db.lessons).insert(lesson.toCompanion(SyncStatus.pending));
    return lesson;
  }

  Future<void> updateLesson(Lesson lesson) async {
    await _checkLesson(lesson.id, lesson.weekday, lesson.startMin, lesson.endMin);
    await (_db.update(_db.lessons)..where((l) => l.id.equals(lesson.id))).write(
        lesson
            .copyWith(
                subject: lesson.subject.trim(),
                room: lesson.room.trim(),
                updatedAt: _now())
            .toCompanion(SyncStatus.pending));
  }

  Future<void> deleteLesson(String id) {
    final now = _now();
    return (_db.update(_db.lessons)..where((l) => l.id.equals(id))).write(
        LessonsCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
            syncStatus: const Value(SyncStatus.pending)));
  }

  Future<void> _checkLesson(String? ignoreId, int weekday, int start, int end) async {
    if (weekday < 1 || weekday > 7 || start < 0 || end > 24 * 60 || end <= start) {
      throw ArgumentError('The class must end after it starts.');
    }
    final others = await (_db.select(_db.lessons)
          ..where((l) => l.deletedAt.isNull() & l.weekday.equals(weekday)))
        .get();
    final probe = LessonSlot(
        id: ignoreId ?? '', subject: '', weekday: weekday, startMin: start, endMin: end);
    for (final o in others) {
      if (o.id == ignoreId) continue;
      if (slotsOverlap(
          probe,
          LessonSlot(
              id: o.id,
              subject: o.subject,
              weekday: o.weekday,
              startMin: o.startMin,
              endMin: o.endMin))) {
        throw ArgumentError('This overlaps ${o.subject}.');
      }
    }
  }

  // ---- flashcards ----

  Stream<List<Flashcard>> watchCards() {
    final q = _db.select(_db.cards)
      ..where((c) => c.deletedAt.isNull())
      ..orderBy([(c) => OrderingTerm.asc(c.createdAt)]);
    return q.watch().map((rows) => rows.map((r) => r.toDomain()).toList());
  }

  Future<Flashcard> createCard({
    required String front,
    required String back,
    String deck = '',
  }) async {
    final now = _now();
    final card = Flashcard(
      id: const Uuid().v4(),
      deck: deck.trim(),
      front: front.trim(),
      back: back.trim(),
      due: dateKey(now.toLocal()),
      createdAt: now,
      updatedAt: now,
    );
    await _db.into(_db.cards).insert(card.toCompanion(SyncStatus.pending));
    return card;
  }

  Future<void> updateCard(Flashcard card) =>
      (_db.update(_db.cards)..where((c) => c.id.equals(card.id))).write(card
          .copyWith(
              deck: card.deck.trim(),
              front: card.front.trim(),
              back: card.back.trim(),
              updatedAt: _now())
          .toCompanion(SyncStatus.pending));

  Future<void> deleteCard(String id) {
    final now = _now();
    return (_db.update(_db.cards)..where((c) => c.id.equals(id))).write(
        CardsCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
            syncStatus: const Value(SyncStatus.pending)));
  }

  /// Adds many cards at once (CSV import). Returns how many were created.
  Future<int> importCards(List<({String deck, String front, String back})> drafts) =>
      _db.transaction(() async {
        for (final d in drafts) {
          final now = _now();
          final card = Flashcard(
            id: const Uuid().v4(),
            deck: d.deck.trim(),
            front: d.front.trim(),
            back: d.back.trim(),
            due: dateKey(now.toLocal()),
            createdAt: now,
            updatedAt: now,
          );
          await _db.into(_db.cards).insert(card.toCompanion(SyncStatus.pending));
        }
        return drafts.length;
      });

  /// Records an answer and moves the card's next review date.
  Future<void> reviewCard(String id, Grade grade, {String? today}) async {
    final row =
        await (_db.select(_db.cards)..where((c) => c.id.equals(id))).getSingleOrNull();
    if (row == null || row.deletedAt != null) return;
    final card = row.toDomain();
    final next = schedule(
      CardSchedule(
          ease: card.ease,
          intervalDays: card.intervalDays,
          reps: card.reps,
          lapses: card.lapses,
          due: card.due),
      grade,
      today ?? dateKey(_now().toLocal()),
    );
    await (_db.update(_db.cards)..where((c) => c.id.equals(id))).write(card
        .copyWith(
            ease: next.ease,
            intervalDays: next.intervalDays,
            reps: next.reps,
            lapses: next.lapses,
            due: next.due,
            updatedAt: _now())
        .toCompanion(SyncStatus.pending));
  }

  /// Starts a challenge today: creates its habit and a goal that tracks the
  /// days. Returns the goal.
  Future<Goal> startChallenge(ChallengeTemplate t, {String? today}) async {
    final start = today ?? dateKey(_now().toLocal());
    final habit = await createHabit(
      name: t.habitName,
      kind: t.kind,
      target: t.target,
      unit: t.unit,
      category: t.category,
      color: t.color,
      icon: t.emoji,
    );
    final end = dateKey(addDays(parseDateKey(start), t.days - 1));
    return createGoal(
      title: t.title,
      habitId: habit.id,
      unit: challengeUnit,
      targetValue: t.days,
      deadline: end,
    );
  }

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
      value: existing?.value ?? 0,
      skipped: false,
      updatedAt: _now(),
      deletedAt: null, // writing a log un-deletes it
    );
    await _db
        .into(_db.habitLogs)
        .insertOnConflictUpdate(log.toCompanion(SyncStatus.pending));
  }
}

