/// Turns today's classes and to-dos into a time-boxed plan: study blocks are
/// placed in the free gaps between classes, most important first. Pure Dart.
library;

import 'school.dart';

enum PlanKind { lesson, exam, homework, cards, habit }

class PlanTask {
  const PlanTask(this.title, this.minutes, this.priority, this.kind);
  final String title;
  final int minutes;

  /// Higher goes first.
  final int priority;
  final PlanKind kind;
}

class PlanBlock {
  const PlanBlock(this.startMin, this.endMin, this.title, this.kind);
  final int startMin, endMin;
  final String title;
  final PlanKind kind;
  int get minutes => endMin - startMin;
}

class DayPlan {
  const DayPlan(this.blocks, this.unplaced, this.freeMinutes);

  /// Classes and study blocks in time order.
  final List<PlanBlock> blocks;

  /// Tasks (with the minutes that did not fit) that found no room today.
  final List<PlanTask> unplaced;

  /// Free minutes that were available from now until the end of the day.
  final int freeMinutes;
}

int _roundUp(int m, int step) => (m + step - 1) ~/ step * step;

/// [lessons] are today's classes. [nowMin] is minutes since midnight; nothing
/// is planned in the past. Study blocks are at most [maxBlock] minutes, at
/// least [minBlock] (except a task's last bit), with [breakMin] between
/// consecutive blocks.
DayPlan planDay({
  required List<LessonSlot> lessons,
  required List<PlanTask> tasks,
  required int nowMin,
  int dayStart = 8 * 60,
  int dayEnd = 22 * 60,
  int maxBlock = 50,
  int minBlock = 15,
  int breakMin = 10,
}) {
  final start = _roundUp(nowMin > dayStart ? nowMin : dayStart, 5);
  final sorted = [...lessons]..sort((a, b) => a.startMin.compareTo(b.startMin));

  // Free gaps between classes inside [start, dayEnd].
  final gaps = <(int, int)>[];
  var cursor = start;
  for (final l in sorted) {
    if (l.endMin <= cursor) continue;
    if (l.startMin > cursor) {
      final e = l.startMin < dayEnd ? l.startMin : dayEnd;
      if (e > cursor) gaps.add((cursor, e));
    }
    if (l.endMin > cursor) cursor = l.endMin;
  }
  if (cursor < dayEnd) gaps.add((cursor, dayEnd));

  final queue = [
    for (final t in tasks)
      if (t.minutes > 0) [t, t.minutes]
  ];
  // Stable: higher priority first, then the longer task.
  queue.sort((a, b) {
    final ta = a[0] as PlanTask, tb = b[0] as PlanTask;
    final p = tb.priority.compareTo(ta.priority);
    return p != 0 ? p : tb.minutes.compareTo(ta.minutes);
  });

  final blocks = <PlanBlock>[
    for (final l in sorted)
      if (l.endMin > start) PlanBlock(l.startMin, l.endMin, l.subject, PlanKind.lesson)
  ];

  for (final g in gaps) {
    var at = g.$1;
    while (queue.isNotEmpty && g.$2 - at >= minBlock) {
      final t = queue.first[0] as PlanTask;
      final left = queue.first[1] as int;
      final room = g.$2 - at;
      var chunk = left < maxBlock ? left : maxBlock;
      if (chunk > room) chunk = room;
      // Do not leave a sliver smaller than minBlock behind.
      if (left - chunk > 0 && left - chunk < minBlock && chunk > minBlock) {
        chunk = left - minBlock;
      }
      if (chunk < minBlock && chunk < left) break; // does not fit in this gap
      blocks.add(PlanBlock(at, at + chunk, t.title, t.kind));
      at += chunk + breakMin;
      if (left - chunk <= 0) {
        queue.removeAt(0);
      } else {
        queue.first[1] = left - chunk;
      }
    }
  }

  blocks.sort((a, b) => a.startMin.compareTo(b.startMin));
  var free = 0;
  for (final g in gaps) {
    free += g.$2 - g.$1;
  }
  return DayPlan(
    blocks,
    [
      for (final q in queue)
        PlanTask((q[0] as PlanTask).title, q[1] as int, (q[0] as PlanTask).priority,
            (q[0] as PlanTask).kind)
    ],
    free,
  );
}
