import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/challenges.dart';

void main() {
  const start = '2026-03-01';
  ChallengeProgress p(Set<String> done, String today, {int total = 7}) =>
      challengeProgress(
          total: total, completedDays: done, startDay: start, today: today);

  test('first day: nothing done, nothing missed, whole challenge ahead', () {
    final r = p({}, '2026-03-01');
    expect(r.done, 0);
    expect(r.missed, 0);
    expect(r.daysLeft, 6);
    expect(r.reachable, isTrue);
    expect(r.finished, isFalse);
  });

  test('counts days inside the window only', () {
    final r = p({'2026-02-28', '2026-03-01', '2026-03-02', '2026-03-09'}, '2026-03-03');
    expect(r.done, 2);
  });

  test('missed days are the past days without a check-in', () {
    final r = p({'2026-03-01', '2026-03-03'}, '2026-03-05');
    expect(r.missed, 2); // 2nd and 4th
    expect(r.done, 2);
  });

  test('today without a check-in is not missed yet', () {
    final r = p({'2026-03-01', '2026-03-02'}, '2026-03-03');
    expect(r.missed, 0);
  });

  test('finishing and fraction', () {
    final days = {for (var i = 1; i <= 7; i++) '2026-03-0$i'};
    final r = p(days, '2026-03-07');
    expect(r.finished, isTrue);
    expect(r.fraction, 1);
    expect(r.daysLeft, 0);
  });

  test('over and unreachable', () {
    final over = p({'2026-03-01'}, '2026-03-12');
    expect(over.over, isTrue);
    expect(over.reachable, isFalse);
    // 3 done, 5th day, needs 4 more but only 3 days left including today
    final late = p({'2026-03-01', '2026-03-02', '2026-03-03'}, '2026-03-05');
    expect(late.reachable, isFalse);
  });

  test('catalog is well formed', () {
    final ids = challengeCatalog.map((c) => c.id).toSet();
    expect(ids.length, challengeCatalog.length);
    for (final c in challengeCatalog) {
      expect(c.days, inInclusiveRange(7, 100));
      expect(c.target, greaterThanOrEqualTo(1));
    }
  });
}
