import 'dart:convert';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:azkar/core/platform/notification_taps.dart';
import 'package:azkar/core/platform/reminder_plan.dart';
import 'package:azkar/data/models/reminder.dart';

/// جدولة تنبيهات المستخدم على iOS بإشعارات محلية (على Android يتولاها كود Kotlin).
class IosReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _inited = false;

  Future<void> _init() async {
    if (_inited) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false)),
      onDidReceiveNotificationResponse: (r) { prayerTapPayload = r.payload ?? 'prayer'; prayerTapTick.value++; },
    );
    _inited = true;
  }

  /// يستبدل كل تنبيهات المستخدم المجدولة بما في [json] (نفس صيغة Android).
  Future<void> schedule(String json, {String? tzName}) async {
    await _init();
    try { tz.setLocalLocation(tz.getLocation(tzName ?? tz.local.name)); } catch (_) {}
    final items = [for (final e in jsonDecode(json) as List) Reminder.fromJson(e as Map)];
    for (final r in await _plugin.pendingNotificationRequests()) {
      if (r.id >= reminderIdBase && r.id < reminderIdLimit) await _plugin.cancel(id: r.id);
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    final planned = planReminders(items, DateTime.now());
    if (planned.isNotEmpty) await ios?.requestPermissions(alert: true, sound: true);
    for (final p in planned) {
      await _plugin.zonedSchedule(
        id: p.id,
        title: p.title,
        body: p.body,
        scheduledDate: tz.TZDateTime.from(p.at, tz.local),
        notificationDetails: const NotificationDetails(iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true)),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: switch (p.repeat) {
          PlanRepeat.none => null,
          PlanRepeat.daily => DateTimeComponents.time,
          PlanRepeat.weekly => DateTimeComponents.dayOfWeekAndTime,
        },
        payload: 'reminder',
      );
    }
  }

  /// إشعار تجريبي بعد ثوانٍ.
  Future<void> test(String json, {String? tzName}) async {
    await _init();
    try { tz.setLocalLocation(tz.getLocation(tzName ?? tz.local.name)); } catch (_) {}
    final r = Reminder.fromJson(jsonDecode(json) as Map);
    await _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, sound: true);
    await _plugin.zonedSchedule(
      id: reminderIdLimit - 1,
      title: r.title.isEmpty ? 'أذكاري' : r.title,
      body: r.body,
      scheduledDate: tz.TZDateTime.now(tz.local).add(const Duration(seconds: 3)),
      notificationDetails: const NotificationDetails(iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true)),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }
}
