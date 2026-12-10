import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:azkar/core/audio/audio_service.dart';

class Item {
  int id;
  String text, virtue, audio; // audio: رابط صوت اختياري (مثلًا من حصن المسلم)
  int target;
  bool on;
  Item({required this.id, required this.text, this.virtue = '', this.target = 33, this.on = true, this.audio = ''});
  Map<String, dynamic> toJson() => {'id': id, 'text': text, 'virtue': virtue, 'target': target, 'on': on, if (audio.isNotEmpty) 'audio': audio};
  factory Item.fromJson(Map<String, dynamic> j) => Item(
      id: (j['id'] as num).toInt(), text: j['text'] as String, virtue: (j['virtue'] ?? '') as String,
      target: (j['target'] as num).toInt(), on: (j['on'] ?? true) as bool, audio: (j['audio'] ?? '') as String);
}

class Hist {
  final String text, src;
  final int count, ts;
  Hist(this.text, this.count, this.ts, this.src);
  Map<String, dynamic> toJson() => {'text': text, 'count': count, 'ts': ts, 'src': src};
  factory Hist.fromJson(Map<String, dynamic> j) =>
      Hist(j['text'] as String, (j['count'] as num).toInt(), (j['ts'] as num).toInt(), (j['src'] ?? '') as String);
}

class Reflection {
  int id, surah, ayah, ts;
  String kind, title, text, note;
  Reflection({required this.id, this.kind = 'آية', this.title = '', this.surah = 0, this.ayah = 0, this.text = '', this.note = '', required this.ts});
  Map<String, dynamic> toJson() =>
      {'id': id, 'kind': kind, 'title': title, 'surah': surah, 'ayah': ayah, 'text': text, 'note': note, 'ts': ts};
  factory Reflection.fromJson(Map<String, dynamic> j) => Reflection(
      id: (j['id'] as num).toInt(), kind: (j['kind'] ?? 'آية') as String, title: (j['title'] ?? '') as String,
      surah: ((j['surah'] ?? 0) as num).toInt(), ayah: ((j['ayah'] ?? 0) as num).toInt(),
      text: (j['text'] ?? '') as String, note: (j['note'] ?? '') as String, ts: (j['ts'] as num).toInt());
}
