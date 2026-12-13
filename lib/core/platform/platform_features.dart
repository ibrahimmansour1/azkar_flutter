import 'dart:io' show Platform;
import 'package:flutter/widgets.dart';
import 'android_platform_features.dart';
import 'ios_platform_features.dart';

/// كل ما هو خاص بالمنصة (Android فقط غالبًا). أندرويد ينفّذه بكود Kotlin عبر القناة،
/// وiOS يرجع قيمًا آمنة بدون أن يرمي استثناء، وتخفي الواجهة ما لا يُدعم عبر [supportsOverlay].
abstract class PlatformFeatures {
  /// شاشة الفتح الإجبارية، الفقاعة، الويدجتس، عدم الإزعاج، المنبّهات الدقيقة، الصلاحيات الخاصة.
  bool get supportsOverlay;

  VoidCallback? onUnlock;
  void Function(String tab)? onOpenTab;
  void init() {}

  Future<void> secure(bool on);
  Future<void> dial(String number);
  Future<String?> initialMode();
  Future<void> apply(Map<String, dynamic> settings);
  Future<void> moveToBack();
  Future<bool> testWird();
  Future<bool> testPopup();
  Future<bool> testLock();
  Future<bool> has(String perm);
  Future<void> request(String perm);
  Future<void> openAppSettings();
  Future<void> scheduleReminders(String json);
  Future<void> testReminder(String json);
  Future<void> stopSound();
  Future<void> previewSound(String spec, {bool loud = false, int vol = 100});
  Future<Map<String, String>?> pickSound(String kind);
  Future<String?> pickImage();
  Future<void> pomoAlarm(int atMillis, String? json);
  Future<void> schedulePrayer(String json);
  Future<String?> timezoneName();
  Future<bool> tzChanged();
  Future<Map<String, dynamic>> dndStatus();
  Future<void> dndOpenSettings();
  Future<Map<String, dynamic>> dndRestore();
  Future<void> pushWidgets(String json);

  // ---- وقت الاستخدام والحجب (أندرويد فقط؛ الافتراضي آمن على iOS) ----
  Future<bool> usageGranted() async => false;
  Future<void> usageOpenSettings() async {}

  /// JSON: [{pkg,label,cat,ms,opens}] مرتبة تنازليًا.
  Future<String> usageToday() async => '[]';
  Future<String> usageRange(int fromMs, int toMs) async => '[]';

  /// JSON: [{pkg,label,cat,exempt}]
  Future<String> launchableApps() async => '[]';
  Future<void> pushGuard(String json) async {}

  /// أحداث الحجب منذ آخر سحب: [{ts,event,pkg,rule}]
  Future<String> guardEvents() async => '[]';
  Future<Map<String, dynamic>> guardInfo() async => const {'a11yAvailable': false, 'a11yEnabled': false, 'overlay': false, 'usage': false, 'battery': false};
  Future<void> openAccessibility() async {}
}

PlatformFeatures createPlatformFeatures() => Platform.isAndroid ? AndroidPlatformFeatures() : IosPlatformFeatures();
