import 'package:material_ui/material_ui.dart';

const habitPalette = <Color>[
  Color(0xFF5B6CFF), // indigo
  Color(0xFF16A394), // teal
  Color(0xFFF2994A), // orange
  Color(0xFFE5566D), // rose
  Color(0xFF8E5CF7), // violet
  Color(0xFF3FA34D), // green
  Color(0xFF2D9CDB), // blue
  Color(0xFFB8860B), // amber
];

Color habitColor(int index) => habitPalette[index % habitPalette.length];

ThemeData buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF5B6CFF),
    brightness: brightness,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
          fontSize: 24, fontWeight: FontWeight.w700, color: scheme.onSurface),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
  );
}
