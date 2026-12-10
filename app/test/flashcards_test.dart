import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/data/db/app_database.dart';
import 'package:habit_tracker/data/repositories/habit_repository.dart';
import 'package:habit_tracker/data/repositories/local_sync_store.dart';
import 'package:habit_tracker/domain/models.dart';
import 'package:habit_tracker/domain/srs.dart';
import 'package:habit_tracker/domain/sync/sync_engine.dart';

import 'support/fakes.dart';

void main() {
  late AppDatabase db;
  late HabitRepository repo;
  var clock = DateTime.utc(2026, 1, 1, 12);
  DateTime tick() => clock = clock.add(const Duration(seconds: 1));

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = HabitRepository(db, now: tick);
  });
  tearDown(() => db.close());

  test('a new card is stored pending and due today', () async {
    final c = await repo.createCard(front: ' Q ', back: ' A ', deck: ' Bio ');
    final all = await repo.watchCards().first;
    expect(all, hasLength(1));
    expect(all.first.front, 'Q');
    expect(all.first.deck, 'Bio');
    expect(all.first.syncStatus, SyncStatus.pending);
    expect(all.first.due, c.due);
  });

  test('reviewing moves the due date and keeps the card pending', () async {
    final c = await repo.createCard(front: 'Q', back: 'A');
    await repo.reviewCard(c.id, Grade.good, today: '2026-02-01');
    final a = (await repo.watchCards().first).single;
    expect(a.due, '2026-02-02');
    expect(a.reps, 1);
    await repo.reviewCard(c.id, Grade.good, today: '2026-02-02');
    final b = (await repo.watchCards().first).single;
    expect(b.due, '2026-02-05'); // 3 days
    expect(b.updatedAt.isAfter(a.updatedAt), isTrue);
  });

  test('deleted cards disappear from the list but sync as soft deletes', () async {
    final c = await repo.createCard(front: 'Q', back: 'A');
    await repo.deleteCard(c.id);
    expect(await repo.watchCards().first, isEmpty);
    final pending = await LocalSyncStore(db).pendingCards();
    expect(pending.single.isDeleted, isTrue);
    // reviewing a deleted card does nothing
    await repo.reviewCard(c.id, Grade.easy, today: '2026-02-01');
    expect((await LocalSyncStore(db).pendingCards()).single.reps, 0);
  });

  test('cards sync through the real Drift store and arrive on another device', () async {
    final server = FakeServer();
    final c = await repo.createCard(front: 'Capital of Peru', back: 'Lima', deck: 'Geo');
    await SyncEngine(
            store: LocalSyncStore(db), remote: server, cursor: MemoryCursor())
        .run();
    expect(server.cards[c.id]!.back, 'Lima');
    expect((await repo.watchCards().first).single.syncStatus, SyncStatus.synced);

    final db2 = AppDatabase(NativeDatabase.memory());
    addTearDown(db2.close);
    await SyncEngine(
            store: LocalSyncStore(db2), remote: server, cursor: MemoryCursor())
        .run();
    final other = (await HabitRepository(db2).watchCards().first).single;
    expect(other.front, 'Capital of Peru');
    expect(other.deck, 'Geo');
  });

  test('an exam is a goal with unit exam and counts toward pending sync', () async {
    final h = await repo.createHabit(
        name: 'Study', kind: HabitKind.duration, target: 30, unit: 'min');
    await repo.createGoal(
        title: 'Chemistry',
        habitId: h.id,
        unit: 'exam',
        targetValue: 600,
        deadline: '2026-06-01');
    final goals = await repo.watchGoals().first;
    expect(goals.single.unit, 'exam');
    expect(await repo.watchPendingCount().first, greaterThanOrEqualTo(2));
  });

  test('backup carries cards and exams and restores them once', () async {
    final h = await repo.createHabit(
        name: 'Study', kind: HabitKind.duration, target: 30, unit: 'min');
    final g = await repo.createGoal(
        title: 'Chem', habitId: h.id, unit: 'exam', targetValue: 600, deadline: '2026-06-01');
    final c = await repo.createCard(front: 'Q', back: 'A', deck: 'Bio');
    final json = jsonEncode({
      'habits': [h.toWire()],
      'logs': <Object>[],
      'goals': [g.toWire()],
      'cards': [c.toWire()],
    });

    final db2 = AppDatabase(NativeDatabase.memory());
    addTearDown(db2.close);
    final repo2 = HabitRepository(db2);
    final r = await repo2.importBackup(json);
    expect((r.habits, r.goals, r.cards), (1, 1, 1));
    expect((await repo2.watchCards().first).single.deck, 'Bio');
    final again = await repo2.importBackup(json);
    expect((again.habits, again.goals, again.cards), (0, 0, 0));

    // An old backup without goals/cards still loads.
    final old = await repo2.importBackup(jsonEncode({'habits': [], 'logs': []}));
    expect(old.cards, 0);
  });

  test('importCards creates pending cards in one go', () async {
    final n = await repo.importCards([
      (deck: 'Geo', front: 'Peru', back: 'Lima'),
      (deck: 'Geo', front: 'Chile', back: 'Santiago'),
    ]);
    expect(n, 2);
    final all = await repo.watchCards().first;
    expect(all.map((c) => c.front), ['Peru', 'Chile']);
    expect(all.every((c) => c.syncStatus == SyncStatus.pending), isTrue);
  });
}

