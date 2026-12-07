import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/stats.dart';

void main() {
  // Thursday 2026-01-08
  final today = DateTime(2026, 1, 8);
  Set<String> days(List<int> offsets) =>
      {for (final o in offsets) dateKey(addDays(today, o))};

  group('currentStreak', () {
    test('counts consecutive days ending today', () {
      expect(
          currentStreak(
              frequency: 'daily', completed: days([0, -1, -2]), today: today),
          3);
    });
    test('today not done yet does not break the streak', () {
      expect(
          currentStreak(
              frequency: 'daily', completed: days([-1, -2]), today: today),
          2);
    });
    test('a missed day resets it', () {
      expect(
          currentStreak(
              frequency: 'daily', completed: days([0, -2, -3]), today: today),
          1);
    });
    test('empty is zero', () {
      expect(currentStreak(frequency: 'daily', completed: {}, today: today), 0);
    });
    test('weekdays habit skips the weekend', () {
      final monday = DateTime(2026, 1, 5);
      // Fri Jan 2 + Mon Jan 5 completed, weekend skipped.
      expect(
          currentStreak(
              frequency: 'weekdays',
              completed: {'2026-01-02', '2026-01-05'},
              today: monday),
          2);
      // On Sunday, with Friday done, streak is still alive.
      expect(
          currentStreak(
              frequency: 'weekdays',
              completed: {'2026-01-02'},
              today: DateTime(2026, 1, 4)),
          1);
    });
  });

  group('longestStreak', () {
    test('finds the best run', () {
      expect(
          longestStreak(
              frequency: 'daily', completed: days([-10, -9, -8, -7, -3, -2])),
          4);
    });
    test('weekday runs bridge weekends', () {
      expect(
          longestStreak(
              frequency: 'weekdays',
              completed: {'2026-01-01', '2026-01-02', '2026-01-05'}),
          3);
    });
    test('empty is zero', () {
      expect(longestStreak(frequency: 'daily', completed: {}), 0);
    });
  });

  group('completionRate', () {
    test('7-day window', () {
      expect(
          completionRate(
              frequency: 'daily',
              completed: days([0, -1, -2]),
              today: today,
              days: 7,
              createdAt: DateTime(2025, 12, 1)),
          closeTo(3 / 7, 1e-9));
    });
    test('ignores days before the habit existed', () {
      expect(
          completionRate(
              frequency: 'daily',
              completed: days([0, -1]),
              today: today,
              days: 30,
              createdAt: addDays(today, -1)),
          1.0);
    });
    test('null when nothing scheduled', () {
      expect(
          completionRate(
              frequency: 'daily',
              completed: {},
              today: today,
              days: 7,
              createdAt: addDays(today, 5)),
          isNull);
    });
  });
}
