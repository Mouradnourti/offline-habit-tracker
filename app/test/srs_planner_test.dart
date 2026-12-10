import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/planner.dart';
import 'package:habit_tracker/domain/srs.dart';

void main() {
  group('spaced repetition', () {
    const today = '2026-03-01';

    test('a new card is due now and new', () {
      final c = CardSchedule.fresh(today);
      expect(c.isDue(today), isTrue);
      expect(c.isNew, isTrue);
    });

    test('good grows 1 -> 3 -> x ease', () {
      var c = CardSchedule.fresh(today);
      c = schedule(c, Grade.good, today);
      expect(c.intervalDays, 1);
      expect(c.due, '2026-03-02');
      c = schedule(c, Grade.good, '2026-03-02');
      expect(c.intervalDays, 3);
      c = schedule(c, Grade.good, '2026-03-05');
      expect(c.intervalDays, 8); // 3 * 2.5 = 7.5 -> 8
      expect(c.reps, 3);
    });

    test('again resets reps, counts a lapse, lowers ease, due tomorrow', () {
      var c = CardSchedule.fresh(today);
      c = schedule(c, Grade.good, today);
      c = schedule(c, Grade.good, today);
      c = schedule(c, Grade.again, today);
      expect(c.reps, 0);
      expect(c.lapses, 1);
      expect(c.intervalDays, 1);
      expect(c.ease, 230);
      expect(c.due, '2026-03-02');
    });

    test('ease never drops below the minimum', () {
      var c = CardSchedule.fresh(today);
      for (var i = 0; i < 30; i++) {
        c = schedule(c, Grade.again, today);
      }
      expect(c.ease, CardSchedule.minEase);
    });

    test('easy is longer than good, hard is shorter', () {
      var base = schedule(CardSchedule.fresh(today), Grade.good, today);
      base = schedule(base, Grade.good, today);
      final easy = schedule(base, Grade.easy, today).intervalDays;
      final good = schedule(base, Grade.good, today).intervalDays;
      final hard = schedule(base, Grade.hard, today).intervalDays;
      expect(easy, greaterThan(good));
      expect(good, greaterThan(hard));
      expect(hard, greaterThan(base.intervalDays - 1));
    });

    test('hard and good never show the same interval once reviewed', () {
      // The case seen in the app: second review after a 2-day interval
      // showed Hard 3d and Good 3d.
      const seen = CardSchedule(ease: 235, intervalDays: 2, reps: 1, due: today);
      final p = previewDays(seen, today);
      expect(p[Grade.hard], 3);
      expect(p[Grade.good], 4);
      expect(p[Grade.easy], greaterThan(p[Grade.good]!));

      for (final ease in [130, 180, 250, 330]) {
        for (final interval in [1, 2, 3, 5, 8, 20, 90]) {
          for (final reps in [1, 2, 5]) {
            final s = CardSchedule(
                ease: ease, intervalDays: interval, reps: reps, due: today);
            final d = previewDays(s, today);
            expect(d[Grade.hard]! < d[Grade.good]!, isTrue, reason: '$s');
            expect(d[Grade.good]! < d[Grade.easy]!, isTrue, reason: '$s');
          }
        }
      }
    });

    test('intervals cross month and year ends', () {
      final c = schedule(CardSchedule.fresh('2026-12-31'), Grade.good, '2026-12-31');
      expect(c.due, '2027-01-01');
    });

    test('previewDays gives one value per answer', () {
      final p = previewDays(CardSchedule.fresh(today), today);
      expect(p[Grade.again], 1);
      expect(p[Grade.good], 1);
      expect(p[Grade.easy], 4);
    });

    test('shortInterval', () {
      expect(shortInterval(1), '1d');
      expect(shortInterval(21), '3w');
      expect(shortInterval(90), '3mo');
    });
  });

  group('exam planner', () {
    ExamPlan plan(int total, int done, String start, String exam, String today) =>
        examPlan(
            totalMinutes: total,
            doneMinutes: done,
            startDay: start,
            examDay: exam,
            today: today);

    test('daily target counts today through exam day', () {
      final p = plan(600, 0, '2026-03-01', '2026-03-10', '2026-03-01');
      expect(p.daysLeft, 9);
      expect(p.dailyMinutes, 60); // 600 / 10 days
      expect(p.status, ExamStatus.onTrack);
    });

    test('target rises as days pass without studying', () {
      final p = plan(600, 0, '2026-03-01', '2026-03-10', '2026-03-06');
      expect(p.dailyMinutes, 120); // 600 / 5 days (6th to 10th inclusive)
      expect(p.status, ExamStatus.behind);
    });

    test('finished plan is done with no daily target', () {
      final p = plan(600, 700, '2026-03-01', '2026-03-10', '2026-03-05');
      expect(p.status, ExamStatus.done);
      expect(p.remainingMinutes, 0);
      expect(p.dailyMinutes, 0);
    });

    test('exam day itself still needs the whole remainder today', () {
      final p = plan(100, 40, '2026-03-01', '2026-03-10', '2026-03-10');
      expect(p.daysLeft, 0);
      expect(p.dailyMinutes, 60);
    });

    test('past exam is marked passed', () {
      final p = plan(600, 100, '2026-03-01', '2026-03-10', '2026-03-12');
      expect(p.status, ExamStatus.passed);
      expect(p.daysLeft, -2);
    });

    test('on pace is on track', () {
      final p = plan(600, 240, '2026-03-01', '2026-03-10', '2026-03-05');
      expect(p.status, ExamStatus.onTrack);
    });
  });
}
