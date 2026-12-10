import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/data/db/app_database.dart';
import 'package:habit_tracker/data/repositories/habit_repository.dart';
import 'package:habit_tracker/data/repositories/local_sync_store.dart';
import 'package:habit_tracker/domain/models.dart';
import 'package:habit_tracker/domain/sync/sync_engine.dart';

import 'support/fakes.dart';

void main() {
  late AppDatabase db;
  late HabitRepository repo;
  late LocalSyncStore store;
  var clock = DateTime.utc(2026, 1, 1);
  DateTime tick() => clock = clock.add(const Duration(seconds: 1));

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = HabitRepository(db, now: tick);
    store = LocalSyncStore(db);
  });
  tearDown(() => db.close());

  test('count habit completes when the daily value reaches the target', () async {
    final h = await repo.createHabit(
        name: 'Water', kind: HabitKind.count, target: 8, unit: 'glasses');
    await repo.addValue(habitId: h.id, date: '2026-01-02', delta: 5);
    var log = (await store.pendingLogs()).single;
    expect(log.value, 5);
    expect(log.completed, isFalse);
    await repo.addValue(habitId: h.id, date: '2026-01-02', delta: 3);
    log = (await store.pendingLogs()).single;
    expect(log.value, 8);
    expect(log.completed, isTrue);
    await repo.addValue(habitId: h.id, date: '2026-01-02', delta: -100);
    expect((await store.pendingLogs()).single.value, 0); // never negative
  });

  test('skipping a day clears completion; note edits keep value and skip', () async {
    final h = await repo.createHabit(name: 'Run');
    await repo.setLog(habitId: h.id, date: '2026-01-02', completed: true);
    await repo.setSkipped(habitId: h.id, date: '2026-01-02', skipped: true);
    var log = (await store.pendingLogs()).single;
    expect(log.skipped, isTrue);
    expect(log.completed, isFalse);
    await repo.setNote(habitId: h.id, date: '2026-01-02', note: 'rest day');
    log = (await store.pendingLogs()).single;
    expect(log.note, 'rest day');
    expect(log.skipped, isTrue);
  });

  test('archive hides a habit from the active list and keeps it', () async {
    final h = await repo.createHabit(name: 'Old');
    await repo.setArchived(h.id, true);
    expect(await repo.watchHabits().first, isEmpty);
    expect((await repo.watchArchived().first).single.id, h.id);
    await repo.setArchived(h.id, false);
    expect((await repo.watchHabits().first).single.id, h.id);
    expect((await repo.getHabit(h.id))!.archivedAt, isNull);
  });

  test('reorder only re-stamps habits whose position changed', () async {
    final a = await repo.createHabit(name: 'A');
    final b = await repo.createHabit(name: 'B');
    final c = await repo.createHabit(name: 'C');
    await store.markSynced(habits: await store.pendingHabits());
    await repo.reorder([c.id, a.id, b.id]);
    expect([for (final h in await repo.watchHabits().first) h.name],
        ['C', 'A', 'B']);
    final pending = {for (final h in await store.pendingHabits()) h.id};
    expect(pending, {c.id, a.id, b.id}); // all three moved here
    await store.markSynced(habits: await store.pendingHabits());
    await repo.reorder([c.id, a.id, b.id]); // same order again
    expect(await store.pendingHabits(), isEmpty);
  });

  test('goals: create, edit, soft delete are local and pending', () async {
    final h = await repo.createHabit(name: 'Study');
    final g = await repo.createGoal(
        title: '100 hours', habitId: h.id, targetValue: 6000, unit: 'min');
    expect((await store.pendingGoals()).single.id, g.id);
    await repo.updateGoal(g.copyWith(targetValue: 7000));
    expect((await store.pendingGoals()).single.targetValue, 7000);
    await repo.deleteGoal(g.id);
    expect(await repo.watchGoals().first, isEmpty);
    expect((await store.pendingGoals()).single.isDeleted, isTrue);
  });

  test('new fields survive sync between two devices', () async {
    final server = FakeServer();
    final a = InMemoryStore(), b = InMemoryStore();
    final ea = SyncEngine(store: a, remote: server, cursor: MemoryCursor());
    final eb = SyncEngine(store: b, remote: server, cursor: MemoryCursor());
    a.habits['h1'] = habit('h1').copyWith(
        kind: HabitKind.duration, target: 45, category: 'Study', sortOrder: 2);
    a.logs['l1'] = log('l1', 'h1').copyWith(value: 50, skipped: false);
    a.goals['g1'] = Goal(
        id: 'g1',
        habitId: 'h1',
        title: '100h',
        targetValue: 100,
        createdAt: t(0),
        updatedAt: t(1));
    await ea.run();
    await eb.run();
    expect(b.habits['h1']!.kind, HabitKind.duration);
    expect(b.habits['h1']!.category, 'Study');
    expect(b.logs['l1']!.value, 50);
    expect(b.goals['g1']!.title, '100h');
    expect(a.goals['g1']!.syncStatus, SyncStatus.synced);
  });

  test('goal edited on two devices: newest wins on both', () async {
    final server = FakeServer();
    final a = InMemoryStore(), b = InMemoryStore();
    final ea = SyncEngine(store: a, remote: server, cursor: MemoryCursor());
    final eb = SyncEngine(store: b, remote: server, cursor: MemoryCursor());
    Goal g(String title, int u) => Goal(
        id: 'g1', title: title, createdAt: t(0), updatedAt: t(u));
    a.goals['g1'] = g('A', 1);
    await ea.run();
    await eb.run();
    a.goals['g1'] = g('A2', 5); // earlier edit, offline
    b.goals['g1'] = g('B2', 9); // later edit
    await eb.run();
    await ea.run();
    await eb.run();
    expect(a.goals['g1']!.title, 'B2');
    expect(b.goals['g1']!.title, 'B2');
    expect(server.goals['g1']!.title, 'B2');
  });

  test('undo delete restores the habit and only the logs deleted with it', () async {
    final h = await repo.createHabit(name: 'Read');
    await repo.setLog(habitId: h.id, date: '2026-01-02', completed: true);
    final at = await repo.deleteHabit(h.id);
    expect(await repo.watchHabits().first, isEmpty);
    expect(await repo.watchLogs().first, isEmpty);
    await repo.restoreHabit(h.id, at);
    expect((await repo.watchHabits().first).single.id, h.id);
    expect((await repo.watchLogs().first).single.completed, isTrue);
    expect((await store.pendingHabits()).single.deletedAt, isNull);
  });

  test('undo goal delete', () async {
    final g = await repo.createGoal(title: 'G', targetValue: 3);
    await repo.deleteGoal(g.id);
    await repo.restoreGoal(g.id);
    expect((await repo.watchGoals().first).single.id, g.id);
  });

  test('wire format round-trips and tolerates old payloads', () {
    final h = Habit.fromWire({
      'id': 'x',
      'name': 'Old client',
      'created_at': '2026-01-01T00:00:00Z',
      'updated_at': '2026-01-01T00:00:00Z',
    });
    expect(h.kind, HabitKind.check);
    expect(h.target, 1);
    expect(h.archivedAt, isNull);
    final again = Habit.fromWire(
        habit('h1').copyWith(kind: HabitKind.count, target: 3, icon: '📚').toWire());
    expect(again.kind, HabitKind.count);
    expect(again.icon, '📚');
  });

  test('backup export restores onto a fresh device and is idempotent', () async {
    final h = await repo.createHabit(name: 'Read');
    await repo.setLog(habitId: h.id, date: '2026-01-01', completed: true);
    final json = jsonEncode({
      'habits': [for (final x in await repo.watchHabits().first) x.toWire()],
      'logs': [
        for (final l in await db.select(db.habitLogs).get()) l.toDomain().toWire()
      ],
    });
    final db2 = AppDatabase(NativeDatabase.memory());
    addTearDown(db2.close);
    final repo2 = HabitRepository(db2, now: tick);
    final first = await repo2.importBackup(json);
    expect((first.habits, first.logs), (1, 1));
    final again = await repo2.importBackup(json);
    expect((again.habits, again.logs), (0, 0));
    expect((await repo2.watchHabits().first).single.name, 'Read');
    expect(await LocalSyncStore(db2).pendingHabits(), hasLength(1));
    expect(() => repo2.importBackup('{"nope":1}'), throwsFormatException);
    expect(() => repo2.importBackup('not json'), throwsFormatException);
  });

  test('habit stacking: anchor survives edit, sync wire and clearing', () async {
    final a = await repo.createHabit(name: 'Coffee');
    final b = await repo.createHabit(name: 'Read', afterHabitId: a.id);
    expect(Habit.fromWire(b.toWire()).afterHabitId, a.id);
    final read = (await repo.watchHabits().first).firstWhere((h) => h.id == b.id);
    expect(read.afterHabitId, a.id);
    await repo.updateHabit(read.copyWith(clearAfter: true));
    final after = (await repo.watchHabits().first).firstWhere((h) => h.id == b.id);
    expect(after.afterHabitId, isNull);
    // old payloads without the field still parse
    final old = Map<String, dynamic>.from(b.toWire())..remove('after_habit_id');
    expect(Habit.fromWire(old).afterHabitId, isNull);
  });
}
