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

/// Frequency strings: 'daily', 'weekdays', 'days:1,3,5' (ISO weekdays, Mon=1)
/// and 'weekly:N' (N times a week, any days).
bool isScheduled(String frequency, DateTime day) {
  if (frequency == 'weekdays') return day.weekday <= DateTime.friday;
  if (frequency.startsWith('days:')) {
    return parseScheduleDays(frequency).contains(day.weekday);
  }
  return true; // daily and weekly:N allow every day
}

Set<int> parseScheduleDays(String frequency) => {
      for (final p in frequency.substring(5).split(','))
        if (int.tryParse(p) case final n? when n >= 1 && n <= 7) n
    };

String daysFrequency(Iterable<int> weekdays) =>
    'days:${(weekdays.toSet().toList()..sort()).join(',')}';

/// Weekly target for 'weekly:N', or null for per-day schedules.
int? weeklyTarget(String frequency) => frequency.startsWith('weekly:')
    ? (int.tryParse(frequency.substring(7)) ?? 1).clamp(1, 7)
    : null;

String describeFrequency(String f) {
  if (f == 'daily') return 'Every day';
  if (f == 'weekdays') return 'Weekdays';
  final w = weeklyTarget(f);
  if (w != null) return '$w× a week';
  if (f.startsWith('days:')) {
    const n = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return (parseScheduleDays(f).toList()..sort()).map((d) => n[d - 1]).join(' ');
  }
  return f;
}

/// Monday of the week containing [d].
DateTime weekStart(DateTime d) => addDays(DateTime(d.year, d.month, d.day), -(d.weekday - 1));

DateTime _prevScheduled(String frequency, DateTime day,
    [Set<String> skipped = const {}]) {
  var d = addDays(day, -1);
  while (!isScheduled(frequency, d) || skipped.contains(dateKey(d))) {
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
  Set<String> skipped = const {},
}) {
  var day = DateTime(today.year, today.month, today.day);
  if (isScheduled(frequency, day) && !completed.contains(dateKey(day))) {
    day = addDays(day, -1);
  }
  var n = 0;
  var guard = 0;
  while (true) {
    // Excused (skipped) days neither count nor break the streak. The guard
    // stops the walk if there is no completed day at all in a long schedule gap.
    if (++guard > 20000) return n;
    if (!isScheduled(frequency, day) || skipped.contains(dateKey(day))) {
      day = addDays(day, -1);
      continue;
    }
    if (!completed.contains(dateKey(day))) return n;
    n++;
    day = addDays(day, -1);
  }
}

int longestStreak({
  required String frequency,
  required Set<String> completed,
  Set<String> skipped = const {},
}) {
  final days = completed
      .map(parseDateKey)
      .where((d) => isScheduled(frequency, d))
      .toList()
    ..sort();
  final runs = <String, int>{};
  var best = 0;
  for (final d in days) {
    final prev = dateKey(_prevScheduled(frequency, d, skipped));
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
  Set<String> skipped = const {},
}) {
  final weekly = weeklyTarget(frequency);
  if (weekly != null) {
    final start0 = DateTime(createdAt.year, createdAt.month, createdAt.day);
    final first = addDays(DateTime(today.year, today.month, today.day), -(days - 1));
    final from = first.isBefore(start0) ? start0 : first;
    final span = today.difference(from).inDays + 1;
    if (span <= 0) return null;
    final done = completed.where((k) {
      final d = parseDateKey(k);
      return !d.isBefore(from) && !d.isAfter(today);
    }).length;
    final expected = weekly * span / 7;
    return expected <= 0 ? null : (done / expected).clamp(0.0, 1.0);
  }
  final start = DateTime(createdAt.year, createdAt.month, createdAt.day);
  var scheduled = 0, done = 0;
  for (var i = 0; i < days; i++) {
    final d = addDays(DateTime(today.year, today.month, today.day), -i);
    if (d.isBefore(start) || !isScheduled(frequency, d)) continue;
    if (skipped.contains(dateKey(d))) continue;
    scheduled++;
    if (completed.contains(dateKey(d))) done++;
  }
  return scheduled == 0 ? null : done / scheduled;
}

/// Completions per day across all habits for the [days] days ending [today],
/// oldest first. Used by the heatmap and the weekly chart.
List<({DateTime day, int count})> dailyCompletionCounts({
  required Iterable<Set<String>> completedByHabit,
  required DateTime today,
  required int days,
}) {
  final start = addDays(DateTime(today.year, today.month, today.day), -(days - 1));
  return [
    for (var i = 0; i < days; i++)
      (
        day: addDays(start, i),
        count: completedByHabit
            .where((c) => c.contains(dateKey(addDays(start, i))))
            .length,
      ),
  ];
}


// ---- weekly-target habits ----

/// Completions per Monday-start week.
Map<DateTime, int> _perWeek(Set<String> completed) {
  final m = <DateTime, int>{};
  for (final k in completed) {
    final w = weekStart(parseDateKey(k));
    m[w] = (m[w] ?? 0) + 1;
  }
  return m;
}

/// Consecutive weeks that reached [target]. The running week counts once it is
/// met but never breaks the streak while it is still in progress.
int currentWeeklyStreak({
  required int target,
  required Set<String> completed,
  required DateTime today,
}) {
  final per = _perWeek(completed);
  var w = weekStart(today);
  if ((per[w] ?? 0) < target) w = addDays(w, -7);
  var n = 0;
  while ((per[w] ?? 0) >= target) {
    n++;
    w = addDays(w, -7);
  }
  return n;
}

int longestWeeklyStreak({required int target, required Set<String> completed}) {
  final per = _perWeek(completed);
  final weeks = per.keys.where((w) => per[w]! >= target).toList()..sort();
  var best = 0, run = 0;
  DateTime? prev;
  for (final w in weeks) {
    run = prev != null && addDays(prev, 7) == w ? run + 1 : 1;
    if (run > best) best = run;
    prev = w;
  }
  return best;
}

// ---- goals ----

/// Progress toward a goal from its habit's logs on/after [since].
/// [valueByDate] maps 'yyyy-MM-dd' to the amount logged that day (1 for a
/// completed check habit).
int goalProgress({required Map<String, int> valueByDate, required String since}) {
  var sum = 0;
  valueByDate.forEach((d, v) {
    if (d.compareTo(since) >= 0) sum += v;
  });
  return sum;
}

/// True for a goal unit meaning hours ("hours", "h", "hrs", "heures", "ساعات"...).
/// A goal in hours linked to a Minutes habit must convert the logged minutes.
bool isHoursUnit(String unit) => const {
      'h', 'hr', 'hrs', 'hour', 'hours', 'heure', 'heures', 'ساعة', 'ساعات'
    }.contains(unit.trim().toLowerCase());

/// Converts a Minutes habit's total into the goal's unit (whole hours for an
/// hours goal, minutes otherwise).
int minutesInGoalUnit(int minutes, String unit) =>
    isHoursUnit(unit) ? minutes ~/ 60 : minutes;

// ---- badges ----

class Milestone {
  const Milestone(this.id, this.title, this.description, this.earned);
  final String id;
  final String title;
  final String description;
  final bool earned;
}

/// Milestones computed purely from the logs; nothing is stored or synced.
List<Milestone> computeBadges({
  required int bestStreak,
  required int totalCompletions,
  required bool perfectWeek,
  required int habitCount,
}) =>
    [
      Milestone('first', 'First step', 'Complete anything once', totalCompletions >= 1),
      Milestone('s7', 'One week', 'Reach a 7-day streak', bestStreak >= 7),
      Milestone('s30', 'One month', 'Reach a 30-day streak', bestStreak >= 30),
      Milestone('s100', 'Centurion', 'Reach a 100-day streak', bestStreak >= 100),
      Milestone('c50', 'Fifty done', '50 completions in total', totalCompletions >= 50),
      Milestone('c250', 'Quarter thousand', '250 completions in total', totalCompletions >= 250),
      Milestone('perfect', 'Perfect week', 'Every habit done on each of the last 7 days', perfectWeek),
      Milestone('many', 'Well rounded', 'Track 5 or more habits', habitCount >= 5),
    ];

/// The [days] date keys starting at [start] (inclusive): a vacation range.
List<String> vacationDates(DateTime start, int days) =>
    [for (var i = 0; i < days; i++) dateKey(addDays(start, i))];
