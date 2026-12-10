import 'package:shared_preferences/shared_preferences.dart';
import 'package:azkar/core/platform/ios_platform_features.dart';
import 'package:azkar/core/storage/prefs_store.dart';

Future<PrefsStore> memPrefs([Map<String, Object> v = const {}]) async {
  SharedPreferences.setMockInitialValues(v);
  return PrefsStore(await SharedPreferences.getInstance());
}

/// منصة وهمية تسجّل استدعاءات apply.
class RecordingPlatform extends IosPlatformFeatures {
  final applied = <Map<String, dynamic>>[];
  @override
  Future<void> apply(Map<String, dynamic> settings) async => applied.add(settings);
}
