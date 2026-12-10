import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// غلاف على SharedPreferences: قراءة JSON آمنة (التالف يرجع null بدل ما يوقف التطبيق).
class PrefsStore {
  final SharedPreferences raw;
  PrefsStore(this.raw);

  String? getString(String k) => raw.getString(k);
  Future<bool> setString(String k, String v) => raw.setString(k, v);

  T? getJson<T>(String key, T Function(dynamic) parse) {
    final s = raw.getString(key);
    if (s == null) return null;
    try {
      return parse(jsonDecode(s));
    } catch (_) {
      return null;
    }
  }

  Future<bool> setJson(String key, Object value) => raw.setString(key, jsonEncode(value));
}
