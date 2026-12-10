import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

List<dynamic> _decode(String s) => jsonDecode(s) as List<dynamic>;
Map<String, dynamic> _decodeMap(String s) => jsonDecode(s) as Map<String, dynamic>;

/// رياض الصالحين: أبواب (عنوان، كتاب، رقم أول وحدة) ووحدات (باب، رقم الحديث، فقرات، مقدمة اختيارية).
class RiyadData {
  final List<Map<String, dynamic>> chapters, units;
  RiyadData(this.chapters, this.units);
  String chapterOf(int unit) => (chapters[(units[unit]['c'] as num).toInt()]['t'] ?? '') as String;
}

/// تنظيف الحواشي [[…]] من نص التفسير وتقليل الأسطر الفارغة.
String cleanTafsir(String t) => t.replaceAll(RegExp(r'\[\[.*?\]\]', dotAll: true), '').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();

/// تحميل التفسير لكل سورة عند الطلب (آخر سورتين فقط تبقيان في الذاكرة).
class ReadingContent {
  final Map<String, Map<int, String>> _tafsir = {};
  final List<String> _order = [];
  RiyadData? _riyad;

  Future<Map<int, String>> tafsirSurah(String book, int surah) async {
    final key = '$book/$surah';
    final hit = _tafsir[key];
    if (hit != null) return hit;
    final raw = await rootBundle.loadString('assets/tafsir/$book/${surah.toString().padLeft(3, '0')}.json');
    final list = await compute(_decode, raw);
    final m = <int, String>{for (final e in list) (e['ayah'] as num).toInt(): (e['text'] ?? '') as String};
    _tafsir[key] = m;
    _order.add(key);
    while (_order.length > 2) { _tafsir.remove(_order.removeAt(0)); }
    return m;
  }

  /// تفسير آية؛ لو لا مدخل لها (السعدي أحيانًا يجمع آيات) يرجع null.
  Future<String?> tafsirOf(String book, int surah, int ayah) async {
    final t = (await tafsirSurah(book, surah))[ayah];
    return t == null || t.trim().isEmpty ? null : cleanTafsir(t);
  }

  Future<RiyadData> riyad() async {
    if (_riyad != null) return _riyad!;
    final raw = await rootBundle.loadString('assets/hadith/riyad_units.json');
    final m = await compute(_decodeMap, raw);
    return _riyad = RiyadData(
      [for (final c in m['chapters'] as List) (c as Map).cast<String, dynamic>()],
      [for (final u in m['units'] as List) (u as Map).cast<String, dynamic>()],
    );
  }
}

