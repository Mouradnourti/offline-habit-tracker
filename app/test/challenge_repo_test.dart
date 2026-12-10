import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/data/db/app_database.dart';
import 'package:habit_tracker/data/repositories/habit_repository.dart';
import 'package:habit_tracker/domain/challenges.dart';
import 'package:habit_tracker/domain/models.dart';

void main() {
  late AppDatabase db;
  late HabitRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = HabitRepository(db);
  });
  tearDown(() => db.close());

  test('starting a challenge creates its habit and a tracking goal', () async {
    final t = challengeCatalog.firstWhere((c) => c.id == 'read30');
    final goal = await repo.startChallenge(t, today: '2026-03-01');

    expect(goal.unit, challengeUnit);
    expect(goal.targetValue, 30);
    expect(goal.deadline, '2026-03-30'); // 30 days from the 1st, inclusive

    final habits = await repo.watchHabits().first;
    final h = habits.single;
    expect(h.id, goal.habitId);
    expect(h.name, 'Read 10 pages');
    expect(h.kind, HabitKind.count);
    expect(h.target, 10);
    expect(h.syncStatus, SyncStatus.pending);
  });

  test('a challenge is a goal row, so it syncs and backs up like one', () async {
    final t = challengeCatalog.first;
    await repo.startChallenge(t, today: '2026-03-01');
    final goals = await repo.watchGoals().first;
    expect(goals.single.unit, challengeUnit);
    expect(goals.single.syncStatus, SyncStatus.pending);
  });
}
