import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/db/app_database.dart';
import 'presentation/providers.dart';
import 'presentation/screens/home_screen.dart';
import 'presentation/screens/onboarding_screen.dart';
import 'presentation/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
  late bool _onboarded = ref.read(prefsProvider).getBool(_onboardedKey) ?? false;

  @override
  Widget build(BuildContext context) {
    // Creating the coordinator here starts the first sync and the
    // connectivity listener for the lifetime of the app.
    ref.watch(syncCoordinatorProvider);
    ref.watch(sessionProvider);

    return MaterialApp(
      title: 'Habit Tracker',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: _onboarded
          ? const HomeScreen()
          : OnboardingScreen(onDone: () {
              ref.read(prefsProvider).setBool(_onboardedKey, true);
              setState(() => _onboarded = true);
            }),
    );
  }
}
