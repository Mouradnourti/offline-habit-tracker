/// The evening "habits left today" nudge. Pure Dart.
library;

class Nudge {
  const Nudge(this.minutes, this.body);

  /// Minutes after midnight to show it.
  final int minutes;
  final String body;
}

const nudgeTitle = 'Habits left today';

/// What to show today, or null when nothing is left or the time has passed.
/// [incomplete] is the number of habits scheduled today and not done,
/// [atRiskStreak] the longest running streak among them.
Nudge? nudgeFor({
  required int incomplete,
  required int atRiskStreak,
  required int nowMin,
  int atMin = 20 * 60,
}) {
  if (incomplete <= 0 || nowMin >= atMin) return null;
  final left = incomplete == 1 ? '1 habit left today' : '$incomplete habits left today';
  final body = atRiskStreak >= 3
      ? '$left. Do not break your $atRiskStreak-day streak.'
      : '$left. Finish them before bed.';
  return Nudge(atMin, body);
}

/// Shown on days the app has not been opened, so a lapse is still caught.
const genericNudgeBody = 'Have you done today\'s habits? A quick check-in keeps your streak.';
