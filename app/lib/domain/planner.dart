/// Exam study planner. Pure Dart.
library;

import 'stats.dart';

/// Goals with this unit are exams: the goal's title is the exam, `deadline`
/// the exam day and `targetValue` the total study minutes planned.
const examUnit = 'exam';

enum ExamStatus { done, onTrack, behind, passed }

class ExamPlan {
  const ExamPlan({
    required this.daysLeft,
    required this.remainingMinutes,
    required this.dailyMinutes,
    required this.status,
  });

  /// Days until the exam day (0 = today, negative = already passed).
  final int daysLeft;
  final int remainingMinutes;

  /// Minutes per day, from today until the exam day inclusive, to finish on time.
  final int dailyMinutes;
  final ExamStatus status;
}

/// [totalMinutes] is the plan, [doneMinutes] what was already studied for this
/// exam since [startDay] (the day the plan was created).
ExamPlan examPlan({
  required int totalMinutes,
  required int doneMinutes,
  required String startDay,
  required String examDay,
  required String today,
}) {
  final t = parseDateKey(today);
  final daysLeft = parseDateKey(examDay).difference(t).inDays;
  final remaining = (totalMinutes - doneMinutes).clamp(0, 1 << 30);

  if (remaining == 0) {
    return ExamPlan(
        daysLeft: daysLeft,
        remainingMinutes: 0,
        dailyMinutes: 0,
        status: ExamStatus.done);
  }
  if (daysLeft < 0) {
    return ExamPlan(
        daysLeft: daysLeft,
        remainingMinutes: remaining,
        dailyMinutes: 0,
        status: ExamStatus.passed);
  }

  final daily = (remaining / (daysLeft + 1)).ceil();

  // Behind: after at least 3 days, the pace so far is clearly below what the
  // original plan needed per day.
  final elapsed = t.difference(parseDateKey(startDay)).inDays;
  final planDays = parseDateKey(examDay).difference(parseDateKey(startDay)).inDays + 1;
  final plannedPace = planDays <= 0 ? 0 : totalMinutes / planDays;
  final actualPace = elapsed <= 0 ? 0 : doneMinutes / elapsed;
  final behind = elapsed >= 3 && actualPace < plannedPace * 0.7;

  return ExamPlan(
    daysLeft: daysLeft,
    remainingMinutes: remaining,
    dailyMinutes: daily,
    status: behind ? ExamStatus.behind : ExamStatus.onTrack,
  );
}
