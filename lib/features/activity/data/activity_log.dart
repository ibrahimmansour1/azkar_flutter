import 'package:flutter/foundation.dart';
import 'package:azkar/core/storage/prefs_store.dart';
import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/data/models/app_models.dart';

/// سجل النشاط المشترك بين الأذكار والعادات والأوراد: السجل التاريخي، تقدم اليوم، وأيام إنجاز العادات.
/// أي تعديل يمر عبر [commit] فيُحفظ ويُبلَّغ كل من يستمع (ViewModels الميزات).
class ActivityLog extends ChangeNotifier {
  final PrefsStore _p;
  ActivityLog(this._p);

  List<Hist> hist = [];
  Map<String, int> prog = {};
  Map<String, Set<String>> hdays = {};

  void load() {
    hist = _p.getJson('hist', (d) => (d as List).map((e) => Hist.fromJson(e as Map<String, dynamic>)).toList()) ?? [];
    prog = _p.getJson('prog', (d) => (d as Map).map((k, v) => MapEntry(k as String, (v as num).toInt()))) ?? {};
    hdays = _p.getJson('hdays', (d) => (d as Map).map((k, v) => MapEntry(k as String, (v as List).map((e) => e as String).toSet()))) ?? {};
  }

  Future<void> save() async {
    await _p.setJson('hist', hist.map((e) => e.toJson()).toList());
    await _p.setJson('prog', prog);
    await _p.setJson('hdays', hdays.map((k, v) => MapEntry(k, v.toList())));
  }

  Future<void> commit() async {
    await save();
    notifyListeners();
  }

  bool hDone(String id, [DateTime? d]) => hdays[id]?.contains(dayKey(d)) ?? false;

  /// يضع/يشيل يوم إنجاز لعادة (دون حفظ — يتولاه [commit]).
  void mark(String habitId, String key, bool done) {
    if (done) {
      (hdays[habitId] ??= <String>{}).add(key);
    } else {
      hdays[habitId]?.remove(key);
    }
  }
}
