import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:azkar/core/audio/audio_service.dart';

class HisnItem {
  final int id, repeat;
  final String text;
  final String audio; // رابط صوت الذكر (فارغ لو غير متوفر)
  HisnItem(this.id, this.repeat, this.text, [this.audio = '']);
}

class HisnCat {
  final int id;
  final String name;
  final List<HisnItem> items;
  final String audio; // صوت القسم كاملًا
  HisnCat(this.id, this.name, this.items, [this.audio = '']);
}

class DuaItem {
  final String id, text, ref, note;
  DuaItem(this.id, this.text, this.ref, this.note);
}

class DuaSec {
  final String id, title;
  final bool popup;
  final List<DuaItem> items;
  DuaSec(this.id, this.title, this.popup, this.items);
}

class Library {
  static List<HisnCat> hisn = [];
  static final Map<int, HisnCat> hisnById = {};
  static List<DuaSec> duas = [];

  static Future<void> load() async {
    final h = jsonDecode(await rootBundle.loadString('assets/hisn.json')) as Map<String, dynamic>;
    hisn = [
      for (final c in h['azkar'] as List)
        HisnCat(
          (c['CategoryID'] as num).toInt(),
          c['CategoryName_Ar'] as String,
          [
            for (final z in c['Zikr'] as List)
              HisnItem((z['ZirkID'] as num).toInt(), ((z['Repeat number'] ?? 1) as num).toInt().clamp(1, 1000), z['Arabic'] as String, (z['Audio'] ?? '') as String),
          ],
          (c['Audio'] ?? '') as String,
        ),
    ];
    for (final c in hisn) {
      hisnById[c.id] = c;
    }
    final d = jsonDecode(await rootBundle.loadString('assets/duas.json')) as Map<String, dynamic>;
    duas = [
      for (final s in d['sections'] as List)
        DuaSec(s['id'] as String, s['title'] as String, (s['popup'] ?? false) as bool, [
          for (final i in s['items'] as List) DuaItem(i['id'] as String, i['text'] as String, (i['ref'] ?? '') as String, (i['note'] ?? '') as String),
        ]),
    ];
  }
}

/// يشيل التشكيل وعلامات المصحف عشان البحث يلقط الكلمة بأي تشكيل.
String stripAr(String s) => s
    .replaceAll(RegExp('[ً-ٰٟۖ-ۭـ]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه');

// ---------------------------------------------------------------- المكتبة
