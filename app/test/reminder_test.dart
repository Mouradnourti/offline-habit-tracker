import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/data/reminders/reminder_service.dart';

void main() {
  test('time parsing and formatting', () {
    expect(formatTime(7, 5), '07:05');
    expect(parseTime('20:30')!.hour, 20);
    expect(parseTime('20:30')!.minute, 30);
    expect(parseTime('24:00'), isNull);
    expect(parseTime('x'), isNull);
    expect(parseTime(null), isNull);
  });

  test('next occurrence is today if still ahead, else tomorrow', () {
    final now = DateTime(2026, 3, 11, 10, 0);
    expect(nextOccurrence(now, 20, 0), DateTime(2026, 3, 11, 20, 0));
    expect(nextOccurrence(now, 9, 0), DateTime(2026, 3, 12, 9, 0));
    expect(nextOccurrence(now, 10, 0), DateTime(2026, 3, 12, 10, 0)); // not "now"
    expect(nextOccurrence(DateTime(2026, 3, 31, 23, 0), 8, 0), DateTime(2026, 4, 1, 8, 0));
  });

  test('notification id is stable and non-negative', () {
    expect(notificationIdFor('abc'), notificationIdFor('abc'));
    expect(notificationIdFor('some-long-uuid-1234') >= 0, isTrue);
  });

  test('snooze: later time, separate id, payload round-trips any text', () {
    expect(snoozeUntil(DateTime(2026, 1, 1, 8, 55)), DateTime(2026, 1, 1, 9, 5));
    expect(snoozeIdFor('abc'), isNot(notificationIdFor('abc')));
    expect(snoozeIdFor('abc'), isPositive);
    final p = parsePayload(reminderPayload('h1', 'Read', 'Time | "now"'))!;
    expect((p.id, p.name, p.body), ('h1', 'Read', 'Time | "now"'));
    expect(parsePayload(null), isNull);
    expect(parsePayload('garbage'), isNull);
  });
}
