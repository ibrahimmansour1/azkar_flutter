import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// بيانات إضافية للآية من الموسوعة القرآنية (quranpedia.net — نسخة 2026-11-24):
/// نبذة السورة، معاني الكلمات، موضوعات الآية. تُحمَّل عند أول استخدام فقط.
class QuranExtra {
  static Map<String, dynamic>? _info, _meanings, _topics;
  static Future<void>? _loading;

  static Future<void> ensure() => _loading ??= _load();

  static Future<void> _load() async {
    Future<Map<String, dynamic>?> read(String f) async {
      try {
        return jsonDecode(await rootBundle.loadString('assets/$f')) as Map<String, dynamic>;
      } catch (_) {
        return null;
      }
    }

    _info = await read('surah_info.json');
    _meanings = await read('meanings.json');
    _topics = await read('topics.json');
  }

  static Map<String, dynamic>? surah(int s) => _info?['$s'] as Map<String, dynamic>?;

  /// [(اسم الكتاب, [[كلمة, معنى], ...]), ...]
  static List<(String, List<List<String>>)> meanings(int s, int a) {
    final m = _meanings;
    if (m == null) return [];
    final books = (m['books'] as List).cast<String>();
    final e = (m['m'] as Map<String, dynamic>)['$s:$a'] as List?;
    if (e == null) return [];
    return [
      for (final b in e)
        (
          books[(b as List)[0] as int],
          [for (final w in (b[1] as List)) [(w as List)[0] as String, w[1] as String]],
        )
    ];
  }

  /// [(رقم الموضوع, اسمه, اسم الأب, الآيات المرتبطة), ...]
  static List<(String, String, String, String)> topics(int s, int a) {
    final t = _topics;
    if (t == null) return [];
    final ids = (t['a'] as Map<String, dynamic>)['$s:$a'] as List?;
    if (ids == null) return [];
    final d = t['t'] as Map<String, dynamic>;
    return [
      for (final id in ids)
        if (d['$id'] != null)
          ('$id', (d['$id'] as List)[0] as String, (d['$id'] as List)[1] as String, (d['$id'] as List)[2] as String)
    ];
  }
}
