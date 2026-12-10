import 'package:home_widget/home_widget.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/db/app_database.dart';
import 'l10n/app_localizations.dart';
import 'domain/widget_summary.dart';
import 'presentation/app_lock_gate.dart';
import 'presentation/providers.dart';
import 'presentation/main_shell.dart';
import 'presentation/screens/onboarding_screen.dart';
import 'presentation/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting(); // month/day names for every supported locale
  final prefs = await SharedPreferences.getInstance();
  final db = AppDatabase.onDevice();

  runApp(ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      prefsProvider.overrideWithValue(prefs),
    ],
    child: const HabitTrackerApp(),
  ));
}

class HabitTrackerApp extends ConsumerStatefulWidget {
  const HabitTrackerApp({super.key});

  @override
  ConsumerState<HabitTrackerApp> createState() => _HabitTrackerAppState();
}

class _HabitTrackerAppState extends ConsumerState<HabitTrackerApp> {
  static const _onboardedKey = 'onboarded';
  bool _remindersRestored = false;
  late bool _onboarded = ref.read(prefsProvider).getBool(_onboardedKey) ?? false;

  @override
  Widget build(BuildContext context) {
    // Creating the coordinator here starts the first sync and the
    // connectivity listener for the lifetime of the app.
    ref.watch(syncCoordinatorProvider);
    ref.watch(sessionProvider);
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);

    // Re-create saved reminder schedules once habits are loaded (handles app
    // updates and removes reminders of deleted/archived habits).
    // Keep the home-screen widget in step with today's progress.
    ref.listen(summariesProvider, (prev, next) async {
      final items = next.value;
      if (items == null) return;
      final w = widgetSummary(
        total: items.where((s) => s.dueToday).length,
        done: items.where((s) => s.doneToday).length,
        bestStreak: items.fold(0, (m, s) => s.streak > m ? s.streak : m),
      );
      try {
        await HomeWidget.saveWidgetData<String>('headline', w.headline);
        await HomeWidget.saveWidgetData<String>('detail', w.detail);
        await HomeWidget.updateWidget(androidName: 'HabitWidgetProvider');
      } catch (_) {
        // Widget support is best-effort (unavailable on some platforms).
      }
    });

    ref.listen(habitsProvider, (prev, next) {
      if (_remindersRestored || !next.hasValue) return;
      _remindersRestored = true;
      ref.read(reminderServiceProvider).restore(
          {for (final h in next.requireValue) h.id: h.name});
    });

    return MaterialApp(
      onGenerateTitle: (c) => AppLocalizations.of(c).appTitle,
      locale: locale,
      localizationsDelegates: [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        // ignore: deprecated_member_use
        GlobalWidgetsLocalizations.delegate, // supplies text direction (RTL for Arabic)
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light, ref.watch(accentProvider)),
      darkTheme: buildTheme(Brightness.dark, ref.watch(accentProvider)),
      themeMode: themeMode,
      builder: (context, child) => AppLockGate(
        // Tablets and landscape: keep content in a readable column.
        child: ColoredBox(
          color: Theme.of(context).colorScheme.surface,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: child!,
            ),
          ),
        ),
      ),
      home: _onboarded
          ? const MainShell()
          : OnboardingScreen(onDone: () {
              ref.read(prefsProvider).setBool(_onboardedKey, true);
              setState(() => _onboarded = true);
            }),
    );
  }
}
