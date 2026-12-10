import 'package:flutter_timezone/flutter_timezone.dart';
import 'ios_reminder_scheduler.dart';
import 'platform_features.dart';

/// iOS: لا شاشة فتح إجبارية ولا فقاعة ولا ويدجتس ولا منبّهات أصلية؛ كل ذلك يرجع قيمًا آمنة،
/// والواجهة تخفيه عبر [supportsOverlay]. إشعارات الصلاة تمر عبر flutter_local_notifications.
class IosPlatformFeatures extends PlatformFeatures {
  final _reminders = IosReminderScheduler();
  static const _dnd = {'granted': false, 'active': false, 'end': 0};
  @override
  bool get supportsOverlay => false;

  @override
  Future<void> secure(bool on) async {}
  @override
  Future<void> dial(String number) async {}
  @override
  Future<String?> initialMode() async => null;
  @override
  Future<void> apply(Map<String, dynamic> settings) async {}
  @override
  Future<void> moveToBack() async {}
  @override
  Future<bool> testWird() async => false;
  @override
  Future<bool> testPopup() async => false;
  @override
  Future<bool> testLock() async => false;
  @override
  Future<bool> has(String perm) async => false;
  @override
  Future<void> request(String perm) async {}
  @override
  Future<void> openAppSettings() async {}
  @override
  Future<void> scheduleReminders(String json) async {
    try {
      await _reminders.schedule(json, tzName: await timezoneName());
    } catch (_) {} // منصة بلا إشعارات (اختبارات)
  }
  @override
  Future<void> testReminder(String json) async {
    try {
      await _reminders.test(json, tzName: await timezoneName());
    } catch (_) {}
  }
  @override
  Future<void> stopSound() async {}
  @override
  Future<void> previewSound(String spec, {bool loud = false, int vol = 100}) async {}
  @override
  Future<Map<String, String>?> pickSound(String kind) async => null;
  @override
  Future<String?> pickImage() async => null;
  @override
  Future<void> pomoAlarm(int atMillis, String? json) async {}
  @override
  Future<void> schedulePrayer(String json) async {}
  @override
  Future<String?> timezoneName() async {
    try {
      return (await FlutterTimezone.getLocalTimezone()).identifier;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> tzChanged() async => false;
  @override
  Future<Map<String, dynamic>> dndStatus() async => Map.of(_dnd);
  @override
  Future<void> dndOpenSettings() async {}
  @override
  Future<Map<String, dynamic>> dndRestore() async => Map.of(_dnd);
  @override
  Future<void> pushWidgets(String json) async {}
}
