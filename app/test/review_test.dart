import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/models.dart';
import 'package:habit_tracker/domain/pomodoro.dart';
import 'package:habit_tracker/domain/review.dart';
import 'package:habit_tracker/domain/templates.dart';

void main() {
  final today = DateTime(2026, 3, 12); // Thursday; week starts Mon 9th

  test('weekly review compares weeks and finds best/worst habit', () {
    final r = weeklyReview(
      completed: {
        'Read': {'2026-03-09', '2026-03-10', '2026-03-11', '2026-03-12'},
        'Run': {'2026-03-09'},
        'Old': {'2026-03-02', '2026-03-03'},
      },
      frequency: {'Read': 'daily', 'Run': 'daily', 'Old': 'daily'},
      today: today,
    );
    expect(r.thisWeek, 5);
    expect(r.lastWeek, 2);
    expect(r.delta, 3);
    expect(r.best!.name, 'Read'); // 4 of 4 possible so far
    expect(r.worst!.name, 'Old'); // 0 of 4 this week
  });

  test('weekly-target habits are judged against their target', () {
    final r = weeklyReview(
      completed: {'Gym': {'2026-03-10', '2026-03-12'}},
      frequency: {'Gym': 'weekly:2'},
      today: today,
    );
    expect(r.best!.rate, 1.0);
  });

  test('minutes per day fills gaps with zero', () {
    final d = minutesPerDay(
        minutesByDate: {'2026-03-12': 50, '2026-03-10': 25}, today: today, days: 4);
    expect([for (final e in d) e.minutes], [0, 25, 0, 50]);
  });

  test('pomodoro: long break after every fourth focus session', () {
    const c = PomodoroConfig();
    expect(nextPhase(PomodoroPhase.focus, 1, c), PomodoroPhase.shortBreak);
    expect(nextPhase(PomodoroPhase.focus, 3, c), PomodoroPhase.shortBreak);
    expect(nextPhase(PomodoroPhase.focus, 4, c), PomodoroPhase.longBreak);
    expect(nextPhase(PomodoroPhase.focus, 8, c), PomodoroPhase.longBreak);
    expect(nextPhase(PomodoroPhase.shortBreak, 1, c), PomodoroPhase.focus);
    expect(c.minutesFor(PomodoroPhase.longBreak), 15);
  });

  test('templates are valid', () {
    for (final t in habitTemplates) {
      expect(t.name, isNotEmpty);
      expect(t.target, greaterThanOrEqualTo(1));
      if (t.kind == HabitKind.check) expect(t.target, 1);
    }
    expect({for (final t in habitTemplates) t.name}.length, habitTemplates.length);
  });
}
