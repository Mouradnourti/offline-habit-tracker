import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/export.dart';
import 'package:habit_tracker/domain/models.dart';

HabitLog l(String date, {String note = '', bool done = true, int value = 0}) =>
    HabitLog(
        id: 'l$date',
        habitId: 'h1',
        date: date,
        completed: done,
        note: note,
        value: value,
        updatedAt: DateTime.utc(2026));

void main() {
  test('csv escapes commas, quotes and newlines', () {
    expect(csvEscape('plain'), 'plain');
    expect(csvEscape('a,b'), '"a,b"');
    expect(csvEscape('say "hi"'), '"say ""hi"""');
    expect(csvEscape('two\nlines'), '"two\nlines"');
  });

  test('logs export sorted by date with a header', () {
    final csv = logsToCsv([
      l('2026-01-03', note: 'late, really'),
      l('2026-01-01', done: false, value: 4),
    ], {'h1': 'Study "deep"'});
    final lines = csv.trim().split('\r\n');
    expect(lines.first, 'date,habit,done,skipped,value,note');
    expect(lines[1], '2026-01-01,"Study ""deep""",no,no,4,');
    expect(lines[2], '2026-01-03,"Study ""deep""",yes,no,0,"late, really"');
  });
}
