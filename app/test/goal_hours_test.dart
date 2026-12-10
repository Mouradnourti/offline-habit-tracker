import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/stats.dart';

void main() {
  test('hour units are recognised in English, French and Arabic', () {
    for (final u in ['hours', 'Hours', ' h ', 'hrs', 'heures', 'ساعات']) {
      expect(isHoursUnit(u), isTrue, reason: u);
    }
    for (final u in ['', 'min', 'minutes', 'pages', 'hours studied']) {
      expect(isHoursUnit(u), isFalse, reason: u);
    }
  });

  test('a goal in hours counts whole hours of logged minutes', () {
    expect(minutesInGoalUnit(3953, 'hours'), 65);
    expect(minutesInGoalUnit(59, 'h'), 0);
  });

  test('other units keep the minutes as they are', () {
    expect(minutesInGoalUnit(3953, 'min'), 3953);
    expect(minutesInGoalUnit(3953, ''), 3953);
  });
}
