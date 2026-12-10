import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/presentation/providers.dart';

import 'support/fakes.dart';

HabitSummary sum(String name, {String category = '', Set<String> done = const {}}) {
  final h = habit(name, name: name).copyWith(category: category);
  return HabitSummary(
      h,
      {for (final d in done) d: log('l$name$d', name).copyWith()},
      DateTime(2026, 1, 3));
}

void main() {
  test('search matches name, category and description case-insensitively', () {
    final h = habit('1', name: 'Read book').copyWith(category: 'Study', description: 'Novels');
    expect(matchesQuery(h, ''), isTrue);
    expect(matchesQuery(h, 'READ'), isTrue);
    expect(matchesQuery(h, 'study'), isTrue);
    expect(matchesQuery(h, 'novel'), isTrue);
    expect(matchesQuery(h, 'run'), isFalse);
  });

  test('sorting by name and by streak', () {
    final b = sum('banana');
    final a = sum('Apple');
    expect([for (final s in sortSummaries([b, a], HabitSort.name)) s.habit.name],
        ['Apple', 'banana']);
    expect([for (final s in sortSummaries([b, a], HabitSort.manual)) s.habit.name],
        ['banana', 'Apple']);
  });
}
