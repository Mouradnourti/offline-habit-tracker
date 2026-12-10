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

  test('class reminder is a few minutes before, rolling back over midnight', () {
    final a = classReminderTime(3, 9 * 60, 10);
    expect((a.weekday, a.hour, a.minute), (3, 8, 50));
    final b = classReminderTime(1, 5, 10); // Monday 00:05 -> Sunday 23:55
    expect((b.weekday, b.hour, b.minute), (7, 23, 55));
    final c = classReminderTime(4, 5, 10); // Thursday -> Wednesday
    expect((c.weekday, c.hour, c.minute), (3, 23, 55));
  });

  test('next weekly occurrence', () {
    // Wed 2026-03-11 10:00
    final now = DateTime(2026, 3, 11, 10, 0);
    expect(DateTime(2026, 3, 11).weekday, 3);
    expect(nextWeekly(now, 3, 11, 0), DateTime(2026, 3, 11, 11, 0)); // later today
    expect(nextWeekly(now, 3, 9, 0), DateTime(2026, 3, 18, 9, 0)); // passed: next week
    expect(nextWeekly(now, 3, 10, 0), DateTime(2026, 3, 18, 10, 0)); // not "now"
    expect(nextWeekly(now, 5, 8, 0), DateTime(2026, 3, 13, 8, 0)); // Friday
    expect(nextWeekly(now, 1, 8, 0), DateTime(2026, 3, 16, 8, 0)); // Monday
    expect(nextWeekly(DateTime(2026, 3, 30, 12), 3, 8, 0), DateTime(2026, 4, 1, 8, 0)); // month end
  });

  test('class notification ids are stable and differ from the habit id', () {
    expect(lessonNotificationId('x'), lessonNotificationId('x'));
    expect(lessonNotificationId('x'), isNot(notificationIdFor('x')));
    expect(lessonNotificationId('x'), isNonNegative);
  });
}

