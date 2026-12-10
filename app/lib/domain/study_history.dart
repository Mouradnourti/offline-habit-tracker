/// Study session history and flashcard statistics. Pure Dart.
library;

import 'models.dart';
import 'stats.dart';

/// One logged amount of study time.
typedef StudyEntry = ({String date, String habitId, int minutes});

class StudyDay {
  const StudyDay(this.date, this.total, this.byHabit);
  final String date;
  final int total;

  /// Minutes per habit id, largest first.
  final List<MapEntry<String, int>> byHabit;
}

/// Days with study time, newest first, limited to the last [days] days
/// (including [today]).
List<StudyDay> studyTimeline(List<StudyEntry> entries, String today,
    {int days = 30}) {
  final from = dateKey(addDays(parseDateKey(today), -(days - 1)));
  final per = <String, Map<String, int>>{};
  for (final e in entries) {
    if (e.minutes <= 0 || e.date.compareTo(from) < 0 || e.date.compareTo(today) > 0) {
      continue;
    }
    final m = per.putIfAbsent(e.date, () => {});
    m[e.habitId] = (m[e.habitId] ?? 0) + e.minutes;
  }
  final out = [
    for (final d in per.entries)
      StudyDay(
        d.key,
        d.value.values.fold(0, (a, b) => a + b),
        d.value.entries.toList()..sort((a, b) => b.value.compareTo(a.value)),
      )
  ]..sort((a, b) => b.date.compareTo(a.date));
  return out;
}

/// Total minutes in the 7 days ending [today] and in the 7 days before that.
({int thisWeek, int lastWeek}) weekTotals(List<StudyEntry> entries, String today) {
  final t = parseDateKey(today);
  final a = dateKey(addDays(t, -6));
  final b = dateKey(addDays(t, -13));
  final c = dateKey(addDays(t, -7));
  var thisWeek = 0, lastWeek = 0;
  for (final e in entries) {
    if (e.minutes <= 0) continue;
    if (e.date.compareTo(a) >= 0 && e.date.compareTo(today) <= 0) {
      thisWeek += e.minutes;
    } else if (e.date.compareTo(b) >= 0 && e.date.compareTo(c) <= 0) {
      lastWeek += e.minutes;
    }
  }
  return (thisWeek: thisWeek, lastWeek: lastWeek);
}

class DeckStats {
  const DeckStats({
    required this.total,
    required this.newCards,
    required this.learning,
    required this.mature,
    required this.dueToday,
    required this.retention,
    required this.hardest,
  });

  final int total;

  /// Never reviewed.
  final int newCards;

  /// Reviewed, interval under 21 days.
  final int learning;

  /// Interval of 21 days or more.
  final int mature;
  final int dueToday;

  /// Share of reviews that were not lapses (null before any review).
  final double? retention;

  /// Up to 5 cards with the most lapses (only cards that lapsed).
  final List<Flashcard> hardest;
}

DeckStats deckStats(List<Flashcard> cards, String today) {
  var newC = 0, learning = 0, mature = 0, due = 0, reps = 0, lapses = 0;
  for (final c in cards) {
    if (c.reps == 0 && c.lapses == 0) {
      newC++;
    } else if (c.intervalDays >= 21) {
      mature++;
    } else {
      learning++;
    }
    if (c.due.compareTo(today) <= 0) due++;
    reps += c.reps;
    lapses += c.lapses;
  }
  final hard = cards.where((c) => c.lapses > 0).toList()
    ..sort((a, b) => b.lapses.compareTo(a.lapses));
  return DeckStats(
    total: cards.length,
    newCards: newC,
    learning: learning,
    mature: mature,
    dueToday: due,
    retention: reps + lapses == 0 ? null : reps / (reps + lapses),
    hardest: hard.take(5).toList(),
  );
}
