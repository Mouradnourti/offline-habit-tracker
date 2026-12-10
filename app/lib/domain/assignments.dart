/// Homework / assignments. Stored as goals (unit 'assignment' while open,
/// 'assignment_done' once finished) so they sync like any goal with no extra
/// table. The title holds "subject\u0001task", `targetValue` the priority
/// (1 low .. 3 high) and `deadline` the due day. Pure Dart.
library;

import 'models.dart';
import 'stats.dart';

const assignmentUnit = 'assignment';
const assignmentDoneUnit = 'assignment_done';
const _sep = '\u0001';

bool isAssignmentUnit(String unit) =>
    unit == assignmentUnit || unit == assignmentDoneUnit;

/// The server limits goal titles to 200 characters, so the parts are capped
/// (40 + 1 + 150) to keep the record pushable.
String encodeAssignmentTitle(String subject, String task) {
  String clean(String v, int max) {
    final t = v.replaceAll(_sep, ' ').trim();
    return t.length <= max ? t : t.substring(0, max).trimRight();
  }

  return '${clean(subject, 40)}$_sep${clean(task, 150)}';
}

class Assignment {
  const Assignment({
    required this.id,
    required this.subject,
    required this.task,
    required this.priority,
    required this.due,
    required this.done,
  });

  /// The id of the goal that stores it.
  final String id;
  final String subject;
  final String task;

  /// 1 low, 2 medium, 3 high.
  final int priority;

  /// Due day 'yyyy-MM-dd'.
  final String due;
  final bool done;

  /// Days from [today] to the due day (negative = overdue).
  int daysUntil(String today) =>
      parseDateKey(due).difference(parseDateKey(today)).inDays;
}

/// null when [g] is not an assignment (or has no due day).
Assignment? assignmentFromGoal(Goal g) {
  if (!isAssignmentUnit(g.unit) || g.deadline == null || g.isDeleted) return null;
  final i = g.title.indexOf(_sep);
  final subject = i < 0 ? '' : g.title.substring(0, i);
  final task = i < 0 ? g.title : g.title.substring(i + 1);
  return Assignment(
    id: g.id,
    subject: subject,
    task: task,
    priority: g.targetValue.clamp(1, 3),
    due: g.deadline!,
    done: g.unit == assignmentDoneUnit,
  );
}

/// Open ones first (soonest due, then highest priority), finished ones last.
List<Assignment> sortAssignments(Iterable<Assignment> items) {
  final l = items.toList();
  l.sort((a, b) {
    if (a.done != b.done) return a.done ? 1 : -1;
    final byDue = a.done ? b.due.compareTo(a.due) : a.due.compareTo(b.due);
    if (byDue != 0) return byDue;
    return b.priority.compareTo(a.priority);
  });
  return l;
}

/// Open assignments that are overdue or due within [days] days of [today].
List<Assignment> dueSoon(Iterable<Assignment> items, String today,
        {int days = 3}) =>
    sortAssignments(items.where((a) => !a.done && a.daysUntil(today) <= days));

String dueLabel(int daysUntil) {
  if (daysUntil < -1) return '${-daysUntil} days overdue';
  return switch (daysUntil) {
    -1 => 'Due yesterday',
    0 => 'Due today',
    1 => 'Due tomorrow',
    _ => 'Due in $daysUntil days',
  };
}
