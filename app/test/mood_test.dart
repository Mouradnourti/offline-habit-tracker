import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/data/db/app_database.dart';
import 'package:habit_tracker/data/repositories/habit_repository.dart';
import 'package:habit_tracker/data/repositories/local_sync_store.dart';
import 'package:habit_tracker/domain/mood.dart';

void main() {
  test('insight needs enough days, then compares active vs quiet days', () {
    expect(moodInsight(moodByDate: {'a': 4}, completionByDate: {'a': 1}), isNull);
    final r = moodInsight(
      moodByDate: {for (var i = 0; i < 3; i++) 'a$i': 5, for (var i = 0; i < 3; i++) 'q$i': 2},
      completionByDate: {for (var i = 0; i < 3; i++) 'a$i': 1.0},
    )!;
    expect(r.avgOnActiveDays, 5);
    expect(r.avgOnQuietDays, 2);
    expect(r.difference, 3);
  });

  test('mood is stored as a hidden habit log, never listed, and syncs', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = HabitRepository(db);
    await repo.setMood('2026-01-01', 4);
    await repo.setMood('2026-01-01', 2); // change of mind: same row
    expect(await repo.watchHabits().first, isEmpty);
    expect(await repo.watchArchived().first, isEmpty);
    final logs = await repo.watchLogs().first;
    expect(logs, hasLength(1));
    expect(logs.single.habitId, moodHabitId);
    expect(logs.single.value, 2);
    final store = LocalSyncStore(db);
    expect(await store.pendingHabits(), hasLength(1));
    expect(await store.pendingLogs(), hasLength(1));
    expect(() => repo.setMood('2026-01-01', 9), throwsArgumentError);
  });
}
