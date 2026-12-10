import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../l10n/app_localizations.dart';
import 'providers.dart';
import 'screens/account_screen.dart';
import 'screens/goals_screen.dart';
import 'screens/home_screen.dart';
import 'screens/stats_screen.dart';
import 'screens/study_screen.dart';

/// Bottom navigation: Today, Insights, Goals, Study, Profile. Tabs keep their state.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);

    // Keep class notifications in step with the timetable and the setting.
    void syncClassReminders() {
      final lessons = ref.read(lessonsProvider).value ?? const <Lesson>[];
      ref.read(reminderServiceProvider).syncLessons([
        for (final x in lessons)
          (
            id: x.id,
            subject: x.subject,
            weekday: x.weekday,
            startMin: x.startMin,
            room: x.room
          )
      ], enabled: ref.read(classRemindersProvider));
    }

    void syncWeekly() => ref
        .read(reminderServiceProvider)
        .syncWeeklySummary(enabled: ref.read(weeklySummaryProvider));

    ref.listen(lessonsProvider, (_, _) {
      syncClassReminders();
      syncWeekly();
    });
    ref.listen(weeklySummaryProvider, (_, _) => syncWeekly());

    void syncNudge() {
      final open = ref.read(openTodayProvider);
      ref.read(reminderServiceProvider).syncNudge(
          enabled: ref.read(streakNudgeProvider),
          incomplete: open.count,
          atRiskStreak: open.streak);
    }

    ref.listen(openTodayProvider, (_, _) => syncNudge());
    ref.listen(streakNudgeProvider, (_, _) => syncNudge());
    ref.listen(classRemindersProvider, (_, _) => syncClassReminders());

    return Scaffold(
      body: IndexedStack(index: _index, children: const [
        HomeScreen(),
        StatsScreen(),
        GoalsScreen(),
        StudyScreen(),
        AccountScreen(),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.today_outlined),
              selectedIcon: const Icon(Icons.today),
              label: l.navToday),
          NavigationDestination(
              icon: Icon(Icons.insights_outlined),
              selectedIcon: Icon(Icons.insights),
              label: l.navInsights),
          NavigationDestination(
              icon: Icon(Icons.flag_outlined),
              selectedIcon: Icon(Icons.flag),
              label: l.navGoals),
          NavigationDestination(
              icon: const Icon(Icons.school_outlined),
              selectedIcon: const Icon(Icons.school),
              label: l.navStudy),
          NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: l.navProfile),
        ],
      ),
    );
  }
}
