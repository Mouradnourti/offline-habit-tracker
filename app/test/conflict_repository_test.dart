import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/data/db/app_database.dart';
import 'package:habit_tracker/data/repositories/conflict_repository.dart';
import 'package:habit_tracker/data/repositories/habit_repository.dart';
import 'package:habit_tracker/data/repositories/local_sync_store.dart';
import 'package:habit_tracker/domain/models.dart';


void main() {
  late AppDatabase db;
  late HabitRepository repo;
  late LocalSyncStore store;
  late ConflictRepository conflicts;
  var clock = DateTime.utc(2026, 1, 1);
  DateTime tick() => clock = clock.add(const Duration(seconds: 1));

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = HabitRepository(db, now: tick);
    store = LocalSyncStore(db);
    conflicts = ConflictRepository(db, now: tick);
  });
  tearDown(() => db.close());

  /// A local edit (pending) that loses to a newer server version.
  Future<Habit> makeConflict() async {
    final h = await repo.createHabit(name: 'Mine');
    final local = (await repo.getHabit(h.id))!;
    final remote = local.copyWith(
      name: 'Theirs',
      updatedAt: local.updatedAt.add(const Duration(hours: 1)),
    );
    await store.applyRemote(habits: [remote]);
    return local;
  }

  test('losing a pending edit records a conflict with both versions', () async {
    final local = await makeConflict();
    final list = await conflicts.watchConflicts().first;
    expect(list, hasLength(1));
    final name = list.single.fields.firstWhere((f) => f.label == 'Name');
    expect(name.mine, 'Mine');
    expect(name.server, 'Theirs');
    expect((await repo.getHabit(local.id))!.syncStatus, SyncStatus.conflict);
  });

  test('keep newer clears the conflict and queues nothing', () async {
    final local = await makeConflict();
    final c = (await conflicts.watchConflicts().first).single;
    await conflicts.keepServer(c);
    final h = (await repo.getHabit(local.id))!;
    expect(h.name, 'Theirs');
    expect(h.syncStatus, SyncStatus.synced);
    expect(await conflicts.watchConflicts().first, isEmpty);
    expect(await store.pendingHabits(), isEmpty);
  });

  test('restore mine re-queues the old edit, newer than the server row',
      () async {
    final local = await makeConflict();
    final c = (await conflicts.watchConflicts().first).single;
    await conflicts.keepMine(c);
    final h = (await repo.getHabit(local.id))!;
    expect(h.name, 'Mine');
    expect(h.syncStatus, SyncStatus.pending);
    expect(h.updatedAt.isAfter(c.serverUpdatedAt), isTrue);
    expect(await conflicts.watchConflicts().first, isEmpty);
  });

  test('a later clean server update removes the stale conflict', () async {
    final local = await makeConflict();
    final conflicted = (await repo.getHabit(local.id))!;
    await store.applyRemote(habits: [
      conflicted.copyWith(
          name: 'Even newer',
          updatedAt: conflicted.updatedAt.add(const Duration(hours: 1)))
    ]);
    expect(await conflicts.watchConflicts().first, isEmpty);
  });

  test('goal conflicts can be reviewed and restored', () async {
    final g = await repo.createGoal(title: 'Mine', targetValue: 5);
    final local = (await repo.watchGoals().first).single;
    await store.applyRemote(goals: [
      local.copyWith(
          title: 'Theirs',
          updatedAt: local.updatedAt.add(const Duration(hours: 1)))
    ]);
    final c = (await conflicts.watchConflicts().first).single;
    expect(c.kind, 'goal');
    expect(c.fields.firstWhere((f) => f.label == 'Title').mine, 'Mine');
    await conflicts.keepMine(c);
    final back = (await repo.watchGoals().first).single;
    expect(back.id, g.id);
    expect(back.title, 'Mine');
    expect((await store.pendingGoals()).single.updatedAt.isAfter(c.serverUpdatedAt), isTrue);
  });
}
