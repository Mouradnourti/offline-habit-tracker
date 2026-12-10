import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/models.dart';
import 'package:habit_tracker/presentation/providers.dart';

import 'support/fakes.dart';

// 2026-12-10 is a Thursday.
final thursday = DateTime(2026, 12, 10);
const today = '2026-12-10';

HabitSummary summary(String frequency, {bool done = false, bool skipped = false}) {
  final h = habit('h').copyWith(frequency: frequency);
  final logs = {
    if (done || skipped)
      today: HabitLog(
          id: 'l',
          habitId: 'h',
          date: today,
          completed: done,
          skipped: skipped,
          updatedAt: DateTime.utc(2026, 12, 10)),
  };
  return HabitSummary(h, logs, thursday);
}

void main() {
  test('a daily habit is due today', () {
    expect(summary('daily').dueToday, isTrue);
  });

  test('a Mon/Wed/Fri habit is not due on a Thursday', () {
    expect(summary('days:1,3,5').dueToday, isFalse);
  });

  test('a habit done today counts even on an unscheduled day', () {
    expect(summary('days:1,3,5', done: true).dueToday, isTrue);
  });

  test('a skipped day is not due', () {
    expect(summary('daily', skipped: true).dueToday, isFalse);
  });

  test('weekday habits are due on a Thursday', () {
    expect(summary('weekdays').dueToday, isTrue);
  });
}
