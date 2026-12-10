import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/level.dart';

void main() {
  freezeTests();
  test('level thresholds', () {
    expect(levelFor(0).level, 1);
    expect(levelFor(9).level, 1);
    expect(levelFor(10).level, 2);
    expect(levelFor(29).level, 2);
    expect(levelFor(30).level, 3);
    expect(levelFor(-5).level, 1);
  });
  test('progress inside a level', () {
    final l = levelFor(20); // level 2: 10..30
    expect(l.xpIntoLevel, 10);
    expect(l.xpForNext, 20);
    expect(l.progress, 0.5);
  });
  test('greeting and quote are stable for a day', () {
    expect(greetingFor(DateTime(2026, 1, 1, 8)), 'Good morning');
    expect(greetingFor(DateTime(2026, 1, 1, 20)), 'Good evening');
    expect(quoteFor(DateTime(2026, 1, 1, 1)), quoteFor(DateTime(2026, 1, 1, 23)));
  });
}

void freezeTests() {
  test('freezes earned per 7 completions, spent by skips, never negative', () {
    expect(freezesAvailable(completions: 6, skippedDays: 0), 0);
    expect(freezesAvailable(completions: 14, skippedDays: 0), 2);
    expect(freezesAvailable(completions: 14, skippedDays: 1), 1);
    expect(freezesAvailable(completions: 7, skippedDays: 5), 0);
  });
  test('minutes grouped by category', () {
    final r = minutesByCategory([
      (category: 'Math', minutes: 30),
      (category: 'Math ', minutes: 15),
      (category: '', minutes: 20),
      (category: 'Art', minutes: 0),
    ]);
    expect(r.map((e) => (e.category, e.minutes)), [('Math', 45), ('Other', 20)]);
  });
}
