// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Habit Tracker';

  @override
  String get today => 'Today';

  @override
  String get newHabit => 'New habit';

  @override
  String get editHabit => 'Edit habit';

  @override
  String get dailyLog => 'Daily log';

  @override
  String get stats => 'Stats';

  @override
  String get more => 'More';

  @override
  String get goals => 'Goals';

  @override
  String get focusTimer => 'Focus timer';

  @override
  String get journal => 'Journal';

  @override
  String get archivedHabits => 'Archived habits';

  @override
  String get account => 'Account';

  @override
  String get syncConflicts => 'Sync conflicts';

  @override
  String get reorder => 'Reorder';

  @override
  String get done => 'Done';

  @override
  String get all => 'All';

  @override
  String get noHabitsYet => 'No habits yet';

  @override
  String get noHabitsBody =>
      'Add your first habit or study goal.\nIt is saved on this device, even offline.';

  @override
  String doneOfTotal(int done, int total) {
    return '$done of $total done';
  }

  @override
  String dayStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days streak',
      one: '$count day streak',
    );
    return '$_temp0';
  }

  @override
  String weekStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weeks streak',
      one: '$count week streak',
    );
    return '$_temp0';
  }

  @override
  String timesAWeek(int n) {
    return '$n× a week';
  }

  @override
  String thisWeekProgress(int done, int total) {
    return '$done/$total this week';
  }

  @override
  String get skipToday => 'Skip today';

  @override
  String get removeSkip => 'Remove skip for today';

  @override
  String get skipHint => 'A skipped day does not break your streak';

  @override
  String get archiveHabit => 'Archive habit';

  @override
  String get skipped => 'Skipped';

  @override
  String get markDone => 'Mark done';

  @override
  String get markNotDone => 'Mark not done';

  @override
  String habitDone(String name) {
    return '$name done';
  }

  @override
  String habitNotDone(String name) {
    return '$name marked not done';
  }

  @override
  String get undo => 'Undo';

  @override
  String get name => 'Name';

  @override
  String get nameHint => 'e.g. Study algorithms';

  @override
  String get nameRequired => 'Give it a name';

  @override
  String get descriptionOptional => 'Description (optional)';

  @override
  String get categoryOptional => 'Category (optional)';

  @override
  String get howTrack => 'How do you track it?';

  @override
  String get kindDone => 'Done';

  @override
  String get kindCount => 'Count';

  @override
  String get kindMinutes => 'Minutes';

  @override
  String get dailyTarget => 'Daily target';

  @override
  String get dailyTargetMinutes => 'Daily target (minutes)';

  @override
  String get unit => 'Unit';

  @override
  String get repeat => 'Repeat';

  @override
  String get scheduleDaily => 'Daily';

  @override
  String get scheduleWeekdays => 'Mon–Fri';

  @override
  String get scheduleDays => 'Days';

  @override
  String get scheduleWeekly => 'Weekly';

  @override
  String timesAWeekAnyDays(int n) {
    return '$n times a week, any days';
  }

  @override
  String get dailyReminder => 'Daily reminder';

  @override
  String get off => 'Off';

  @override
  String everyDayAt(String time) {
    return 'Every day at $time';
  }

  @override
  String get changeTime => 'Change time';

  @override
  String get colour => 'Colour';

  @override
  String get createHabit => 'Create habit';

  @override
  String get saveChanges => 'Save changes';

  @override
  String get reminderBody => 'Time for your habit';

  @override
  String get notificationsOff =>
      'Notifications are off, so no reminder was set.';

  @override
  String get deleteHabitTitle => 'Delete habit?';

  @override
  String get deleteHabitBody =>
      'Its history is removed too. This syncs to your other devices. Archive it instead to keep the history.';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get archive => 'Archive';

  @override
  String get unarchive => 'Unarchive';

  @override
  String get appearance => 'Appearance';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'System default';

  @override
  String get yourData => 'Your data';

  @override
  String get copyJson => 'Copy all data as JSON';

  @override
  String get copiedToClipboard => 'Copied to clipboard';

  @override
  String get shareJson => 'Share JSON';

  @override
  String get shareCsv => 'Share CSV';

  @override
  String get signInToSync => 'Sign in to sync';

  @override
  String get createAccount => 'Create an account';

  @override
  String get signIn => 'Sign in';

  @override
  String get alreadyHaveAccount => 'I already have an account';

  @override
  String get syncIsOn => 'Sync is on';

  @override
  String get syncIsOnBody =>
      'Your habits are backed up and shared across your devices.';

  @override
  String get signOutKeep => 'Sign out (keeps data on this device)';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password (min 8 characters)';

  @override
  String get optionalAccount =>
      'Optional. Everything works offline without an account.';

  @override
  String get last7Days => 'Last 7 days';

  @override
  String get last30Days => 'Last 30 days';

  @override
  String overallCompletion(int days) {
    return 'overall completion over the last $days days';
  }

  @override
  String get addHabitForStats => 'Add a habit to see stats.';

  @override
  String get thisWeek => 'This week';

  @override
  String get last12Weeks => 'Last 12 weeks';

  @override
  String get milestones => 'Milestones';

  @override
  String milestonesEarned(int earned, int total) {
    return '$earned of $total earned. Long-press a badge to see how.';
  }

  @override
  String get noScheduledDays => 'No scheduled days yet';

  @override
  String percentCompleted(int percent) {
    return '$percent% completed';
  }

  @override
  String get nothingArchived => 'Nothing archived.';

  @override
  String get restore => 'Restore';

  @override
  String get noGoalsYet =>
      'No goals yet. A goal like \"Read 20 chapters by March\" fills up as you log its habit.';

  @override
  String get newGoal => 'New goal';

  @override
  String get start => 'Start';

  @override
  String get stop => 'Stop';

  @override
  String get navToday => 'Today';

  @override
  String get navInsights => 'Insights';

  @override
  String get navStudy => 'Study';

  @override
  String get navGoals => 'Goals';

  @override
  String get navProfile => 'Profile';

  @override
  String get greetMorning => 'Good morning';

  @override
  String get greetAfternoon => 'Good afternoon';

  @override
  String get greetEvening => 'Good evening';

  @override
  String get allDoneToday => 'All done today. Great work!';

  @override
  String get quote0 => 'Small steps, every day.';

  @override
  String get quote1 => 'Consistency beats intensity.';

  @override
  String get quote2 => 'Show up. The rest follows.';

  @override
  String get quote3 => 'Don\'t break the chain.';

  @override
  String get quote4 => 'One habit at a time.';

  @override
  String get quote5 => 'Progress, not perfection.';

  @override
  String get quote6 => 'You are what you repeatedly do.';

  @override
  String bestStreakPill(int n) {
    return '$n best streak';
  }

  @override
  String levelPill(int n) {
    return 'Level $n';
  }

  @override
  String xpToNext(int done, int total, int next) {
    return '$done/$total XP to level $next';
  }

  @override
  String get moodQuestion => 'How are you feeling today?';

  @override
  String get mood1 => 'Awful';

  @override
  String get mood2 => 'Low';

  @override
  String get mood3 => 'Okay';

  @override
  String get mood4 => 'Good';

  @override
  String get mood5 => 'Great';

  @override
  String get moodLast14 => 'Mood (last 14 days)';

  @override
  String get studyBySubject => 'Study time by subject';

  @override
  String afterHabit(String name) {
    return 'after $name';
  }

  @override
  String minutesShort(int n) {
    return '$n min';
  }
}
