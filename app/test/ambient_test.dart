import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/data/ambient_sound.dart';

void main() {
  test('every non-off sound points at a bundled asset', () {
    for (final s in AmbientSound.values) {
      if (s == AmbientSound.off) {
        expect(s.asset, isNull);
      } else {
        expect(s.asset, startsWith('sounds/'));
      }
    }
  });
}
