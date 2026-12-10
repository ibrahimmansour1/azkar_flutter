import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/core/platform/android_platform_features.dart';
import 'package:azkar/core/platform/ios_platform_features.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ios', () {
    final p = IosPlatformFeatures();
    test('supportsOverlay is false', () => expect(p.supportsOverlay, isFalse));
    test('testLock returns false and does not throw', () async => expect(await p.testLock(), isFalse));
    test('has(any) returns false', () async => expect(await p.has('overlay'), isFalse));
    test('dndStatus returns granted=false', () async {
      final r = await p.dndStatus();
      expect(r['granted'], isFalse);
      expect(r['active'], isFalse);
    });
    test('initialMode is null and pickImage is null', () async {
      expect(await p.initialMode(), isNull);
      expect(await p.pickImage(), isNull);
    });
  });

  group('android', () {
    const ch = MethodChannel('azkar/native');
    test('supportsOverlay is true', () => expect(AndroidPlatformFeatures().supportsOverlay, isTrue));
    test('apply forwards the same map on channel azkar/native', () async {
      MethodCall? seen;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async { seen = c; return null; });
      await AndroidPlatformFeatures().apply({'a': 1});
      expect(seen?.method, 'apply');
      expect(seen?.arguments, {'a': 1});
    });
    test('channel failure returns safe default', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async => throw PlatformException(code: 'x'));
      expect(await AndroidPlatformFeatures().has('overlay'), isFalse);
    });
  });
}
