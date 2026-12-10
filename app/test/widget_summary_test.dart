import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/widget_summary.dart';

void main() {
  test('widget text for each state', () {
    expect(widgetSummary(total: 0, done: 0, bestStreak: 0).detail, 'Add your first habit');
    expect(widgetSummary(total: 5, done: 3, bestStreak: 0).headline, '3 of 5 done today');
    expect(widgetSummary(total: 5, done: 3, bestStreak: 0).detail, 'Start a streak today');
    expect(widgetSummary(total: 2, done: 2, bestStreak: 1).headline, 'All done today 🎉');
    expect(widgetSummary(total: 2, done: 2, bestStreak: 1).detail, 'Best streak: 1 day');
    expect(widgetSummary(total: 2, done: 0, bestStreak: 9).detail, 'Best streak: 9 days');
  });
}
