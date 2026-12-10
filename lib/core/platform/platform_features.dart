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
}

PlatformFeatures createPlatformFeatures() => Platform.isAndroid ? AndroidPlatformFeatures() : IosPlatformFeatures();
