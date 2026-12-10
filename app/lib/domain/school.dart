/// Marks (grades) and the weekly timetable. Pure Dart.
library;

class SubjectAverage {
  const SubjectAverage(this.subject, this.percent, this.count);
  final String subject;

  /// Weighted average in percent (0..100+).
  final double percent;
  final int count;
}

/// One graded result as the maths sees it.
class MarkInput {
  const MarkInput(this.subject, this.score, this.maxScore, this.weight);
  final String subject;
  final double score;
  final double maxScore;

  /// Relative importance (a final may weigh 3, a quiz 1).
  final int weight;
  double get percent => maxScore <= 0 ? 0 : score / maxScore * 100;
}

/// Weighted average per subject, best first.
List<SubjectAverage> subjectAverages(List<MarkInput> marks) {
  final sums = <String, double>{}, weights = <String, int>{}, counts = <String, int>{};
  for (final m in marks) {
    if (m.maxScore <= 0 || m.weight <= 0) continue;
    sums[m.subject] = (sums[m.subject] ?? 0) + m.percent * m.weight;
    weights[m.subject] = (weights[m.subject] ?? 0) + m.weight;
    counts[m.subject] = (counts[m.subject] ?? 0) + 1;
  }
  return [
    for (final s in sums.keys)
      SubjectAverage(s, sums[s]! / weights[s]!, counts[s]!)
  ]..sort((a, b) => b.percent.compareTo(a.percent));
}

/// Average over all subjects, each subject counting once. Null with no marks.
double? overallAverage(List<SubjectAverage> subjects) => subjects.isEmpty
    ? null
    : subjects.map((s) => s.percent).reduce((a, b) => a + b) / subjects.length;

/// What percentage the next assessment (weight [nextWeight]) must reach to end
/// with [targetPercent] overall, given the marks so far. Null if there are no
/// marks yet or [nextWeight] is not positive. The result may exceed 100
/// (not reachable) or be negative (already safe).
double? neededOnNext({
  required List<MarkInput> marks,
  required double targetPercent,
  required int nextWeight,
}) {
  if (nextWeight <= 0) return null;
  var sum = 0.0;
  var weight = 0;
  for (final m in marks) {
    if (m.maxScore <= 0 || m.weight <= 0) continue;
    sum += m.percent * m.weight;
    weight += m.weight;
  }
  if (weight == 0) return null;
  return (targetPercent * (weight + nextWeight) - sum) / nextWeight;
}

// ---------------------------------------------------------------- timetable

/// A weekly class. Times are minutes after midnight.
class LessonSlot {
  const LessonSlot({
    required this.id,
    required this.subject,
    required this.weekday,
    required this.startMin,
    required this.endMin,
  });
  final String id;
  final String subject;

  /// 1 = Monday ... 7 = Sunday (DateTime.weekday).
  final int weekday;
  final int startMin;
  final int endMin;
}

String formatMinutes(int m) {
  final h = (m ~/ 60) % 24, mm = m % 60;
  return '${h.toString().padLeft(2, '0')}:${mm.toString().padLeft(2, '0')}';
}

/// Classes on [weekday], earliest first.
List<LessonSlot> lessonsOn(List<LessonSlot> all, int weekday) =>
    all.where((l) => l.weekday == weekday).toList()
      ..sort((a, b) => a.startMin.compareTo(b.startMin));

/// True if two slots on the same weekday overlap in time.
bool slotsOverlap(LessonSlot a, LessonSlot b) =>
    a.weekday == b.weekday && a.startMin < b.endMin && b.startMin < a.endMin;

/// The first class that has not ended yet today ([nowMin] = minutes since
/// midnight), or null. [weekday] is today's DateTime.weekday.
LessonSlot? nextLessonToday(List<LessonSlot> all, int weekday, int nowMin) {
  for (final l in lessonsOn(all, weekday)) {
    if (l.endMin > nowMin) return l;
  }
  return null;
}
