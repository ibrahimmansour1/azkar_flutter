import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:azkar/data/models/static_data.dart';

/// فهرس صفحات المصحف (604 صفحة، مصحف المدينة/مجمع الملك فهد): لكل صفحة [سورة، آية البداية، الجزء].
class Pages {
  static List<List<int>> _p = [];
  static Future<void> load() async {
    if (_p.isNotEmpty) return;
    try {
      final l = jsonDecode(await rootBundle.loadString('assets/pages.json')) as List;
      _p = [for (final e in l) (e as List).map((x) => (x as num).toInt()).toList()];
    } catch (_) {}
  }

  static bool get ok => _p.length == 604;
  static List<int> start(int page) => _p[page.clamp(1, 604).toInt() - 1];
  static int juz(int page) => start(page)[2];
  static String startLabel(int page) {
    final s = start(page);
    return 'سورة ${surahNames[s[0] - 1]} • آية ${s[1]}';
  }

  /// رقم الصفحة اللي فيها الآية.
  static int pageOf(int surah, int ayah) {
    var r = 1;
    for (var i = 0; i < _p.length; i++) {
      final s = _p[i];
      if (s[0] < surah || (s[0] == surah && s[1] <= ayah)) { r = i + 1; } else { break; }
    }
    return r;
  }

  /// آيات الصفحة [(سورة، آية)].
  static List<(int, int)> ayahs(int page) {
    final a = start(page);
    final end = page >= 604 ? [115, 1] : start(page + 1);
    final out = <(int, int)>[];
    var s = a[0], n = a[1];
    while (s < end[0] || (s == end[0] && n < end[1])) {
      out.add((s, n));
      n++;
      if (n > surahAyahs[s - 1]) { s++; n = 1; }
      if (s > 114) break;
    }
    return out;
  }
}
