import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/pro.dart';

void main() {
  test('limits are not enforced in this build', () {
    expect(enforceLimits, isFalse);
    expect(canAddHabit(currentCount: 500, isPro: false), isTrue);
    expect(proAllows(ProFeature.cloudSync, isPro: false), isTrue);
  });

  test('when enforced, free users stop at the limit', () {
    expect(canAddHabit(currentCount: 4, isPro: false, enforce: true), isTrue);
    expect(canAddHabit(currentCount: 5, isPro: false, enforce: true), isFalse);
    expect(canAddHabit(currentCount: 99, isPro: true, enforce: true), isTrue);
  });

  test('when enforced, Pro features need Pro', () {
    for (final f in ProFeature.values) {
      expect(proAllows(f, isPro: false, enforce: true), isFalse);
      expect(proAllows(f, isPro: true, enforce: true), isTrue);
    }
  });

  test('every feature has a benefit line', () {
    expect(proBenefits.keys.toSet(), ProFeature.values.toSet());
  });
}
