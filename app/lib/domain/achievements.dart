/// Badges earned from what the user has done. Derived, never stored, so they
/// need no sync and cannot get out of step. Pure Dart.
library;

class AchievementStats {
  const AchievementStats({
    this.bestStreak = 0,
    this.checkIns = 0,
    this.habits = 0,
    this.cardsReviewed = 0,
    this.cards = 0,
    this.studyMinutes = 0,
    this.examsDone = 0,
    this.challengesDone = 0,
    this.marks = 0,
    this.assignmentsDone = 0,
    this.moodDays = 0,
  });
  final int bestStreak, checkIns, habits, cardsReviewed, cards;
  final int studyMinutes, examsDone, challengesDone, marks, assignmentsDone, moodDays;
}

class Achievement {
  const Achievement(this.id, this.emoji, this.title, this.blurb, this.target,
      this.current);
  final String id, emoji, title, blurb;
  final int target;
  final int current;

  bool get unlocked => current >= target;
  double get fraction => target == 0 ? 1 : (current / target).clamp(0.0, 1.0);
}

List<Achievement> achievements(AchievementStats s) => [
      Achievement('first', '🌱', 'First step', 'Check in once.', 1, s.checkIns),
      Achievement('checkins50', '✅', 'Getting going', '50 check-ins.', 50, s.checkIns),
      Achievement('checkins500', '🏅', 'Rock solid', '500 check-ins.', 500, s.checkIns),
      Achievement('streak7', '🔥', 'One week', 'A 7-day streak.', 7, s.bestStreak),
      Achievement('streak30', '🚀', 'One month', 'A 30-day streak.', 30, s.bestStreak),
      Achievement('streak100', '👑', 'Hundred club', 'A 100-day streak.', 100, s.bestStreak),
      Achievement('habits5', '🧩', 'Full toolkit', 'Track 5 habits.', 5, s.habits),
      Achievement('study10h', '📚', 'Ten hours', 'Study for 10 hours.', 600, s.studyMinutes),
      Achievement('study100h', '🎓', 'Scholar', 'Study for 100 hours.', 6000, s.studyMinutes),
      Achievement('cards100', '🃏', 'Card shark', 'Review 100 cards.', 100, s.cardsReviewed),
      Achievement('cards20', '🗂️', 'Deck builder', 'Make 20 flashcards.', 20, s.cards),
      Achievement('exam1', '📝', 'Exam ready', 'Finish an exam plan.', 1, s.examsDone),
      Achievement('challenge1', '🏁', 'Challenger', 'Complete a challenge.', 1, s.challengesDone),
      Achievement('marks10', '⭐', 'Grade keeper', 'Record 10 marks.', 10, s.marks),
      Achievement('homework10', '📬', 'On top of it', 'Finish 10 assignments.', 10, s.assignmentsDone),
      Achievement('mood14', '💬', 'Self-aware', 'Log your mood on 14 days.', 14, s.moodDays),
    ];

int unlockedCount(List<Achievement> a) => a.where((x) => x.unlocked).length;
