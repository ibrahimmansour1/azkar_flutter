import 'package:azkar/core/platform/platform_features.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:azkar/features/habit_breaker/data/habit_store.dart';
import 'package:azkar/features/habit_breaker/domain/habit_engine.dart';
import 'package:azkar/features/reminders/data/prayer_alerts_scheduler.dart' show prayerTapPayload, prayerTapTick;

/// إشعارات القسم: عامة لا تذكر اسم العادة، ثلاثة يوميًا على الأكثر، وتُعاد جدولتها لسبعة أيام.
/// الضغط على الإشعار يمر عبر نفس مؤشر إشعارات الصلاة مع حمولة تبدأ بـ habit:
class HabitNotifier {
  final HabitStore _habitStore;
  final PlatformFeatures _native;
  HabitNotifier(this._habitStore, this._native);
  static const _base = 7000000, horizon = 7;
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _inited = false, _busy = false;
  final _ids = <int>{};

  Future<void> init() async {
    if (_inited) return;
    tzdata.initializeTimeZones();
    try { tz.setLocalLocation(tz.getLocation((await _native.timezoneName()) ?? 'Africa/Cairo')); } catch (_) { tz.setLocalLocation(tz.getLocation('Africa/Cairo')); }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
      ),
      onDidReceiveNotificationResponse: (r) { prayerTapPayload = r.payload ?? 'prayer'; prayerTapTick.value++; },
    );
    final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (a != null) {
      for (final c in const [('habit_morning', 'نية اليوم'), ('habit_danger', 'قبل الوقت الصعب'), ('habit_evening', 'تسجيل اليوم'), ('habit_care', 'رعاية ومراجعة')]) {
        await a.createNotificationChannel(AndroidNotificationChannel(c.$1, c.$2, importance: Importance.defaultImportance));
      }
    }
    _inited = true;
  }

  Future<bool> requestPermission() async {
    await init();
    final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (a == null) {
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      return await ios?.requestPermissions(alert: true, sound: true) ?? true;
    }
    return await a.requestNotificationsPermission() ?? true;
  }

  String _channel(String t) => switch (t) { 'morning' => 'habit_morning', 'danger' => 'habit_danger', 'evening' => 'habit_evening', _ => 'habit_care' };
  String _payload(String t) => switch (t) { 'morning' => 'habit:today', 'danger' => 'habit:urge', 'evening' => 'habit:today', 'care' => 'habit:relapse', _ => 'habit:today' };

  Future<void> cancelAll() async {
    // الإلغاء بنطاق الأرقام (وليس من الذاكرة) حتى تُلغى الجداول القديمة بعد إعادة تشغيل التطبيق.
    await init();
    for (final r in await _plugin.pendingNotificationRequests()) {
      if (r.id >= _base && r.id < _base + 1000000) { try { await _plugin.cancel(id: r.id); } catch (_) {} }
    }
    _ids.clear();
  }

  Future<void> _put(int id, DateTime at, String type, bool hide) async {
    if (!at.isAfter(DateTime.now())) return;
    final tx = notificationText(type, hide: hide);
    if (!notificationIsSafe(tx.$1, tx.$2, _habitStore.seed.habits.map((h) => h.nameAr))) return;
    await _plugin.zonedSchedule(
      id: id, title: tx.$1, body: tx.$2, scheduledDate: tz.TZDateTime.from(at, tz.local),
      notificationDetails: NotificationDetails(android: AndroidNotificationDetails(_channel(type), _channel(type), importance: Importance.defaultImportance, priority: Priority.defaultPriority, visibility: NotificationVisibility.secret)),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle, payload: _payload(type),
    );
    _ids.add(id);
  }

  /// إعادة الجدولة الكاملة. تُستدعى عند فتح القسم وتغيير الإعدادات أو الخطط.
  Future<void> reschedule() async {
    if (_busy) return;
    _busy = true;
    try {
      await init();
      await cancelAll();
      final s = _habitStore.sectionSettings;
      final plans = _habitStore.activePlans;
      if (!s.notificationsEnabled || plans.isEmpty) return;
      final now = DateTime.now();
      var n = 0;
      for (var d = 0; d < horizon; d++) {
        final day = now.add(Duration(days: d));
        final windows = [for (final p in plans) if (_habitStore.dangerOf(p.id) != null) _habitStore.dangerOf(p.id)!];
        final smart = [for (final p in plans) ..._habitStore.smartOf(p.id)];
        final list = buildDailyPlan(s, true, day, windows: windows, smart: smart);
        for (final e in list) { await _put(_base + d * 10 + (n++ % 9), e.at, e.type, s.hideNotificationText); }
        n = 0;
      }
      // متابعة لطيفة صباح اليوم التالي لتعثر مسجل اليوم (مرة واحدة).
      final tk = dayKey(now);
      if (plans.any((p) => _habitStore.logOn(p.id, tk)?.status.name == 'relapse')) {
        final at = DateTime(now.year, now.month, now.day + 1, 9);
        await _put(_base + 900, at, 'care', s.hideNotificationText);
      }
    } finally { _busy = false; }
  }
}

