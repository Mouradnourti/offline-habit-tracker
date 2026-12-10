import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/achievements.dart';
import 'package:habit_tracker/domain/assignments.dart';
import 'package:habit_tracker/domain/models.dart';
import 'package:habit_tracker/domain/study_history.dart';

Goal goal(String unit, String title, int prio, String? due) => Goal(
    id: title,
    title: title,
    unit: unit,
    targetValue: prio,
    deadline: due,
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026));

Flashcard card(String id,
        {int reps = 0, int lapses = 0, int interval = 0, String due = '2026-03-10'}) =>
    Flashcard(
        id: id,
        front: 'f',
        back: 'b',
        reps: reps,
        lapses: lapses,
        intervalDays: interval,
        due: due,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026));

void main() {
  group('assignments', () {
    test('round-trips subject, task, priority and due day', () {
      final g = goal(assignmentUnit, encodeAssignmentTitle('Math', 'Sheet 4'), 3, '2026-03-12');
      final a = assignmentFromGoal(g)!;
      expect((a.subject, a.task, a.priority, a.due, a.done),
          ('Math', 'Sheet 4', 3, '2026-03-12', false));
      expect(assignmentFromGoal(goal(assignmentDoneUnit, g.title, 1, '2026-03-12'))!.done, isTrue);
    });

    test('other goals are not assignments; bad data is safe', () {
      expect(assignmentFromGoal(goal('exam', 'x', 1, '2026-03-12')), isNull);
      expect(assignmentFromGoal(goal(assignmentUnit, 'x', 1, null)), isNull);
      final a = assignmentFromGoal(goal(assignmentUnit, 'no separator', 9, '2026-03-12'))!;
      expect((a.subject, a.task, a.priority), ('', 'no separator', 3));
      expect(encodeAssignmentTitle('A\u0001B', 'C'), 'A B\u0001C'); // separator cannot be injected
      expect(encodeAssignmentTitle('s' * 100, 't' * 500).length, lessThanOrEqualTo(200));
    });

    test('sorting and due soon', () {
      Assignment a(String t, String due, int p, {bool done = false}) => Assignment(
          id: t, subject: '', task: t, priority: p, due: due, done: done);
      final list = [
        a('late-low', '2026-03-20', 1),
        a('done', '2026-03-01', 3, done: true),
        a('soon-low', '2026-03-11', 1),
        a('soon-high', '2026-03-11', 3),
        a('overdue', '2026-03-08', 2),
      ];
      expect(sortAssignments(list).map((e) => e.task).toList(),
          ['overdue', 'soon-high', 'soon-low', 'late-low', 'done']);
      expect(dueSoon(list, '2026-03-10').map((e) => e.task).toList(),
          ['overdue', 'soon-high', 'soon-low']);
      expect(list[0].daysUntil('2026-03-10'), 10);
      expect(dueLabel(0), 'Due today');
      expect(dueLabel(-3), '3 days overdue');
      expect(dueLabel(1), 'Due tomorrow');
    });
  });

  group('study history', () {
    final entries = <StudyEntry>[
      (date: '2026-03-10', habitId: 'a', minutes: 30),
      (date: '2026-03-10', habitId: 'b', minutes: 45),
      (date: '2026-03-10', habitId: 'a', minutes: 10),
      (date: '2026-03-09', habitId: 'a', minutes: 20),
      (date: '2026-03-01', habitId: 'a', minutes: 60),
      (date: '2026-02-01', habitId: 'a', minutes: 99), // too old
      (date: '2026-03-11', habitId: 'a', minutes: 99), // future
      (date: '2026-03-08', habitId: 'a', minutes: 0),
    ];

    test('timeline is newest first, grouped, largest subject first', () {
      final t = studyTimeline(entries, '2026-03-10', days: 14);
      expect(t.map((d) => d.date).toList(), ['2026-03-10', '2026-03-09', '2026-03-01']);
      expect(t.first.total, 85);
      expect(t.first.byHabit.first.key, 'b'); // 45 > 40
      expect(t.first.byHabit.last.value, 40);
    });

    test('week totals', () {
      final w = weekTotals(entries, '2026-03-10');
      expect(w.thisWeek, 105); // 10th and 9th
      expect(w.lastWeek, 60); // the 1st is in the previous week
    }, skip: false);
  });

  group('deck stats', () {
    test('classifies cards and computes retention', () {
      final s = deckStats([
        card('new'),
        card('learn', reps: 3, interval: 6, due: '2026-03-12'),
        card('mature', reps: 8, interval: 30, due: '2026-04-01'),
        card('hard', reps: 2, lapses: 4, interval: 1, due: '2026-03-10'),
      ], '2026-03-10');
      expect((s.total, s.newCards, s.learning, s.mature, s.dueToday), (4, 1, 2, 1, 2));
      expect(s.retention, closeTo(13 / 17, 1e-9));
      expect(s.hardest.single.id, 'hard');
    });

    test('empty deck', () {
      final s = deckStats([], '2026-03-10');
      expect(s.retention, isNull);
      expect(s.total, 0);
    });
  });

  group('achievements', () {
    test('unlock at the threshold, not before', () {
      final none = achievements(const AchievementStats());
      expect(unlockedCount(none), 0);
      final some = achievements(const AchievementStats(checkIns: 50, bestStreak: 6));
      final byId = {for (final a in some) a.id: a};
      expect(byId['first']!.unlocked, isTrue);
      expect(byId['checkins50']!.unlocked, isTrue);
      expect(byId['streak7']!.unlocked, isFalse);
      expect(byId['streak7']!.fraction, closeTo(6 / 7, 1e-9));
    });

    test('ids are unique', () {
      final ids = achievements(const AchievementStats()).map((a) => a.id);
      expect(ids.toSet().length, ids.length);
    });
  });
}
