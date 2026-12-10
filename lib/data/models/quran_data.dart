import 'package:azkar/data/models/static_data.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:azkar/data/models/app_models.dart';

/// نص القرآن اختياري: ملف assets/quran.json بصيغة {"1":["آية1","آية2",...],"2":[...]}.
/// لو الملف فاضي ({}) بيكتب المستخدم نص الآية بنفسه. (شوف README لتوليده.)
class Quran {
  static final Map<int, List<String>> _t = {};
  static Future<void> load() async {
    try {
      final m = jsonDecode(await rootBundle.loadString('assets/quran.json')) as Map<String, dynamic>;
      m.forEach((k, v) => _t[int.parse(k)] = (v as List).map((e) => e as String).toList());
    } catch (_) {}
  }

  static bool get available => _t.isNotEmpty;
  static String? text(int s, int a) {
    final l = _t[s];
    if (l == null || a < 1 || a > l.length) return null;
    return l[a - 1];
  }
}

const kinds = ['آية', 'حديث', 'أثر', 'قول', 'أخرى'];

String refLabel(Reflection r) => r.surah > 0 ? 'سورة ${surahNames[r.surah - 1]} • آية ${r.ayah}' : '';

String dateLabel(int ts) {
  final d = DateTime.fromMillisecondsSinceEpoch(ts);
  return '${d.day}/${d.month}/${d.year}';
}
