/// Ready-made multi-day challenges. A challenge is stored as a habit plus a
/// goal with unit [challengeUnit], so it syncs and restores like everything
/// else. Pure Dart.
library;

import 'models.dart';
import 'stats.dart';

const challengeUnit = 'challenge';

class ChallengeTemplate {
  const ChallengeTemplate({
    required this.id,
    required this.title,
    required this.emoji,
    required this.days,
    required this.blurb,
    required this.habitName,
    this.kind = HabitKind.check,
    this.target = 1,
    this.unit = '',
    this.category = '',
    this.color = 0,
  });
  final String id;
  final String title;
  final String emoji;
  final int days;
  final String blurb;
  final String habitName;
  final String kind;
  final int target;
  final String unit;
  final String category;
  final int color;
}

const challengeCatalog = <ChallengeTemplate>[
  ChallengeTemplate(
      id: 'study14',
      title: '14-day study sprint',
      emoji: '📚',
      days: 14,
      blurb: '25 focused minutes every day for two weeks.',
      habitName: 'Study sprint',
      kind: HabitKind.duration,
      target: 25,
      category: 'Study',
      color: 0),
  ChallengeTemplate(
      id: 'read30',
      title: '30 days of reading',
      emoji: '📖',
      days: 30,
      blurb: '10 pages a day builds a book a month.',
      habitName: 'Read 10 pages',
      kind: HabitKind.count,
      target: 10,
      unit: 'pages',
      category: 'Study',
      color: 4),
  ChallengeTemplate(
      id: 'water21',
      title: '21-day hydration',
      emoji: '💧',
      days: 21,
      blurb: 'Eight glasses of water, every day for three weeks.',
      habitName: 'Drink water',
      kind: HabitKind.count,
      target: 8,
      unit: 'glasses',
      category: 'Health',
      color: 6),
  ChallengeTemplate(
      id: 'move30',
      title: '30-day movement',
      emoji: '🏃',
      days: 30,
      blurb: '15 minutes of exercise a day.',
      habitName: 'Move 15 minutes',
      kind: HabitKind.duration,
      target: 15,
      category: 'Health',
      color: 2),
  ChallengeTemplate(
      id: 'gratitude7',
      title: '7-day gratitude',
      emoji: '🙏',
      days: 7,
      blurb: 'Write one thing you are grateful for each day.',
      habitName: 'Gratitude note',
      category: 'Mind',
      color: 5),
  ChallengeTemplate(
      id: 'earlybird14',
      title: '14-day early start',
      emoji: '🌅',
      days: 14,
      blurb: 'Start your most important task before 9am.',
      habitName: 'Early start',
      category: 'Routine',
      color: 3),
];

/// Where a challenge stands.
class ChallengeProgress {
  const ChallengeProgress({
    required this.total,
    required this.done,
    required this.daysLeft,
    required this.missed,
  });

  final int total;

  /// Days completed so far.
  final int done;

  /// Days remaining after today (0 on the last day, negative once over).
  final int daysLeft;

  /// Days already passed without a check-in (today is not counted).
  final int missed;

  bool get finished => done >= total;
  bool get over => daysLeft < 0;
  double get fraction => total == 0 ? 0 : (done / total).clamp(0.0, 1.0);

  /// Can still be completed: the days left (incl. today) cover what is missing.
  bool get reachable => finished || (total - done) <= daysLeft + 1;
}

/// [startDay] and [today] are 'yyyy-MM-dd'. The challenge lasts [total] days
/// from [startDay] inclusive; only check-ins inside that window count.
ChallengeProgress challengeProgress({
  required int total,
  required Set<String> completedDays,
  required String startDay,
  required String today,
}) {
  final start = parseDateKey(startDay);
  final end = addDays(start, total - 1);
  final now = parseDateKey(today);
  final done = completedDays.where((d) {
    final x = parseDateKey(d);
    return !x.isBefore(start) && !x.isAfter(end);
  }).length;
  final elapsed = (now.difference(start).inDays).clamp(0, total); // days before today
  final doneBeforeToday = completedDays.where((d) {
    final x = parseDateKey(d);
    return !x.isBefore(start) && x.isBefore(now) && !x.isAfter(end);
  }).length;
  return ChallengeProgress(
    total: total,
    done: done,
    daysLeft: end.difference(now).inDays,
    missed: (elapsed - doneBeforeToday).clamp(0, total),
  );
}
