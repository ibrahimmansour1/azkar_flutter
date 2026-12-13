import 'package:azkar/core/platform/platform_features.dart';
import 'package:azkar/features/reminders/presentation/reminders_view_model.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:azkar/core/platform/notification_taps.dart';
import 'package:azkar/features/adhan/data/muezzin_repository.dart';
import 'package:azkar/features/prayer_times/domain/prayer_models.dart';
import 'package:azkar/features/prayer_times/domain/prayer_prefs.dart';
import 'package:azkar/features/prayer_times/presentation/prayer_view_model.dart';
import 'package:azkar/features/prayer_wird/data/prayer_wird_vm.dart';
import 'package:azkar/features/reminders/domain/reminder_policy.dart';
import 'package:azkar/features/reminders/domain/silent_policy.dart';

export 'package:azkar/core/platform/notification_taps.dart';

enum _Kind { adhan, pre, post }

class _Ev {
  final Prayer prayer;
  final _Kind kind;
  final DateTime at;
  final int dayIdx;
  _Ev(this.prayer, this.kind, this.at, this.dayIdx);
}

/// يجدول إشعارات الصلاة: الإشعارات عبر flutter_local_notifications (قنوات منفصلة لكل صلاة ونوع)،
/// وصوت الأذان عبر محرك Android الأصلي (يعمل والتطبيق مغلق). انظر README لسبب الفصل.
class PrayerAlertsScheduler {
  final RemindersViewModel _reminders;
  final PrayerTimesViewModel _prayerVm;
  final PrayerWirdVm _prayerWird;
  final MuezzinRepository _muezzins;
  final PrayerPrefs _prayerPrefs;
  final PlatformFeatures _native;
  PrayerAlertsScheduler(this._reminders, this._prayerVm, this._prayerWird, this._muezzins, this._prayerPrefs, this._native);
  static const horizonDays = 3;
  /// تذكير «محاسبتي» اليومي: خارج نطاق إشعارات الصلاة فلا يُلغى عند إعادة الجدولة.
  static const muhasabaNotifId = 9000001;
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _inited = false, _busy = false, _again = false;
  Timer? _midnight;

  Future<void> init() async {
    if (_inited) return;
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation((await _native.timezoneName()) ?? 'Africa/Cairo'));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
      ),
      onDidReceiveNotificationResponse: (r) { prayerTapPayload = r.payload ?? 'prayer'; prayerTapTick.value++; },
    );
    final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (a != null) {
      for (final p in fivePrayers) {
        await a.createNotificationChannel(AndroidNotificationChannel('adhan_${p.key}_silent', 'أذان ${p.ar} (إشعار)', importance: Importance.high, playSound: false));
        await a.createNotificationChannel(AndroidNotificationChannel('adhan_${p.key}_sound', 'أذان ${p.ar} (بصوت)', importance: Importance.high, playSound: true));
        await a.createNotificationChannel(AndroidNotificationChannel('remind_${p.key}', 'تذكير ${p.ar}', importance: Importance.high));
      }
    }
    _inited = true;
  }

  /// هل التطبيق فُتح من ضغط إشعار صلاة؟
  Future<String?> launchedFromNotification() async {
    try {
      final d = await _plugin.getNotificationAppLaunchDetails();
      if (d?.didNotificationLaunchApp != true) return null;
      return d?.notificationResponse?.payload ?? 'prayer';
    } catch (_) {
      return null; // منصة بلا إشعارات (اختبارات/منصات غير مدعومة)
    }
  }

  /// هل يسمح النظام بإشعارات دقيقة؟ (Android 12+ يمنعها افتراضيًا حتى يمنحها المستخدم). غير Android: نعم.
  Future<bool> canExact() async {
    try {
      final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return a == null ? true : (await a.canScheduleExactNotifications()) ?? false;
    } catch (_) {
      return false;
    }
  }

  AndroidScheduleMode _mode = AndroidScheduleMode.inexactAllowWhileIdle;

  Future<void> requestNotificationsOnly() async {
    try {
      await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
      await _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, badge: false, sound: true);
    } catch (_) {}
  }

  /// يفتح شاشة النظام لمنح «المنبهات والتذكيرات» (Android 12+). يُستدعى من زر في شاشة التنبيهات.
  Future<void> requestExactAlarms() async {
    try {
      await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestExactAlarmsPermission();
    } catch (_) {}
  }

  Future<void> ensurePermissions() async {
    final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await a?.requestNotificationsPermission();
    await a?.requestExactAlarmsPermission();
    await _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, badge: false, sound: true);
  }

  /// إعادة الجدولة كاملة (آمنة للاستدعاء المتكرر؛ تتسلسل).
  Future<void> reschedule() async {
    if (_busy) { _again = true; return; }
    _busy = true;
    try {
      do {
        _again = false;
        await _run();
      } while (_again);
    } catch (e) {
      debugPrint('prayer schedule failed: $e');
    } finally {
      _busy = false;
    }
    _armMidnight();
  }

  /// عند منتصف الليل (والتطبيق حي) أعد الجدولة. بدون التطبيق: تبقى تنبيهات الأيام الثلاثة سارية.
  void _armMidnight() {
    _midnight?.cancel();
    final n = DateTime.now();
    _midnight = Timer(DateTime(n.year, n.month, n.day + 1, 0, 0, 20).difference(n), () async {
      await _prayerVm.refresh();
      await reschedule();
    });
  }

  /// إشعار يومي ثابت (مثل تذكير المراجعة المسائية). `minutes` من منتصف الليل.
  Future<void> setDaily({required int id, required bool on, required int minutes, required String title, required String body, String payload = 'muhasaba'}) async {
    await init();
    if (!on) {
      await _safe(() => _plugin.cancel(id: id));
      return;
    }
    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, minutes ~/ 60, minutes % 60);
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    await _safe(() => _plugin.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: at,
          notificationDetails: const NotificationDetails(android: AndroidNotificationDetails('muhasaba_daily', 'محاسبتي', importance: Importance.defaultImportance, icon: 'ic_notification')),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
          payload: payload,
        ));
  }

  Future<void> onResume() async {
    if (await _native.tzChanged()) {
      try { tz.setLocalLocation(tz.getLocation((await _native.timezoneName()) ?? 'Africa/Cairo')); } catch (_) {}
      await _prayerVm.refresh();
    }
    await reschedule();
  }

  Future<void> _run() async {
    await init();
    // إلغاء إشعارات الصلاة فقط. إشعارات «كاسر العادات» (7–8 مليون) والتنبيهات على iOS (8–9 مليون) تُدار بشكل مستقل.
    for (final r in await _plugin.pendingNotificationRequests()) {
      if ((r.id < 7000000 || r.id >= 9000000) && r.id != muhasabaNotifId) { try { await _plugin.cancel(id: r.id); } catch (_) {} }
    }
    _mode = await canExact() ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
    final cfg = _prayerPrefs;
    final now = DateTime.now();
    final base = DateTime(now.year, now.month, now.day);
    // أوقات الأيام (الصلوات الخمس فقط) بترتيب زمني
    final seq = <(Prayer, DateTime, int)>[];
    for (var d = 0; d < horizonDays; d++) {
      final day = await _prayerVm.dayFor(base.add(Duration(days: d)));
      if (day == null) continue;
      for (final p in fivePrayers) { seq.add((p, day.times[p]!, d)); }
    }
    seq.sort((a, b) => a.$2.compareTo(b.$2));
    final evs = <_Ev>[];
    for (var i = 0; i < seq.length; i++) {
      final (p, t, d) = seq[i];
      final a = cfg.alerts[p.key]!;
      if (a.notify || a.sound) evs.add(_Ev(p, _Kind.adhan, t, d));
      if (cfg.preOn) {
        final gap = i > 0 ? t.difference(seq[i - 1].$2) : const Duration(hours: 3);
        final m = ReminderPolicy.effective(cfg.preFor(p.key), gap);
        evs.add(_Ev(p, _Kind.pre, t.subtract(Duration(minutes: m)), d));
      }
      if (cfg.postOn) {
        final gap = i + 1 < seq.length ? seq[i + 1].$2.difference(t) : const Duration(hours: 3);
        final m = ReminderPolicy.effective(cfg.postFor(p.key), gap);
        evs.add(_Ev(p, _Kind.post, t.add(Duration(minutes: m)), d));
      }
    }

    // نوافذ الصمت بعد الأذان
    final mute = <(DateTime, DateTime)>[];
    final dnd = <(DateTime, DateTime)>[];
    if (cfg.silentOn) {
      final granted = cfg.silentKind == 'dnd' && ((await _native.dndStatus())['granted'] == true);
      for (final s in seq) {
        final st = s.$2.add(Duration(minutes: cfg.silentDelay));
        final en = st.add(Duration(minutes: cfg.silentDur));
        mute.add((st, en)); // الوضع داخل التطبيق دائمًا (وهو البديل لو رُفض إذن DND)
        if (granted) dnd.add((st, en));
      }
    }
    SilentWindows.windows = mute;
    bool inMute(DateTime t) => mute.any((w) => !t.isBefore(w.$1) && t.isBefore(w.$2));

    final alarms = <Map<String, dynamic>>[];
    for (final e in evs) {
      if (!e.at.isAfter(now)) continue;
      final a = cfg.alerts[e.prayer.key]!;
      final id = e.dayIdx * 100 + fivePrayers.indexOf(e.prayer) * 10 + e.kind.index;
      if (e.kind == _Kind.adhan) {
        if (a.sound) {
          // صوت الأذان بالمحرك الأصلي؛ إشعاره (المطلوب من Android للخدمة) يظهر دائمًا
          alarms.add({
            'key': 7000 + id,
            'at': e.at.millisecondsSinceEpoch,
            'json': jsonEncode({
              'id': 7000 + id, 'title': 'أذان ${e.prayer.ar}', 'body': a.notify ? 'حان الآن موعد أذان ${e.prayer.ar}' : 'الأذان',
              'sound': await _muezzins.nativeSpec(a.muezzin), 'loud': true, 'vibrate': a.notify, 'vol': cfg.volume, 'maxMs': 6 * 60 * 1000,
            }),
          });
        } else if (a.notify && !inMute(e.at)) {
          await _notify(id, e, 'أذان ${e.prayer.ar}', 'حان الآن موعد أذان ${e.prayer.ar}', 'adhan_${e.prayer.key}_silent');
        }
      } else {
        if (inMute(e.at)) continue;
        final m = e.kind == _Kind.pre ? cfg.preFor(e.prayer.key) : cfg.postFor(e.prayer.key);
        final body = e.kind == _Kind.pre ? 'الصلاة بعد ${_ar(m)} — ${e.prayer.ar}' : 'مضى ${_ar(m)} على أذان ${e.prayer.ar} — هل صليت؟';
        await _notify(id, e, e.prayer.ar, body, 'remind_${e.prayer.key}');
      }
    }
    // أوراد مرتبطة بالصلوات (قبل/بعد الصلاة بدقائق)
    for (var d = 0; d < horizonDays; d++) {
      final day = await _prayerVm.dayFor(base.add(Duration(days: d)));
      if (day == null) continue;
      var j = 0;
      for (final t in _prayerWird.tasks) {
        if (!t.on) continue;
        final p = Prayer.values.byName(t.prayer), pi = fivePrayers.indexOf(p);
        if (pi < 0) continue;
        final at = day.times[p]!.add(Duration(minutes: t.after ? t.offset : -t.offset));
        j++;
        if (!at.isAfter(now) || inMute(at) || (d == 0 && _prayerWird.isDone(t))) continue;
        final nid = 20000 + d * 1000 + pi * 100 + (j % 100);
        await _safe(() => _plugin.zonedSchedule(
          id: nid,
          title: 'ورد ${p.ar}',
          body: _prayerWird.label(t),
          scheduledDate: tz.TZDateTime.from(at, tz.local),
          notificationDetails: NotificationDetails(android: AndroidNotificationDetails('remind_${p.key}', 'remind_${p.key}', importance: Importance.high, priority: Priority.high, icon: 'ic_notification')),
          androidScheduleMode: _mode,
          payload: 'wird',
        ));
      }
    }
    await _native.schedulePrayer(jsonEncode({
      'alarms': alarms,
      'mute': [for (final w in mute) [w.$1.millisecondsSinceEpoch, w.$2.millisecondsSinceEpoch]],
      'dnd': [for (final w in dnd) [w.$1.millisecondsSinceEpoch, w.$2.millisecondsSinceEpoch]],
    }));
  }

  String _ar(int m) => m == 1 ? 'دقيقة' : m == 2 ? 'دقيقتين' : m <= 10 ? '$m دقائق' : '$m دقيقة';

  /// فشل إشعار واحد لا يجب أن يُسقط بقية الجدولة (ولا صوت الأذان الأصلي).
  Future<void> _safe(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      debugPrint('notification schedule skipped: $e');
    }
  }

  Future<void> _notify(int id, _Ev e, String title, String body, String channel) {
    return _safe(() => _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(e.at, tz.local),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(channel, channel, importance: Importance.high, priority: Priority.high, icon: 'ic_notification'),
      ),
      androidScheduleMode: _mode,
      payload: 'prayer',
    ));
  }
}

