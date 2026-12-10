import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/insights.dart';
import 'package:habit_tracker/domain/stats.dart';

void main() {
  const today = '2026-03-02'; // a Monday
  String ago(int n) => dateKey(addDays(parseDateKey(today), -n));
  Set<String> days(Iterable<int> agos) => {for (final a in agos) ago(a)};

  List<Insight> run(Map<String, Set<String>> c,
          {Map<String, int> study = const {}, Map<String, int> mood = const {}}) =>
      buildInsights(
          completedByHabit: c,
          studyMinutesByDate: study,
          moodByDate: mood,
          today: today);

  test('no data says nothing', () {
    expect(run({}), isEmpty);
    expect(run({'Read': days([1, 2])}), isEmpty);
  });

  test('a habit that went quiet is flagged', () {
    final r = run({'Read': days([8, 9, 10, 11, 12, 13])});
    expect(r.first.title, 'Read is slipping');
  });

  test('an active habit is not flagged', () {
    final r = run({'Read': days([0, 8, 9, 10, 11, 12, 13])});
    expect(r.any((i) => i.title.contains('slipping')), isFalse);
  });

  test('momentum up and down', () {
    final up = run({'A': days([0, 1, 2, 3, 4, 5, 6, 7, 14, 15, 16, 17, 18, 19])});
    expect(up.any((i) => i.title.startsWith('Up ')), isTrue);
    final down = run({'A': days([1, 14, 15, 16, 17, 18, 19, 20])});
    expect(down.any((i) => i.title.startsWith('Down ')), isTrue);
    final flat = run({'A': days([1, 2, 3, 4, 5, 6, 14, 15, 16, 17, 18, 19])});
    expect(flat.any((i) => i.title.startsWith('Up ') || i.title.startsWith('Down ')), isFalse);
  });

  test('best weekday needs enough data and a clear gap', () {
    // Mondays (ago 7,14,...) heavily, others sparse.
    final mondays = [for (var w = 1; w <= 7; w++) w * 7];
    final r = run({
      'A': days(mondays),
      'B': days(mondays),
      'C': days(mondays),
      'D': days([1, 10, 20]),
    });
    expect(r.any((i) => i.title == 'Mondays are your best day'), isTrue);
  });

  test('study weekday insight', () {
    final study = {for (var w = 1; w <= 6; w++) ago(w * 7): 60, ago(3): 20};
    final r = run({'A': days([1])}, study: study);
    expect(r.any((i) => i.title == 'You study most on Mondays'), isTrue);
  });

  test('mood link appears only with a real difference', () {
    final c = {'A': days([for (var i = 0; i < 20; i += 2) i])};
    final mood = {
      for (var i = 0; i < 20; i++) ago(i): i % 2 == 0 ? 5 : 2,
    };
    final r = run(c, mood: mood);
    expect(r.any((i) => i.title == 'You feel better on active days'), isTrue);
    final flat = run(c, mood: {for (var i = 0; i < 20; i++) ago(i): 3});
    expect(flat.any((i) => i.title.contains('mood') || i.title.contains('feel')), isFalse);
  });

  test('never returns more than max', () {
    final many = {
      'A': days([8, 9, 10, 11, 12, 13]),
      'B': days([for (var i = 0; i < 50; i++) i]),
    };
    expect(run(many).length, lessThanOrEqualTo(4));
  });
}
