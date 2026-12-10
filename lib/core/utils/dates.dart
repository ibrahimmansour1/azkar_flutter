import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مفاتيح الأيام بصيغة yyyy-MM-dd، ويوم الأسبوع بنظام JS (0 = الأحد ... 6 = السبت).
String dkey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime kdate(String k) {
  final p = k.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

String addK(String k, int n) {
  final d = kdate(k);
  return dkey(DateTime(d.year, d.month, d.day + n));
}

int jsDay(DateTime d) => d.weekday % 7;
String todayK() => dkey(DateTime.now());
const dayNames = ['الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
String dueLabel(String k) {
  final t = todayK();
  if (k == t) return 'اليوم';
  if (k == addK(t, 1)) return 'غدًا';
  if (k == addK(t, -1)) return 'أمس';
  final d = kdate(k);
  return '${dayNames[jsDay(d)]} ${d.day}/${d.month}';
}

DateTime weekStart(DateTime d) {
  final x = DateTime(d.year, d.month, d.day);
  return DateTime(x.year, x.month, x.day - ((jsDay(x) + 1) % 7)); // الأسبوع يبدأ السبت
}

/// مفتاح اليوم الحالي (أو [d]) بصيغة yyyy-MM-dd.
String dayKey([DateTime? d]) => dkey(d ?? DateTime.now());
