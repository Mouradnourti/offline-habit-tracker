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

/// Flashcards as tab-separated "deck, front, back" - opens in a spreadsheet
/// and imports into Anki or back into this app.
String cardsToTsv(List<Flashcard> cards) {
  String f(String v) {
    if (!v.contains('\t') && !v.contains('\n') && !v.contains('\r') && !v.contains('"')) {
      return v;
    }
    return '"${v.replaceAll('"', '""')}"';
  }

  final b = StringBuffer();
  for (final c in cards) {
    b.write('${f(c.deck)}\t${f(c.front)}\t${f(c.back)}\n');
  }
  return b.toString();
}

/// One row per mark, oldest first.
String marksToCsv(List<Mark> marks) {
  final rows = [...marks]..sort((a, b) => a.date.compareTo(b.date));
  final b = StringBuffer('date,subject,title,score,max_score,percent,weight\r\n');
  for (final m in rows) {
    b.write([
      m.date,
      csvEscape(m.subject),
      csvEscape(m.title),
      m.score,
      m.maxScore,
      m.percent.toStringAsFixed(1),
      m.weight,
    ].join(','));
    b.write('\r\n');
  }
  return b.toString();
}
