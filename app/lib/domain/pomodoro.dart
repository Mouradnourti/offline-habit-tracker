/// Pomodoro cycle: focus, short break, and a long break after every fourth
/// focus session. Pure and unit-tested.
library;

enum PomodoroPhase { focus, shortBreak, longBreak }

class PomodoroConfig {
  const PomodoroConfig({
    this.focusMinutes = 25,
    this.shortBreakMinutes = 5,
    this.longBreakMinutes = 15,
    this.sessionsBeforeLongBreak = 4,
  });
  final int focusMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;
  final int sessionsBeforeLongBreak;

  int minutesFor(PomodoroPhase p) => switch (p) {
        PomodoroPhase.focus => focusMinutes,
        PomodoroPhase.shortBreak => shortBreakMinutes,
        PomodoroPhase.longBreak => longBreakMinutes,
      };
}

/// The phase that follows [finished], given how many focus sessions are done
/// *including* the one that may just have finished.
PomodoroPhase nextPhase(
    PomodoroPhase finished, int focusSessionsDone, PomodoroConfig c) {
  if (finished != PomodoroPhase.focus) return PomodoroPhase.focus;
  return focusSessionsDone % c.sessionsBeforeLongBreak == 0
      ? PomodoroPhase.longBreak
      : PomodoroPhase.shortBreak;
}
