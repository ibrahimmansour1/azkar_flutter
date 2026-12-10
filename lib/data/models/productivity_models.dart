import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

const priColors = [Colors.transparent, Color(0xFFD1453B), Color(0xFFEB8909), Color(0xFF246FE0), Color(0xFF8A8A8A)];
const priNames = ['', 'عاجل', 'مهم', 'عادي', 'بدون أولوية'];
const repNames = {'daily': 'يوميًا', 'weekdays': 'أيام العمل', 'days': 'أسبوعيًا', 'monthly': 'شهريًا'};

class SubTask {
  String t;
  bool d;
  SubTask(this.t, [this.d = false]);
  Map<String, dynamic> toJson() => {'t': t, 'd': d};
  factory SubTask.fromJson(Map m) => SubTask(m['t'] as String, m['d'] == true);
}

class Task {
  int id;
  String title, notes, proj, due, time, rep, remDay;
  int pri, est, pos, doneTs;
  List<String> tags;
  List<int> repDays;
  List<SubTask> sub;
  bool done;
  Task({
    int? id, this.title = '', this.notes = '', this.proj = '', this.due = '', this.time = '', this.rep = '', this.remDay = '',
    this.pri = 4, this.est = 0, this.pos = 0, this.doneTs = 0, List<String>? tags, List<int>? repDays, List<SubTask>? sub, this.done = false,
  })  : id = id ?? DateTime.now().microsecondsSinceEpoch,
        tags = tags ?? [],
        repDays = repDays ?? [],
        sub = sub ?? [];
  Task copy() => Task.fromJson(jsonDecode(jsonEncode(toJson())) as Map);
  Map<String, dynamic> toJson() => {
        'id': id, 'title': title, 'notes': notes, 'proj': proj, 'due': due, 'time': time, 'rep': rep, 'remDay': remDay,
        'pri': pri, 'est': est, 'pos': pos, 'doneTs': doneTs, 'tags': tags, 'repDays': repDays,
        'sub': sub.map((e) => e.toJson()).toList(), 'done': done,
      };
  factory Task.fromJson(Map m) => Task(
        id: (m['id'] as num).toInt(), title: (m['title'] ?? '') as String, notes: (m['notes'] ?? '') as String,
        proj: (m['proj'] ?? '') as String, due: (m['due'] ?? '') as String, time: (m['time'] ?? '') as String,
        rep: (m['rep'] ?? '') as String, remDay: (m['remDay'] ?? '') as String,
        pri: ((m['pri'] ?? 4) as num).toInt(), est: ((m['est'] ?? 0) as num).toInt(), pos: ((m['pos'] ?? 0) as num).toInt(),
        doneTs: ((m['doneTs'] ?? 0) as num).toInt(),
        tags: [for (final e in (m['tags'] ?? []) as List) e as String],
        repDays: [for (final e in (m['repDays'] ?? []) as List) (e as num).toInt()],
        sub: [for (final e in (m['sub'] ?? []) as List) SubTask.fromJson(e as Map)],
        done: m['done'] == true,
      );
}

/// خطة حفظ أو مراجعة بمقدار يومي بالصفحات (يدعم الربع والنصف).
class Track {
  int id, from, to, cyc;
  String kind, name; // hifz | review
  double goal, pos;
  Map<String, double> days;
  Track({required this.id, required this.kind, required this.name, required this.from, required this.to, required this.goal, double? pos, this.cyc = 0, Map<String, double>? days})
      : pos = pos ?? from.toDouble(),
        days = days ?? {};
  Map<String, dynamic> toJson() => {'id': id, 'kind': kind, 'name': name, 'from': from, 'to': to, 'goal': goal, 'pos': pos, 'cyc': cyc, 'days': days};
  factory Track.fromJson(Map m) => Track(
        id: (m['id'] as num).toInt(), kind: m['kind'] as String, name: m['name'] as String, from: (m['from'] as num).toInt(), to: (m['to'] as num).toInt(),
        goal: (m['goal'] as num).toDouble(), pos: (m['pos'] as num).toDouble(), cyc: ((m['cyc'] ?? 0) as num).toInt(),
        days: ((m['days'] ?? {}) as Map).map((k, v) => MapEntry(k as String, (v as num).toDouble())),
      );
}

const List<(String, String, String, List<int>?, String, int)> fixedWird = [
  // id, الاسم, الوقت, أيام (null = كل يوم), رمز, رقم السورة (0 = لا يوجد نص للقراءة)
  ('kahf', 'سورة الكهف', 'يوم الجمعة', [5], '📗', 18),
  ('mulk', 'سورة الملك', 'قبل النوم', null, '🌙', 67),
  ('sajda', 'سورة السجدة', 'قبل النوم', null, '🛏️', 32),
  ('yasin', 'سورة يس', 'أول النهار', null, '☀️', 36),
  ('waqia', 'سورة الواقعة', 'مساءً', null, '🌇', 56),
  ('baq2', 'آخر آيتين من البقرة', 'ليلًا', null, '✨', 0),
  ('muawwidhat', 'الإخلاص والمعوذتان', 'بعد كل صلاة', null, '🕌', 0),
  ('salawat', 'الصلاة على النبي ﷺ', 'يوم الجمعة', [5], '💚', 0),
];
const prayerSlots = [('fajr', 'الفجر'), ('duha', 'الضحى'), ('dhuhr', 'الظهر'), ('asr', 'العصر'), ('maghrib', 'المغرب'), ('isha', 'العشاء')];
const planPresets = [('ختمة في شهر', 30), ('ختمتان في شهر (رمضان)', 15), ('ختمة كل شهرين', 60), ('ختمة في 3 أشهر', 90), ('ختمة في 6 أشهر', 180), ('ختمة في سنة', 365)];

String gLabel(double g) => g == .25 ? 'ربع صفحة' : g == .5 ? 'نصف صفحة' : g == 1 ? 'صفحة' : g == 2 ? 'صفحتان' : '${g.toStringAsFixed(g == g.roundToDouble() ? 0 : 2)} صفحة';
