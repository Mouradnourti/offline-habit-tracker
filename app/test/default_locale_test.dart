import 'dart:ui' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/presentation/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('language is English by default and only changes when chosen', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
    addTearDown(c.dispose);
    expect(c.read(localeProvider)?.languageCode, 'en');
    c.read(localeProvider.notifier).set(const Locale('ar'));
    expect(prefs.getString('locale'), 'ar');
    final c2 = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
    addTearDown(c2.dispose);
    expect(c2.read(localeProvider)?.languageCode, 'ar');
  });
}
