import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/data/db/app_database.dart';
import 'package:habit_tracker/data/repositories/habit_repository.dart';
import 'package:habit_tracker/domain/stats.dart';

void main() {
  late AppDatabase db;
  late HabitRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = HabitRepository(db);
  });
  tearDown(() => db.close());

  test('vacationDates lists consecutive days, crossing month ends', () {
    expect(vacationDates(DateTime(2026, 1, 30), 4),
        ['2026-01-30', '2026-01-31', '2026-02-01', '2026-02-02']);
    expect(vacationDates(DateTime(2026, 1, 1), 0), isEmpty);
  });

  test('skipDays excuses empty days but never overwrites a completion', () async {
    final h = await repo.createHabit(name: 'Read', frequency: 'daily');
    await repo.setLog(habitId: h.id, date: '2026-03-02', completed: true);

    final n = await repo.skipDays(
        habitIds: [h.id], dates: ['2026-03-01', '2026-03-02', '2026-03-03']);
    expect(n, 2);

    final logs = {for (final l in await repo.watchLogs().first) l.date: l};
    expect(logs['2026-03-01']!.skipped, isTrue);
    expect(logs['2026-03-02']!.completed, isTrue);
    expect(logs['2026-03-02']!.skipped, isFalse);
    expect(logs['2026-03-03']!.skipped, isTrue);
  });
}
