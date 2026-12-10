import 'package:azkar/features/habits/presentation/habits_view_model.dart';
import 'package:azkar/features/wird/presentation/quran_wird_view_model.dart';
import 'package:azkar/core/utils/dates.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:azkar/features/prayer_times/domain/prayer_models.dart';
import 'package:azkar/features/prayer_wird/data/prayer_wird_vm.dart';
import 'package:azkar/features/prayer_wird/domain/prayer_levels.dart';
import 'package:azkar/features/prayer_wird/domain/prayer_task.dart';

/// تسجيل الصلوات والسنن وقيام الليل يوميًا حسب المستوى، وتعليم العادات تلقائيًا.
class PrayerLevelsVm extends ChangeNotifier {
  final PrayerWirdVm _prayerWird;
  PrayerLevelsVm(this.habits, this._prayerWird);
  final HabitsViewModel habits;
  int tier = 2;
  Map<String, Map<String, int>> days = {}; // يوم → مفتاح → قيمة

  String get today => dayId(DateTime.now());
  Map<String, int> get _d => days.putIfAbsent(today, () => {});
  int v(String k) => days[today]?[k] ?? 0;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    tier = (p.getInt('pl_tier') ?? 2).clamp(0, qiyamTiers.length - 1);
    try {
      days = (jsonDecode(p.getString('pl_days') ?? '{}') as Map).map((k, m) => MapEntry(k as String, (m as Map).map((a, b) => MapEntry(a as String, (b as num).toInt()))));
    } catch (_) {}
    final keys = days.keys.toList()..sort();
    for (final k in keys.take((keys.length - 30).clamp(0, 999))) { days.remove(k); }
    _last = _calc();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('pl_tier', tier);
    await p.setString('pl_days', jsonEncode(days));
    notifyListeners();
    await _sync();
  }

  Future<void> setTier(int t) async { tier = t; await _save(); }
  Future<void> set(String k, int val) async { val <= 0 ? _d.remove(k) : _d[k] = val; await _save(); }
  Future<void> toggle(String k) => set(k, v(k) > 0 ? 0 : 1);

  /// حالة الصلاة: 0 لم تُسجَّل، 2 لم أصلِّ، 3 قضاء بدون عذر، 1 وحدي، 4 جماعة، 5 جماعة في المسجد.
  int status(String p) => v('$p.st');
  bool prayed(String p) => const [1, 4, 5].contains(status(p));
  Future<void> setStatus(String p, int s) async {
    if (status(p) == s) { _d.remove('$p.st'); } else { _d['$p.st'] = s; }
    final n = status(p);
    if (!const [1, 4, 5].contains(n)) { for (final f in ['kh', 'row1', 'takbeer']) { _d.remove('$p.$f'); } }
    else if (n < 4) { _d.remove('$p.row1'); }
    if (n == 1) _d.remove('$p.takbeer');
    await _save();
  }

  /// الصف الأول يرفع الحالة إلى «جماعة في المسجد»، والتكبيرة إلى «جماعة» على الأقل.
  Future<void> toggleExtra(String p, String f) async {
    final k = '$p.$f';
    if (v(k) > 0) { _d.remove(k); } else {
      _d[k] = 1;
      final st = status(p);
      if (f == 'row1' && st != 5) _d['$p.st'] = 5;
      if (f == 'takbeer' && st < 4) _d['$p.st'] = 4;
    }
    await _save();
  }

  int khushoo(String p) => v('$p.kh');
  Future<void> setKhushoo(String p, int n) async {
    if (!prayed(p)) return;
    if (khushoo(p) == n) { _d.remove('$p.kh'); } else { _d['$p.kh'] = n; }
    await _save();
  }

  double get khushooAvg {
    final a = [for (final p in wirdPrayers) if (khushoo(p.$1) > 0) khushoo(p.$1)];
    return a.isEmpty ? 0 : a.reduce((x, y) => x + y) / a.length;
  }

  int get prayedCount => wirdPrayers.where((p) => prayed(p.$1)).length;
  int get jamaaCount => wirdPrayers.where((p) => status(p.$1) >= 4).length;
  int get missedCount => wirdPrayers.where((p) => const [2, 3].contains(status(p.$1))).length;
  int get rawatibRak => rawatib.where((r) => r.$5 && v('rw.${r.$1}') > 0).fold(0, (a, r) => a + r.$4);
  int get rawatibTotal => rawatib.where((r) => r.$5).fold(0, (a, r) => a + r.$4);

  QiyamTier get plan => qiyamTiers[tier];
  bool get qiyamDone => v('q.rak') >= plan.rak && v('q.pages') >= plan.pages && plan.items.every((i) => v('q.i.${i.$1}') > 0);
  int get qiyamPercent {
    final parts = <double>[
      (v('q.rak') / plan.rak).clamp(0, 1),
      if (plan.pages > 0) (v('q.pages') / plan.pages).clamp(0, 1),
      for (final i in plan.items) v('q.i.${i.$1}') > 0 ? 1.0 : 0.0,
    ];
    return (parts.fold(0.0, (a, b) => a + b) / parts.length * 100).round();
  }

  /// بداية الثلث الأخير تقريبًا (من المغرب إلى فجر الغد).
  DateTime? lastThird(PrayerDay? today, PrayerDay? tomorrow) {
    final m = today?.times[Prayer.maghrib];
    final f = tomorrow?.times[Prayer.fajr] ?? today?.times[Prayer.fajr]?.add(const Duration(days: 1));
    if (m == null || f == null) return null;
    return m.add(Duration(seconds: (f.difference(m).inSeconds * 2 / 3).round()));
  }

  /// يضيف/يحدّث تذكير القيام قبل الفجر حسب الخطة.
  Future<void> addQiyamReminder() async {
    PrayerTask? old;
    for (final t in _prayerWird.tasks) { if (t.kind == 'custom' && t.title == 'قيام الليل') old = t; }
    if (old != null) {
      old..prayer = 'fajr'..after = false..offset = plan.offset..on = true;
      await _prayerWird.update();
    } else {
      await _prayerWird.add(PrayerTask(id: _prayerWird.nextId(), prayer: 'fajr', after: false, offset: plan.offset, kind: 'custom', title: 'قيام الليل'));
    }
  }

  Map<String, bool> _calc() => {
        for (final p in wirdPrayers) p.$1: prayed(p.$1),
        'jamaa': jamaaCount == 5,
        'rawatib': rawatibRak >= rawatibTotal,
        'duha': v('duha') > 0,
        'witr': v('witr') > 0,
        'qiyam': qiyamDone,
      };

  Map<String, bool>? _last;

  /// يحدّث العادات المقابلة فقط عند تغيّر حالتها هنا، فلا يمسح ما علّمته يدويًا.
  Future<void> _sync() async {
    final now = _calc();
    final last = _last ?? now;
    for (final e in now.entries) {
      if (last[e.key] != e.value && habits.hDone(e.key) != e.value) await habits.setHabit(e.key, e.value);
    }
    _last = now;
  }
}

