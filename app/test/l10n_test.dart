import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/l10n/app_localizations.dart';

void main() {
  test('French strings and plurals', () async {
    final fr = await AppLocalizations.delegate.load(const Locale('fr'));
    final en = await AppLocalizations.delegate.load(const Locale('en'));
    expect(fr.today, "Aujourd'hui");
    expect(en.today, 'Today');
    expect(en.dayStreak(1), '1 day streak');
    expect(en.dayStreak(3), '3 days streak');
    expect(fr.dayStreak(1), '1 jour de série');
    expect(fr.dayStreak(4), '4 jours de série');
    expect(fr.doneOfTotal(2, 5), '2 sur 5 faites');
    expect(fr.weekStreak(0), '0 semaine de série');
  });

  test('Arabic loads with its plural forms', () async {
    final ar = await AppLocalizations.delegate.load(const Locale('ar'));
    expect(ar.today, 'اليوم');
    expect(ar.dayStreak(2), 'يومان متتاليان');
    expect(ar.dayStreak(5), '5 أيام متتالية');
    expect(ar.dayStreak(11), '11 يومًا متتاليًا');
    expect(ar.doneOfTotal(2, 5), '2 من 5 مكتملة');
  });

  test('new strings exist in every language', () async {
    for (final code in ['en', 'fr', 'ar']) {
      final t = await AppLocalizations.delegate.load(Locale(code));
      expect(t.navInsights, isNotEmpty);
      expect(t.levelPill(3), contains('3'));
      expect(t.xpToNext(1, 10, 2), contains('10'));
      expect(t.afterHabit('X'), contains('X'));
      expect(t.quote6, isNotEmpty);
    }
  });
}
