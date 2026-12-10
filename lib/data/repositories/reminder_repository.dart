import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:azkar/data/models/reminder.dart';

/// طبقة التخزين للتنبيهات (SharedPreferences، مفتاح 'reminders').
class ReminderRepository {
  static const _key = 'reminders';

  Future<List<Reminder>> load() async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString(_key);
    if (s == null || s.isEmpty) return [];
    try {
      return [for (final e in jsonDecode(s) as List) Reminder.fromJson(e as Map)];
    } catch (_) {
      return [];
    }
  }

  String encode(List<Reminder> l) => jsonEncode(l.map((e) => e.toJson()).toList());

  Future<void> save(List<Reminder> l) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, encode(l));
  }
}
