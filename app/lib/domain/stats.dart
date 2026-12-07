/// Pure streak / completion-rate calculations. [today] is always passed in so
/// everything is deterministic and unit-testable.
library;

String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseDateKey(String k) {
  final p = k.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

/// Calendar arithmetic that is safe across DST changes.
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

bool isScheduled(String frequency, DateTime day) =>
    frequency == 'weekdays' ? day.weekday <= DateTime.friday : true;

DateTime _prevScheduled(String frequency, DateTime day) {
  var d = addDays(day, -1);
  while (!isScheduled(frequency, d)) {
    d = addDays(d, -1);
  }
  return d;
}

/// Consecutive scheduled days completed, ending today. A not-yet-completed
/// today does not break the streak (the day isn't over).
int currentStreak({
  required String frequency,
  required Set<String> completed,
  required DateTime today,
}) {
  var day = DateTime(today.year, today.month, today.day);
  if (isScheduled(frequency, day) && !completed.contains(dateKey(day))) {
    day = addDays(day, -1);
  }
  var n = 0;
  while (true) {
    if (!isScheduled(frequency, day)) {
      day = addDays(day, -1);
      continue;
    }
    if (!completed.contains(dateKey(day))) return n;
    n++;
    day = addDays(day, -1);
  }
}

int longestStreak({required String frequency, required Set<String> completed}) {
  final days = completed
      .map(parseDateKey)
      .where((d) => isScheduled(frequency, d))
      .toList()
    ..sort();
  final runs = <String, int>{};
  var best = 0;
  for (final d in days) {
    final prev = dateKey(_prevScheduled(frequency, d));
    final run = (runs[prev] ?? 0) + 1;
    runs[dateKey(d)] = run;
    if (run > best) best = run;
  }
  return best;
}

/// Share of scheduled days in the last [days] days (including today) that were
/// completed. Days before the habit existed are ignored. Returns null when
/// nothing was scheduled in the window.
double? completionRate({
  required String frequency,
  required Set<String> completed,
  required DateTime today,
  required int days,
  required DateTime createdAt,
}) {
  final start = DateTime(createdAt.year, createdAt.month, createdAt.day);
  var scheduled = 0, done = 0;
  for (var i = 0; i < days; i++) {
    final d = addDays(DateTime(today.year, today.month, today.day), -i);
    if (d.isBefore(start) || !isScheduled(frequency, d)) continue;
    scheduled++;
    if (completed.contains(dateKey(d))) done++;
  }
  return scheduled == 0 ? null : done / scheduled;
}
