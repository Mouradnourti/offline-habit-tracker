/// Plain-language insights computed from the user's own history. Pure Dart.
library;

import 'mood.dart';
import 'stats.dart';

class Insight {
  const Insight(this.emoji, this.title, this.detail);
  final String emoji;
  final String title;
  final String detail;
}

const _weekdays = [
  'Mondays', 'Tuesdays', 'Wednesdays', 'Thursdays', 'Fridays', 'Saturdays', 'Sundays'
];

/// [completedByHabit]: habit name -> days ('yyyy-MM-dd') it was completed.
/// [studyMinutesByDate]: day -> study minutes. [moodByDate]: day -> 1..5.
///
/// Returns at most [max] insights, most useful first. Each rule needs enough
/// data to say something real, otherwise it stays silent.
List<Insight> buildInsights({
  required Map<String, Set<String>> completedByHabit,
  required Map<String, int> studyMinutesByDate,
  required Map<String, int> moodByDate,
  required String today,
  int max = 4,
}) {
  final now = parseDateKey(today);
  String key(int daysAgo) => dateKey(addDays(now, -daysAgo));
  bool within(String d, int from, int to) {
    final ago = now.difference(parseDateKey(d)).inDays;
    return ago >= from && ago <= to;
  }

  final out = <Insight>[];

  // 1) at-risk habit: was going well, nothing in the last 7 days.
  String? slipping;
  var slippingBefore = 0;
  completedByHabit.forEach((name, days) {
    final before = days.where((d) => within(d, 7, 20)).length;
    final recent = days.where((d) => within(d, 0, 6)).length;
    if (recent == 0 && before >= 5 && before > slippingBefore) {
      slipping = name;
      slippingBefore = before;
    }
  });
  if (slipping != null) {
    out.add(Insight('⚠️', '$slipping is slipping',
        'You did it $slippingBefore times in the two weeks before, but not at all in the last 7 days. Do it once today to restart.'));
  }

  // 2) momentum: last 14 days vs the 14 before.
  var recent = 0, prior = 0;
  for (final days in completedByHabit.values) {
    for (final d in days) {
      if (within(d, 0, 13)) recent++;
      if (within(d, 14, 27)) prior++;
    }
  }
  if (prior >= 6) {
    final change = ((recent - prior) / prior * 100).round();
    if (change >= 15) {
      out.add(Insight('📈', 'Up $change% on the last two weeks',
          '$recent check-ins in the last 14 days, against $prior in the 14 before.'));
    } else if (change <= -15) {
      out.add(Insight('📉', 'Down ${-change}% on the last two weeks',
          '$recent check-ins in the last 14 days, against $prior in the 14 before. A small habit today gets you moving again.'));
    }
  }

  // 3) best and weakest weekday over the last 8 weeks.
  final byWeekday = List<int>.filled(7, 0);
  var total = 0;
  for (final days in completedByHabit.values) {
    for (final d in days) {
      if (within(d, 0, 55)) {
        byWeekday[parseDateKey(d).weekday - 1]++;
        total++;
      }
    }
  }
  if (total >= 20) {
    var best = 0, worst = 0;
    for (var i = 1; i < 7; i++) {
      if (byWeekday[i] > byWeekday[best]) best = i;
      if (byWeekday[i] < byWeekday[worst]) worst = i;
    }
    if (byWeekday[best] >= byWeekday[worst] * 1.5 && byWeekday[best] > byWeekday[worst]) {
      out.add(Insight('📅', '${_weekdays[best]} are your best day',
          '${byWeekday[best]} check-ins on ${_weekdays[best]} vs ${byWeekday[worst]} on ${_weekdays[worst]} over the last 8 weeks.'));
    }
  }

  // 4) when you study most.
  final studyByWeekday = List<int>.filled(7, 0);
  var studyTotal = 0;
  studyMinutesByDate.forEach((d, m) {
    if (m > 0 && within(d, 0, 55)) {
      studyByWeekday[parseDateKey(d).weekday - 1] += m;
      studyTotal += m;
    }
  });
  if (studyTotal >= 180) {
    var best = 0;
    for (var i = 1; i < 7; i++) {
      if (studyByWeekday[i] > studyByWeekday[best]) best = i;
    }
    final share = (studyByWeekday[best] / studyTotal * 100).round();
    if (share >= 25) {
      out.add(Insight('📚', 'You study most on ${_weekdays[best]}',
          '$share% of your study time over the last 8 weeks. Protect that slot before exams.'));
    }
  }

  // 5) mood and activity.
  final completionByDate = <String, double>{};
  final dayCounts = <String, int>{};
  for (final days in completedByHabit.values) {
    for (final d in days) {
      dayCounts[d] = (dayCounts[d] ?? 0) + 1;
    }
  }
  final habitCount = completedByHabit.length;
  if (habitCount > 0) {
    dayCounts.forEach((d, n) => completionByDate[d] = n / habitCount);
    for (var i = 0; i < 60; i++) {
      completionByDate.putIfAbsent(key(i), () => 0);
    }
    final m = moodInsight(
        moodByDate: moodByDate, completionByDate: completionByDate);
    if (m != null && m.difference.abs() >= 0.3) {
      out.add(m.difference > 0
          ? Insight('😄', 'You feel better on active days',
              'Average mood ${m.avgOnActiveDays.toStringAsFixed(1)} on days you do most of your habits, ${m.avgOnQuietDays.toStringAsFixed(1)} on the others.')
          : Insight('🫶', 'Busy days weigh on you',
              'Average mood ${m.avgOnActiveDays.toStringAsFixed(1)} on very active days vs ${m.avgOnQuietDays.toStringAsFixed(1)} otherwise. Plan rest too.'));
    }
  }

  return out.take(max).toList();
}
