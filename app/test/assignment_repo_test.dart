import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/data/db/app_database.dart';
import 'package:habit_tracker/data/repositories/habit_repository.dart';
import 'package:habit_tracker/domain/assignments.dart';
import 'package:habit_tracker/domain/models.dart';

void main() {
  late AppDatabase db;
  late HabitRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = HabitRepository(db);
  });
  tearDown(() => db.close());

  test('create, edit, finish and delete an assignment', () async {
    final g = await repo.createAssignment(
        subject: 'Math', task: 'Sheet 4', priority: 3, due: '2026-03-12');
    var a = assignmentFromGoal((await repo.watchGoals().first).single)!;
    expect((a.subject, a.task, a.priority, a.due, a.done),
        ('Math', 'Sheet 4', 3, '2026-03-12', false));

    await repo.updateAssignment((await repo.watchGoals().first).single,
        subject: 'Maths', task: 'Sheet 5', priority: 1, due: '2026-03-14');
    a = assignmentFromGoal((await repo.watchGoals().first).single)!;
    expect((a.subject, a.task, a.priority, a.due), ('Maths', 'Sheet 5', 1, '2026-03-14'));

    await repo.setAssignmentDone((await repo.watchGoals().first).single, true);
    final done = (await repo.watchGoals().first).single;
    expect(assignmentFromGoal(done)!.done, isTrue);
    expect(done.syncStatus, SyncStatus.pending); // it will sync like any goal

    await repo.setAssignmentDone(done, false);
    expect(assignmentFromGoal((await repo.watchGoals().first).single)!.done, isFalse);

    await repo.deleteGoal(g.id);
    expect(await repo.watchGoals().first, isEmpty);
  });
}
