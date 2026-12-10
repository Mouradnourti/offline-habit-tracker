/// Pure calculations for the weekly review and the study chart.
library;

import 'stats.dart';

class HabitWeek {
  const HabitWeek(this.name, this.done, this.possible);
  final String name;
  final int done;

  /// How many completions would make the week perfect for this habit.
  final int possible;
  double get rate => possible == 0 ? 0 : (done / possible).clamp(0.0, 1.0);
}

class WeekReview {
  const WeekReview({
    required this.thisWeek,
    required this.lastWeek,
    required this.best,
    required this.worst,
  });
  final int thisWeek;
  final int lastWeek;
  final HabitWeek? best;
  final HabitWeek? worst;
  int get delta => thisWeek - lastWeek;
}

/// [completed] maps habit name -> completed day keys; [frequency] maps habit
/// name -> frequency string. The review covers the Monday-start week
/// containing [today] and the week before it.
WeekReview weeklyReview({
  required Map<String, Set<String>> completed,
  required Map<String, String> frequency,
  required DateTime today,
}) {
  final start = weekStart(today);
  final prev = addDays(start, -7);
  int inWeek(Set<String> days, DateTime s) => days
      .where((k) {
        final d = parseDateKey(k);
        return !d.isBefore(s) && d.isBefore(addDays(s, 7));
      })
      .length;

  var thisWeek = 0, lastWeek = 0;
  final weeks = <HabitWeek>[];
  completed.forEach((name, days) {
    final done = inWeek(days, start);
    thisWeek += done;
    lastWeek += inWeek(days, prev);
    final f = frequency[name] ?? 'daily';
    final target = weeklyTarget(f);
    // Only days up to today can have been done, so judge against those.
    var possible = 0;
    if (target != null) {
      possible = target;
    } else {
      for (var i = 0; i < 7; i++) {
        final d = addDays(start, i);
        if (!d.isAfter(today) && isScheduled(f, d)) possible++;
      }
    }
    if (possible > 0) weeks.add(HabitWeek(name, done, possible));
  });
  weeks.sort((a, b) => b.rate.compareTo(a.rate));
  return WeekReview(
    thisWeek: thisWeek,
    lastWeek: lastWeek,
    best: weeks.isEmpty ? null : weeks.first,
    worst: weeks.length < 2 ? null : weeks.last,
  );
}

/// Minutes studied per day for the [days] days ending [today], oldest first.
/// [minutesByDate] maps 'yyyy-MM-dd' to total minutes that day.
List<({DateTime day, int minutes})> minutesPerDay({
  required Map<String, int> minutesByDate,
  required DateTime today,
  required int days,
}) {
  final first = addDays(DateTime(today.year, today.month, today.day), -(days - 1));
  return [
    for (var i = 0; i < days; i++)
      (
        day: addDays(first, i),
        minutes: minutesByDate[dateKey(addDays(first, i))] ?? 0,
      ),
  ];
}
