/// Mood is stored as a log of one hidden, system habit (category [moodCategory]),
/// value 1..5. That way it syncs, resolves conflicts and restores exactly like
/// every other log, with no extra table or endpoint.
const moodCategory = '__mood__';

const moodEmojis = ['😞', '😕', '😐', '🙂', '😄'];
const moodLabels = ['Awful', 'Low', 'Okay', 'Good', 'Great'];

class MoodInsight {
  const MoodInsight(this.avgOnActiveDays, this.avgOnQuietDays);
  final double avgOnActiveDays;
  final double avgOnQuietDays;
  double get difference => avgOnActiveDays - avgOnQuietDays;
}

/// Compares average mood on days when at least half your habits were done
/// against the other days. Needs 3+ days of each, otherwise null.
MoodInsight? moodInsight({
  required Map<String, int> moodByDate,
  required Map<String, double> completionByDate,
}) {
  final active = <int>[], quiet = <int>[];
  moodByDate.forEach((date, mood) {
    if (mood < 1 || mood > 5) return;
    ((completionByDate[date] ?? 0) >= 0.5 ? active : quiet).add(mood);
  });
  if (active.length < 3 || quiet.length < 3) return null;
  double avg(List<int> l) => l.reduce((a, b) => a + b) / l.length;
  return MoodInsight(avg(active), avg(quiet));
}
