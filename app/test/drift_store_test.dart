import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/data/db/app_database.dart';
import 'package:habit_tracker/data/repositories/habit_repository.dart';
import 'package:habit_tracker/data/repositories/local_sync_store.dart';
import 'package:habit_tracker/domain/models.dart';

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

  test('writes are local and pending; log id is deterministic', () async {
    final h = await repo.createHabit(name: '  Read  ');
    expect(h.name, 'Read');
    await repo.setLog(habitId: h.id, date: '2026-01-02', completed: true);
    await repo.setLog(habitId: h.id, date: '2026-01-02', completed: false, note: 'n');
    final logs = await store.pendingLogs();
    expect(logs.length, 1); // same habit+day -> same row
    expect(logs.single.completed, isFalse);
    expect(logs.single.note, 'n');
    expect(logs.single.id, logIdFor(h.id, '2026-01-02'));
    expect((await store.pendingHabits()).length, 1);
    expect(await repo.watchPendingCount().first, 2);
  });

  test('microsecond precision survives a round trip (needed for LWW)', () async {
    final remote = habit('h1').copyWith(updatedAt: DateTime.utc(2026, 1, 1, 0, 0, 0, 123, 456));
    await store.applyRemote(habits: [remote]);
    final got = (await repo.getHabit('h1'))!;
    expect(got.updatedAt, remote.updatedAt);
  });

  test('markSynced only applies if the row was not edited meanwhile', () async {
    final h = await repo.createHabit(name: 'A');
    final snapshot = (await store.pendingHabits()).single;
    await repo.updateHabit(h.copyWith(name: 'B')); // edit "during" the push
    await store.markSynced(habits: [snapshot]);
    expect((await store.pendingHabits()).single.name, 'B'); // still pending
  });

  test('markSynced clears pending when untouched', () async {
    await repo.createHabit(name: 'A');
    await store.markSynced(habits: await store.pendingHabits());
    expect(await store.pendingHabits(), isEmpty);
    expect(await repo.watchPendingCount().first, 0);
  });

  test('soft delete keeps rows, hides them, and queues them for sync', () async {
    final h = await repo.createHabit(name: 'A');
    await repo.setLog(habitId: h.id, date: '2026-01-02', completed: true);
    await store.markSynced(
        habits: await store.pendingHabits(), logs: await store.pendingLogs());
    await repo.deleteHabit(h.id);
    expect(await repo.watchHabits().first, isEmpty);
    expect(await repo.watchLogs().first, isEmpty);
    final ph = await store.pendingHabits();
    expect(ph.single.isDeleted, isTrue);
    expect((await store.pendingLogs()).single.isDeleted, isTrue);
  });

  test('applyRemote: newer remote overwrites pending local and flags conflict', () async {
    final h = await repo.createHabit(name: 'Local'); // updatedAt = clock+1s
    final remote = Habit(
      id: h.id,
      name: 'Remote',
      createdAt: h.createdAt,
      updatedAt: h.updatedAt.add(const Duration(minutes: 5)),
      syncStatus: SyncStatus.synced,
    );
    final overwritten = await store.applyRemote(habits: [remote]);
    expect(overwritten, 1);
    final row = (await repo.getHabit(h.id))!;
    expect(row.name, 'Remote');
    expect(row.syncStatus, SyncStatus.conflict);
  });

  test('applyRemote: older remote does not clobber a pending local edit', () async {
    final h = await repo.createHabit(name: 'Local');
    final remote = Habit(
      id: h.id,
      name: 'Stale',
      createdAt: h.createdAt,
      updatedAt: h.updatedAt.subtract(const Duration(minutes: 5)),
      syncStatus: SyncStatus.synced,
    );
    await store.applyRemote(habits: [remote]);
    final row = (await repo.getHabit(h.id))!;
    expect(row.name, 'Local');
    expect(row.syncStatus, SyncStatus.pending);
  });
}
