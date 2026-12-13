import 'package:flutter/services.dart';
import 'platform_features.dart';

/// التنفيذ على Android: يمرّر كل شيء لكود Kotlin عبر MethodChannel `azkar/native`.
class AndroidPlatformFeatures extends PlatformFeatures {
  static const _ch = MethodChannel('azkar/native');
  @override
  bool get supportsOverlay => true;

  @override
  void init() {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'unlock') onUnlock?.call();
      if (call.method == 'openTab') onOpenTab?.call(call.arguments as String);
    });
  }

  Future<T?> _call<T>(String m, [dynamic args]) async {
    try {
      return await _ch.invokeMethod<T>(m, args);
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> _dnd(String m) async {
    final r = await _call<Map<Object?, Object?>>(m);
    return {'granted': r?['granted'] == true, 'active': r?['active'] == true, 'end': (r?['end'] as num?)?.toInt() ?? 0};
  }

  @override
  Future<void> secure(bool on) => _call('secure', on);
  @override
  Future<void> dial(String number) => _call('dial', number);
  @override
  Future<String?> initialMode() => _call<String>('initialMode');
  @override
  Future<void> apply(Map<String, dynamic> settings) => _call('apply', settings);
  @override
  Future<void> moveToBack() => _call('moveToBack');
  @override
  Future<bool> testWird() async => (await _call<bool>('testWird')) ?? false;
  @override
  Future<bool> testPopup() async => (await _call<bool>('testPopup')) ?? false;
  @override
  Future<bool> testLock() async => (await _call<bool>('testLock')) ?? false;
  @override
  Future<bool> has(String perm) async => (await _call<bool>('has', perm)) ?? false;
  @override
  Future<void> request(String perm) => _call('request', perm);
  @override
  Future<void> openAppSettings() => _call('openAppSettings');
  @override
  Future<void> scheduleReminders(String json) => _call('scheduleReminders', json);
  @override
  Future<void> testReminder(String json) => _call('testReminder', json);
  @override
  Future<void> stopSound() => _call('stopSound');
  @override
  Future<void> previewSound(String spec, {bool loud = false, int vol = 100}) => _call('previewSound', {'spec': spec, 'loud': loud, 'vol': vol});
  @override
  Future<Map<String, String>?> pickSound(String kind) async {
    final r = await _call<Map<Object?, Object?>>('pickSound', kind);
    if (r == null) return null;
    return {'spec': '${r['spec']}', 'name': '${r['name']}'};
  }

  @override
  Future<String?> pickImage() => _call<String>('pickImage');
  @override
  Future<void> pomoAlarm(int atMillis, String? json) => _call('pomoAlarm', {'at': atMillis, 'json': json});
  @override
  Future<void> schedulePrayer(String json) => _call('schedulePrayer', json);
  @override
  Future<String?> timezoneName() => _call<String>('timezoneName');
  @override
  Future<bool> tzChanged() async => (await _call<bool>('tzChanged')) ?? false;
  @override
  Future<Map<String, dynamic>> dndStatus() => _dnd('dndStatus');
  @override
  Future<void> dndOpenSettings() => _call('dndOpenSettings');
  @override
  Future<Map<String, dynamic>> dndRestore() => _dnd('dndRestore');
  @override
  Future<void> pushWidgets(String json) => _call('pushWidgets', json);

  @override
  Future<bool> usageGranted() async => (await _call<bool>('usageGranted')) ?? false;
  @override
  Future<void> usageOpenSettings() => _call('usageOpenSettings');
  @override
  Future<String> usageToday() async => (await _call<String>('usageToday')) ?? '[]';
  @override
  Future<String> usageRange(int fromMs, int toMs) async => (await _call<String>('usageDay', {'from': fromMs, 'to': toMs})) ?? '[]';
  @override
  Future<String> launchableApps() async => (await _call<String>('launchableApps')) ?? '[]';
  @override
  Future<void> pushGuard(String json) => _call('pushGuard', json);
  @override
  Future<String> guardEvents() async => (await _call<String>('guardEvents')) ?? '[]';
  @override
  Future<Map<String, dynamic>> guardInfo() async {
    final r = await _call<Map<Object?, Object?>>('guardInfo');
    bool b(String k) => r?[k] == true;
    return {'a11yAvailable': b('a11yAvailable'), 'a11yEnabled': b('a11yEnabled'), 'overlay': b('overlay'), 'usage': b('usage'), 'battery': b('battery')};
  }

  @override
  Future<void> openAccessibility() => _call('openAccessibility');
}
