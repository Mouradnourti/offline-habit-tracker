/// Pure CSV export of the daily log. No Flutter imports so it is unit-tested.
library;

import 'models.dart';

String csvEscape(String v) =>
    (v.contains(',') || v.contains('"') || v.contains('\n') || v.contains('\r'))
        ? '"${v.replaceAll('"', '""')}"'
        : v;

/// One row per log, oldest first. [habitNames] maps habit id to display name.
String logsToCsv(List<HabitLog> logs, Map<String, String> habitNames) {
  final rows = [...logs]..sort((a, b) {
      final c = a.date.compareTo(b.date);
      return c != 0 ? c : (habitNames[a.habitId] ?? '').compareTo(habitNames[b.habitId] ?? '');
    });
  final b = StringBuffer('date,habit,done,skipped,value,note\r\n');
  for (final l in rows) {
    b.write([
      l.date,
      csvEscape(habitNames[l.habitId] ?? l.habitId),
      l.completed ? 'yes' : 'no',
      l.skipped ? 'yes' : 'no',
      l.value,
      csvEscape(l.note),
    ].join(','));
    b.write('\r\n');
  }
  return b.toString();
}
