/// Gentle progression: every completed check-in is 1 XP.
/// Level n needs 5 * n * (n - 1) XP in total (level 2 at 10, 3 at 30, 4 at 60 ...).
class LevelInfo {
  const LevelInfo(this.level, this.xp, this.xpIntoLevel, this.xpForNext);
  final int level;
  final int xp;
  final int xpIntoLevel;
  final int xpForNext;
  double get progress => xpForNext == 0 ? 0 : xpIntoLevel / xpForNext;
}

int xpForLevel(int level) => 5 * level * (level - 1);

LevelInfo levelFor(int xp) {
  if (xp < 0) xp = 0;
  var level = 1;
  while (xp >= xpForLevel(level + 1)) {
    level++;
  }
  final base = xpForLevel(level);
  return LevelInfo(level, xp, xp - base, xpForLevel(level + 1) - base);
}

const _quotes = [
  'Small steps, every day.',
  'Consistency beats intensity.',
  'Show up. The rest follows.',
  "Don't break the chain.",
  'One habit at a time.',
  'Progress, not perfection.',
  'You are what you repeatedly do.',
];

/// Same quote all day, a different one tomorrow.
String quoteFor(DateTime day) =>
    _quotes[DateTime(day.year, day.month, day.day).difference(DateTime(2020)).inDays % _quotes.length];

String greetingFor(DateTime now) => now.hour < 12
    ? 'Good morning'
    : now.hour < 18
        ? 'Good afternoon'
        : 'Good evening';

/// Streak freezes: one is earned per 7 completed check-ins; skipping a day
/// (which keeps a streak alive) spends one.
int freezesAvailable({required int completions, required int skippedDays}) {
  final n = completions ~/ 7 - skippedDays;
  return n < 0 ? 0 : n;
}

/// Total minutes per category (blank category -> "Other"), biggest first.
List<({String category, int minutes})> minutesByCategory(
    Iterable<({String category, int minutes})> entries) {
  final m = <String, int>{};
  for (final e in entries) {
    if (e.minutes <= 0) continue;
    final k = e.category.trim().isEmpty ? 'Other' : e.category.trim();
    m[k] = (m[k] ?? 0) + e.minutes;
  }
  return [for (final e in m.entries) (category: e.key, minutes: e.value)]
    ..sort((a, b) => b.minutes.compareTo(a.minutes));
}

/// 0 morning, 1 afternoon, 2 evening (for localized greetings).
int greetingSlot(DateTime now) => now.hour < 12 ? 0 : now.hour < 18 ? 1 : 2;

/// Stable per day, indexes the localized quote list.
int quoteIndex(DateTime day) =>
    DateTime(day.year, day.month, day.day).difference(DateTime(2020)).inDays % 7;
