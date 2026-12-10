import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../domain/nudge.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// "HH:mm" 24h time of day, as stored.
String formatTime(int hour, int minute) =>
    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

({int hour, int minute})? parseTime(String? v) {
  if (v == null) return null;
  final p = v.split(':');
  if (p.length != 2) return null;
  final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
  if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) return null;
  return (hour: h, minute: m);
}

/// Stable positive notification id for a habit.
int notificationIdFor(String habitId) => habitId.hashCode & 0x7fffffff;

/// The next moment at [hour]:[minute] strictly after [now].
DateTime nextOccurrence(DateTime now, int hour, int minute) {
  final today = DateTime(now.year, now.month, now.day, hour, minute);
  return today.isAfter(now) ? today : DateTime(now.year, now.month, now.day + 1, hour, minute);
}

/// When to notify for a class: [lead] minutes before it starts, as a weekday
/// plus time of day. A class at 00:05 with a 10 minute lead notifies the day
/// before. [weekday] is 1 = Monday ... 7 = Sunday.
({int weekday, int hour, int minute}) classReminderTime(
    int weekday, int startMin, int lead) {
  var m = startMin - lead;
  var d = weekday;
  if (m < 0) {
    m += 24 * 60;
    d = d == 1 ? 7 : d - 1;
  }
  return (weekday: d, hour: m ~/ 60, minute: m % 60);
}

/// The next moment on [weekday] at [hour]:[minute] strictly after [now].
DateTime nextWeekly(DateTime now, int weekday, int hour, int minute) {
  var d = DateTime(now.year, now.month, now.day, hour, minute);
  d = d.add(Duration(days: (weekday - now.weekday) % 7));
  // add() across a DST change can shift the hour; rebuild from the date parts.
  d = DateTime(d.year, d.month, d.day, hour, minute);
  return d.isAfter(now) ? d : DateTime(d.year, d.month, d.day + 7, hour, minute);
}

/// Stable positive notification id for a class (distinct from habit ids).
int lessonNotificationId(String lessonId) =>
    ('class:$lessonId').hashCode & 0x7fffffff;

const snoozeActionId = 'snooze';
const snoozeMinutes = 10;

/// Id of the one-off snoozed notification (never collides with the daily one).
int snoozeIdFor(String habitId) => (notificationIdFor(habitId) + 1) & 0x7fffffff;

DateTime snoozeUntil(DateTime now, [int minutes = snoozeMinutes]) =>
    now.add(Duration(minutes: minutes));

/// Payload carried by every reminder so a snooze can recreate it (JSON, so any text is safe).
String reminderPayload(String habitId, String name, String body) =>
    jsonEncode([habitId, name, body]);

({String id, String name, String body})? parsePayload(String? p) {
  if (p == null) return null;
  try {
    final v = jsonDecode(p);
    if (v is List && v.length == 3 && v.every((e) => e is String)) {
      return (id: v[0] as String, name: v[1] as String, body: v[2] as String);
    }
  } catch (_) {}
  return null;
}

/// Runs in a background isolate when the user taps "Snooze" on a reminder.
@pragma('vm:entry-point')
Future<void> handleReminderAction(NotificationResponse r) async {
  if (r.actionId != snoozeActionId) return;
  final p = parsePayload(r.payload);
  if (p == null) return;
  tz_data.initializeTimeZones();
  try {
    final name = (await FlutterTimezone.getLocalTimezone()).identifier;
    tz.setLocalLocation(tz.getLocation(name));
  } catch (_) {
    tz.setLocalLocation(tz.UTC);
  }
  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ),
  );
  await plugin.zonedSchedule(
    id: snoozeIdFor(p.id),
    title: p.name,
    body: p.body,
    scheduledDate: tz.TZDateTime.from(snoozeUntil(DateTime.now()), tz.local),
    notificationDetails: const NotificationDetails(android: ReminderService.channel),
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    payload: reminderPayload(p.id, p.name, p.body),
  );
}

/// Daily local reminders per habit. They live on the device only (they are
/// not synced) and work fully offline.
class ReminderService {
  ReminderService(this._prefs, {FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final SharedPreferences _prefs;
  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  static const _prefix = 'reminder_';
  static const channel = AndroidNotificationDetails(
    'habit_reminders',
    'Habit reminders',
    channelDescription: 'Daily reminders for your habits',
    importance: Importance.high,
    priority: Priority.high,
    actions: [
      AndroidNotificationAction(snoozeActionId, 'Snooze 10 min',
          cancelNotification: true),
    ],
  );

  /// Saved reminder times keyed by habit id.
  Map<String, String> all() => {
        for (final k in _prefs.getKeys())
          if (k.startsWith(_prefix))
            k.substring(_prefix.length): _prefs.getString(k)!
      };

  Future<void> init() async {
    if (_ready || kIsWeb) return;
    tz_data.initializeTimeZones();
    try {
      final name = (await FlutterTimezone.getLocalTimezone()).identifier;
      tz.setLocalLocation(tz.getLocation(name));
    } catch (_) {
      tz.setLocalLocation(tz.UTC); // better than crashing; times still repeat daily
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: handleReminderAction,
      onDidReceiveBackgroundNotificationResponse: handleReminderAction,
    );
    _ready = true;
  }

  /// Asks for the Android 13+ notification permission. Returns whether granted.
  Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    await init();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? true;
  }

  Future<void> set(String habitId, String habitName, int hour, int minute,
      {String body = 'Time for your habit'}) async {
    if (kIsWeb) return;
    await init();
    await _prefs.setString('$_prefix$habitId', formatTime(hour, minute));
    await _schedule(habitId, habitName, hour, minute, body);
  }

  Future<void> clear(String habitId) async {
    await _prefs.remove('$_prefix$habitId');
    if (kIsWeb) return;
    if (!_ready) await init();
    await _plugin.cancel(id: notificationIdFor(habitId));
  }

  /// Re-creates every saved schedule (after a reboot or app update) and
  /// removes reminders whose habit no longer exists or is archived.
  Future<void> restore(Map<String, String> activeHabitNames,
      {String body = 'Time for your habit'}) async {
    if (kIsWeb) return;
    await init();
    for (final e in all().entries) {
      final name = activeHabitNames[e.key];
      final t = parseTime(e.value);
      if (name == null || t == null) {
        await clear(e.key);
      } else {
        await _schedule(e.key, name, t.hour, t.minute, body);
      }
    }
  }

  /// Fixed id of the weekly summary notification.
  static const weeklySummaryId = 0x3a11;

  /// Sunday 19:00 every week: a nudge to open the weekly review. The text is
  /// generic because a scheduled notification cannot show fresh numbers.
  Future<void> syncWeeklySummary({required bool enabled}) async {
    if (kIsWeb) return;
    await init();
    await _plugin.cancel(id: weeklySummaryId);
    if (!enabled) return;
    final next = nextWeekly(DateTime.now(), DateTime.sunday, 19, 0);
    await _plugin.zonedSchedule(
      id: weeklySummaryId,
      title: 'Your week in review',
      body: 'See how your habits and studying went this week.',
      scheduledDate: tz.TZDateTime.from(next, tz.local),
      notificationDetails: const NotificationDetails(android: summaryChannel),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );
  }

  static const summaryChannel = AndroidNotificationDetails(
    'weekly_summary',
    'Weekly summary',
    channelDescription: 'A Sunday evening nudge to review your week',
  );

  /// First of four consecutive ids: today's specific nudge, then generic ones
  /// for the next three days (replaced on the next sync).
  static const nudgeBaseId = 0x3b00;

  /// Schedules "habits left today" for 20:00. Today's text is exact; the next
  /// three days get a generic one so a day without opening the app is still
  /// caught. Call again whenever the habits change.
  Future<void> syncNudge({
    required bool enabled,
    required int incomplete,
    required int atRiskStreak,
  }) async {
    if (kIsWeb) return;
    await init();
    for (var i = 0; i < 4; i++) {
      await _plugin.cancel(id: nudgeBaseId + i);
    }
    if (!enabled) return;
    final now = DateTime.now();
    final n = nudgeFor(
        incomplete: incomplete,
        atRiskStreak: atRiskStreak,
        nowMin: now.hour * 60 + now.minute);
    for (var i = 0; i < 4; i++) {
      if (i == 0 && n == null) continue;
      final day = DateTime(now.year, now.month, now.day + i, 20, 0);
      await _plugin.zonedSchedule(
        id: nudgeBaseId + i,
        title: nudgeTitle,
        body: i == 0 ? n!.body : genericNudgeBody,
        scheduledDate: tz.TZDateTime.from(day, tz.local),
        notificationDetails: const NotificationDetails(android: nudgeChannel),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  static const nudgeChannel = AndroidNotificationDetails(
    'streak_nudge',
    'Streak reminder',
    channelDescription: 'An evening reminder when habits are still open',
    importance: Importance.high,
    priority: Priority.high,
  );

  static const _classIdsKey = 'class_reminder_ids';

  /// Makes the scheduled class reminders match [lessons]: cancels whatever was
  /// scheduled before and, when [enabled], schedules one weekly notification
  /// per class, [lead] minutes before it starts.
  Future<void> syncLessons(
    List<({String id, String subject, int weekday, int startMin, String room})>
        lessons, {
    required bool enabled,
    int lead = 10,
    String Function(String subject, int lead, String room)? text,
  }) async {
    if (kIsWeb) return;
    await init();
    for (final id in _prefs.getStringList(_classIdsKey) ?? const <String>[]) {
      await _plugin.cancel(id: lessonNotificationId(id));
    }
    if (!enabled) {
      await _prefs.remove(_classIdsKey);
      return;
    }
    for (final l in lessons) {
      final t = classReminderTime(l.weekday, l.startMin, lead);
      final next = nextWeekly(DateTime.now(), t.weekday, t.hour, t.minute);
      await _plugin.zonedSchedule(
        id: lessonNotificationId(l.id),
        title: l.subject,
        body: text != null
            ? text(l.subject, lead, l.room)
            : 'Class in $lead min${l.room.isEmpty ? '' : ' · ${l.room}'}',
        scheduledDate: tz.TZDateTime.from(next, tz.local),
        notificationDetails: const NotificationDetails(android: classChannel),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    }
    await _prefs.setStringList(_classIdsKey, [for (final l in lessons) l.id]);
  }

  static const classChannel = AndroidNotificationDetails(
    'class_reminders',
    'Class reminders',
    channelDescription: 'A heads-up before each class in your timetable',
    importance: Importance.high,
    priority: Priority.high,
  );

  Future<void> _schedule(
      String habitId, String name, int hour, int minute, String body) async {
    final next = nextOccurrence(DateTime.now(), hour, minute);
    await _plugin.zonedSchedule(
      id: notificationIdFor(habitId),
      title: name,
      body: body,
      scheduledDate: tz.TZDateTime.from(next, tz.local),
      notificationDetails: const NotificationDetails(android: channel),
      payload: reminderPayload(habitId, name, body),
      // Inexact: no exact-alarm permission needed; may fire a few minutes late.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }
}
