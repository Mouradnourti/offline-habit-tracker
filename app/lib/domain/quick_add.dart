/// Natural-language quick add for homework: "Math sheet 4 friday !high #Maths".
/// Pure Dart.
library;

import 'stats.dart';

class QuickTask {
  const QuickTask(this.task, this.subject, this.due, this.priority);
  final String task;
  final String subject;

  /// 'yyyy-MM-dd'.
  final String due;

  /// 1 low, 2 medium, 3 high.
  final int priority;
}

const _weekdays = {
  'mon': 1, 'monday': 1, 'tue': 2, 'tues': 2, 'tuesday': 2, 'wed': 3,
  'wednesday': 3, 'thu': 4, 'thur': 4, 'thurs': 4, 'thursday': 4, 'fri': 5,
  'friday': 5, 'sat': 6, 'saturday': 6, 'sun': 7, 'sunday': 7,
};

final _iso = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// Understands: today, tomorrow / tmrw, a weekday name (the next one, never
/// today), "next week", "in 3 days", an ISO date; `!high` `!med` `!low` (or
/// !1-!3); `#subject` (underscores become spaces). Without a date the task is
/// due tomorrow. The last date phrase wins. Returns null if no task text is
/// left.
QuickTask? parseQuickTask(String input, String today) {
  final tokens = input.trim().split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
  final base = parseDateKey(today);
  String? due;
  var priority = 2;
  var subject = '';
  final used = <int>{};

  for (var i = 0; i < tokens.length; i++) {
    final t = tokens[i].toLowerCase();
    if (t.startsWith('#') && t.length > 1) {
      subject = tokens[i].substring(1).replaceAll('_', ' ');
      used.add(i);
    } else if (t.startsWith('!') && t.length > 1) {
      final p = switch (t.substring(1)) {
        'high' || 'h' || '3' => 3,
        'med' || 'medium' || 'm' || '2' => 2,
        'low' || 'l' || '1' => 1,
        _ => null,
      };
      if (p != null) {
        priority = p;
        used.add(i);
      }
    }
  }

  // Dates: scan from the end so the last phrase wins.
  for (var i = tokens.length - 1; i >= 0 && due == null; i--) {
    if (used.contains(i)) continue;
    final t = tokens[i].toLowerCase();
    if (t == 'today') {
      due = today;
      used.add(i);
    } else if (t == 'tomorrow' || t == 'tmrw' || t == 'tmr') {
      due = dateKey(addDays(base, 1));
      used.add(i);
    } else if (_iso.hasMatch(t)) {
      due = t;
      used.add(i);
    } else if (_weekdays.containsKey(t)) {
      var d = _weekdays[t]! - base.weekday;
      if (d <= 0) d += 7;
      due = dateKey(addDays(base, d));
      used.add(i);
    } else if (t == 'week' && i > 0 && tokens[i - 1].toLowerCase() == 'next') {
      due = dateKey(addDays(base, 7));
      used..add(i)..add(i - 1);
    } else if ((t == 'days' || t == 'day') && i >= 2) {
      final n = int.tryParse(tokens[i - 1]);
      if (n != null && tokens[i - 2].toLowerCase() == 'in' && n >= 0 && n <= 365) {
        due = dateKey(addDays(base, n));
        used..add(i)..add(i - 1)..add(i - 2);
      }
    }
  }

  final text = [
    for (var i = 0; i < tokens.length; i++)
      if (!used.contains(i)) tokens[i]
  ].join(' ').trim();
  if (text.isEmpty) return null;
  return QuickTask(text, subject, due ?? dateKey(addDays(base, 1)), priority);
}
