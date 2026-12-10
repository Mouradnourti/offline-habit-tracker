/// Spaced repetition (a simplified SM-2). Pure Dart, no Flutter or Drift.
library;

import 'dart:math';

import 'stats.dart';

enum Grade { again, hard, good, easy }

/// The part of a flashcard the scheduler reads and writes.
class CardSchedule {
  const CardSchedule({
    this.ease = 250,
    this.intervalDays = 0,
    this.reps = 0,
    this.lapses = 0,
    required this.due,
  });

  /// Ease factor x100 (250 = intervals grow 2.5x). Never below [minEase].
  final int ease;
  final int intervalDays;

  /// Consecutive successful reviews; reset by "again".
  final int reps;
  final int lapses;

  /// Calendar day 'yyyy-MM-dd' (no time zone).
  final String due;

  static const minEase = 130;

  /// A new card is due immediately.
  factory CardSchedule.fresh(String today) => CardSchedule(due: today);

  bool isDue(String today) => due.compareTo(today) <= 0;
  bool get isNew => reps == 0 && lapses == 0 && intervalDays == 0;
}

/// Returns the schedule after answering with [grade] on [today].
///
/// * again: relearn, due tomorrow, ease -20, counted as a lapse
/// * hard : interval x1.2 (at least +1 day), ease -15
/// * good : 1 day, then 3 days, then interval x ease
/// * easy : 4 days, then interval x ease x1.3, ease +15
///
/// Once a card has been reviewed, the answers always keep their order:
/// hard < good < easy (otherwise "hard" and "good" could both say 3 days).
CardSchedule schedule(CardSchedule s, Grade grade, String today) {
  var ease = s.ease;
  var reps = s.reps;
  var lapses = s.lapses;
  int days;

  switch (grade) {
    case Grade.again:
      ease = (ease - 20).clamp(CardSchedule.minEase, 400);
      reps = 0;
      lapses++;
      days = 1;
    case Grade.hard:
      ease = (ease - 15).clamp(CardSchedule.minEase, 400);
      reps++;
      days = _hardDays(s);
    case Grade.good:
      days = _goodDays(s);
      reps++;
    case Grade.easy:
      ease = (ease + 15).clamp(CardSchedule.minEase, 400);
      days = _easyDays(s);
      reps++;
  }
  days = days.clamp(1, 3650);
  return CardSchedule(
    ease: ease,
    intervalDays: days,
    reps: reps,
    lapses: lapses,
    due: dateKey(addDays(parseDateKey(today), days)),
  );
}

int _hardDays(CardSchedule s) =>
    (s.intervalDays * 1.2).round().clamp(s.intervalDays + 1, 3650);

int _goodDays(CardSchedule s) {
  final days = s.reps == 0
      ? 1
      : s.reps == 1
          ? 3
          : (s.intervalDays * s.ease / 100).round();
  return s.reps == 0 ? days : max(days, _hardDays(s) + 1);
}

int _easyDays(CardSchedule s) {
  final days = s.reps == 0
      ? 4
      : (s.intervalDays * min(s.ease + 15, 400) / 100 * 1.3).round();
  return max(days, _goodDays(s) + 1);
}

/// How long until the next review for each answer, for the button labels.
Map<Grade, int> previewDays(CardSchedule s, String today) => {
      for (final g in Grade.values)
        g: parseDateKey(schedule(s, g, today).due)
            .difference(parseDateKey(today))
            .inDays,
    };

/// "1d", "3d", "2w", "5mo"...
String shortInterval(int days) {
  if (days < 14) return '${days}d';
  if (days < 60) return '${(days / 7).round()}w';
  return '${(days / 30).round()}mo';
}
