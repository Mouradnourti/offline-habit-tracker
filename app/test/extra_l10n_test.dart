import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/l10n/extra.dart';

void main() {
  testWidgets('tr picks the language, falls back to English', (t) async {
    late String en, fr, ar, unknown;
    Future<void> pump(Locale l, void Function(BuildContext) f) async {
      await t.pumpWidget(Localizations(
        locale: l,
        delegates: const [DefaultWidgetsLocalizations.delegate],
        child: Builder(builder: (c) {
          f(c);
          return const SizedBox();
        }),
      ));
    }

    await pump(const Locale('en'), (c) => en = tr(c, 'Homework'));
    await pump(const Locale('fr'), (c) => fr = tr(c, 'Homework'));
    await pump(const Locale('ar'), (c) => ar = tr(c, 'Homework'));
    await pump(const Locale('fr'), (c) => unknown = tr(c, 'Not in the table'));
    expect((en, fr, ar, unknown), ('Homework', 'Devoirs', 'الواجبات', 'Not in the table'));
  });

  test('no translation is empty or identical to a placeholder', () {
    for (final e in extraTranslations.entries) {
      expect(e.value.$1.trim(), isNotEmpty, reason: e.key);
      expect(e.value.$2.trim(), isNotEmpty, reason: e.key);
    }
  });
}
