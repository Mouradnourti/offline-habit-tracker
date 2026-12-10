import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/stats.dart';

Set<String> days(DateTime end, Iterable<int> back) =>
    {for (final b in back) dateKey(addDays(end, -b))};

void main() {
  final today = DateTime(2026, 3, 11); // Wednesday

  group('custom weekday schedules', () {
    test('only listed days are scheduled', () {
      expect(isScheduled('days:1,3,5', DateTime(2026, 3, 11)), isTrue); // Wed
      expect(isScheduled('days:1,3,5', DateTime(2026, 3, 12)), isFalse); // Thu
      expect(describeFrequency('days:1,3,5'), 'Mon Wed Fri');
      expect(daysFrequency({5, 1, 3}), 'days:1,3,5');
    });
    test('streak walks over unscheduled days', () {
      // Mon, Wed done this week; previous Fri done too.
      final done = {'2026-03-09', '2026-03-11', '2026-03-06'};
      expect(currentStreak(frequency: 'days:1,3,5', completed: done, today: today), 3);
    });
    test('empty or garbage schedule cannot hang the streak loop', () {
      expect(currentStreak(frequency: 'days:', completed: {}, today: today), 0);
    });
  });

  group('skipped days', () {
    test('a skipped day does not break the streak', () {
      final done = {'2026-03-11', '2026-03-09', '2026-03-08'};
      expect(currentStreak(frequency: 'daily', completed: done, today: today), 1);
      expect(
          currentStreak(
              frequency: 'daily', completed: done, today: today, skipped: {'2026-03-10'}),
          3);
    });
    test('skipped days are excluded from the completion rate', () {
      final r = completionRate(
        frequency: 'daily',
        completed: {'2026-03-11'},
        today: today,
        days: 2,
        createdAt: DateTime(2026, 1, 1),
        skipped: {'2026-03-10'},
      );
      expect(r, 1.0);
    });
  });

  group('weekly targets', () {
    test('parse and describe', () {
      expect(weeklyTarget('weekly:4'), 4);
      expect(weeklyTarget('daily'), isNull);
      expect(describeFrequency('weekly:4'), '4× a week');
    });
    test('streak counts weeks that hit the target; running week does not break it', () {
      // target 2: this week (Mon 9th) has 1 so far -> not met yet, previous 2 weeks met.
      final done = {
        '2026-03-09',
        '2026-03-02', '2026-03-04',
        '2026-02-23', '2026-02-25',
      };
      expect(currentWeeklyStreak(target: 2, completed: done, today: today), 2);
      done.add('2026-03-10'); // this week now met
      expect(currentWeeklyStreak(target: 2, completed: done, today: today), 3);
    });
    test('longest weekly streak handles gaps', () {
      final done = {
        '2026-03-02', '2026-03-03', // week A
        '2026-03-09', '2026-03-10', // week A+1
        '2026-03-23', '2026-03-24', // gap week skipped
      };
      expect(longestWeeklyStreak(target: 2, completed: done), 2);
    });
    test('weekly completion rate is relative to the target', () {
      final r = completionRate(
        frequency: 'weekly:2',
        completed: days(today, [0, 1]),
        today: today,
        days: 7,
        createdAt: DateTime(2026, 1, 1),
      );
      expect(r, 1.0);
    });
  });

  group('goals and badges', () {
    test('goal progress sums values on or after the start date', () {
      expect(
          goalProgress(
              valueByDate: {'2026-03-01': 30, '2026-03-05': 45, '2026-02-20': 99},
              since: '2026-03-01'),
          75);
    });
    test('badges unlock at thresholds', () {
      final b = computeBadges(
          bestStreak: 30, totalCompletions: 60, perfectWeek: false, habitCount: 2);
      final earned = {for (final x in b.where((x) => x.earned)) x.id};
      expect(earned, {'first', 's7', 's30', 'c50'});
    });
  });
}
