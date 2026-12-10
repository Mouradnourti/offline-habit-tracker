/// Text shown on the home-screen widget. Pure so it is unit-tested.
library;

({String headline, String detail}) widgetSummary({
  required int total,
  required int done,
  required int bestStreak,
}) {
  if (total == 0) {
    return (headline: 'Habit Tracker', detail: 'Add your first habit');
  }
  final headline = done >= total ? 'All done today 🎉' : '$done of $total done today';
  final detail = bestStreak > 0
      ? 'Best streak: $bestStreak ${bestStreak == 1 ? 'day' : 'days'}'
      : 'Start a streak today';
  return (headline: headline, detail: detail);
}
