import 'package:azkar/features/habits/presentation/habits_view_model.dart';
import 'package:azkar/features/wird/presentation/quran_wird_view_model.dart';
import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/data/models/static_data.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:azkar/data/models/productivity_models.dart';
import 'package:azkar/features/prayer_times/domain/prayer_models.dart';
import 'package:azkar/features/prayer_wird/domain/prayer_task.dart';
import 'package:azkar/features/reading_wird/data/reading_vm.dart';
import 'package:azkar/features/tasks/presentation/productivity_view_model.dart';

const List<(String, String)> wirdPrayers = [('fajr', 'الفجر'), ('dhuhr', 'الظهر'), ('asr', 'العصر'), ('maghrib', 'المغرب'), ('isha', 'العشاء')];

/// أوراد وعادات مرتبطة بالصلوات: كل مهمة تُجدول مع وقت الصلاة (قبلها/بعدها) وتُسجَّل عند إنجازها.
class PrayerWirdVm extends ChangeNotifier {
  final Prod _prod;
  final ReadingVm _readingVm;
  PrayerWirdVm(this.habits, this.quran, this._prod, this._readingVm);
  final HabitsViewModel habits;
  final QuranWirdViewModel quran;
  /// يُضبط من جذر التركيب (يتفادى دورة مع PrayerAlertsScheduler).
  Future<void> Function()? onReschedule;
  List<PrayerTask> tasks = [];
  Map<String, List<int>> done = {}; // يوم → معرّفات المنجز

  String get today => dayId(DateTime.now());

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    try {
      tasks = [for (final e in (jsonDecode(p.getString('prayer_wird') ?? '[]') as List)) PrayerTask.fromJson(e as Map)];
      done = ((jsonDecode(p.getString('prayer_wird_done') ?? '{}') as Map)).map((k, v) => MapEntry(k as String, [for (final e in v as List) (e as num).toInt()]));
    } catch (_) {}
    // نحتفظ بآخر 14 يومًا فقط
    final keys = done.keys.toList()..sort();
    for (final k in keys.take((keys.length - 14).clamp(0, 999))) { done.remove(k); }
  }

  Future<void> _save({bool resched = true}) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('prayer_wird', jsonEncode([for (final t in tasks) t.toJson()]));
    await p.setString('prayer_wird_done', jsonEncode(done));
    notifyListeners();
    if (resched) onReschedule?.call();
  }

  List<PrayerTask> of(String prayer) => tasks.where((t) => t.prayer == prayer).toList();
  bool isDone(PrayerTask t) => (done[today] ?? []).contains(t.id);
  int get total => tasks.where((t) => t.on).length;
  int get doneCount => tasks.where((t) => t.on && isDone(t)).length;

  Track? trackOf(PrayerTask t) {
    for (final k in _prod.tracks) { if (k.id == t.trackId) return k; }
    return null;
  }

  /// النص المعروض للمهمة.
  String label(PrayerTask t) {
    switch (t.kind) {
      case 'wird':
        return 'اقرأ ${_n(t.pages)} من وردك اليومي';
      case 'review':
      case 'hifz':
        final k = trackOf(t);
        final pre = t.kind == 'review' ? 'مراجعة' : 'حفظ';
        return k == null ? (t.title.isEmpty ? pre : t.title) : '$pre: ${k.name} (${_n(k.goal)})';
      case 'tafsir':
      case 'riyad':
        return _readingVm.taskLabel(t.kind);
      case 'surah':
        return 'قراءة سورة ${t.surah == null ? '' : surahNames[t.surah! - 1]}';
      default:
        return t.title.isEmpty ? wirdKinds[t.kind]! : t.title;
    }
  }

  String _n(double v) => v == v.roundToDouble() ? '${v.round()} صفحة' : '$v صفحة';

  Future<void> add(PrayerTask t) async { tasks.add(t); await _save(); }
  Future<void> update() async => _save();
  Future<void> remove(PrayerTask t) async {
    tasks.removeWhere((x) => x.id == t.id);
    await _save();
    await _syncHabit();
  }

  Future<void> toggle(PrayerTask t) async {
    final list = done.putIfAbsent(today, () => []);
    final was = list.contains(t.id);
    if (was) { list.remove(t.id); } else { list.add(t.id); }
    final d = was ? -1 : 1;
    if (t.kind == 'tafsir' || t.kind == 'riyad') {
      await _readingVm.read(t.kind, d);
    } else if (t.kind == 'wird') {
      await quran.wAdd((t.pages * d).round());
    } else if ((t.kind == 'review' || t.kind == 'hifz') && trackOf(t) != null) {
      await _prod.trackStep(trackOf(t)!, d);
    }
    await _save();
    await _syncHabit();
  }

  /// عادة «ورد مرتبط بالصلوات» تُعلَّم تلقائيًا لو أنجزت كل مهام اليوم.
  Future<void> _syncHabit() async {
    final all = total > 0 && doneCount >= total;
    if (habits.hDone('prayerwird') != all) await habits.setHabit('prayerwird', all);
  }

  int _id = DateTime.now().millisecondsSinceEpoch;
  int nextId() => ++_id;

  /// قوالب جاهزة (تُضاف فوق الموجود).
  Future<void> applyTemplate(String id) async {
    switch (id) {
      case 'khatma':
        final g = quran.wGoal, base = g ~/ 5, rem = g % 5;
        for (var i = 0; i < 5; i++) {
          final n = base + (i < rem ? 1 : 0);
          if (n > 0) tasks.add(PrayerTask(id: nextId(), prayer: wirdPrayers[i].$1, kind: 'wird', pages: n.toDouble(), offset: 5));
        }
        break;
      case 'hifz':
        final h = _prod.tracks.where((k) => k.kind == 'hifz').toList(), r = _prod.tracks.where((k) => k.kind == 'review').toList();
        tasks.add(PrayerTask(id: nextId(), prayer: 'fajr', kind: 'hifz', trackId: h.isEmpty ? null : h.first.id, title: 'حفظ جديد', offset: 15));
        tasks.add(PrayerTask(id: nextId(), prayer: 'asr', kind: 'review', trackId: r.isEmpty ? null : r.first.id, title: 'مراجعة المحفوظ', offset: 10));
        tasks.add(PrayerTask(id: nextId(), prayer: 'isha', kind: 'ayat', title: 'مراجعة آيات اليوم قبل النوم', offset: 15));
        break;
      case 'after':
        for (final p in wirdPrayers) {
          tasks.add(PrayerTask(id: nextId(), prayer: p.$1, kind: 'dhikr', title: 'أذكار بعد الصلاة + آية الكرسي', offset: 1));
        }
        break;
      case 'night':
        tasks.add(PrayerTask(id: nextId(), prayer: 'maghrib', kind: 'dhikr', title: 'أذكار المساء', offset: 10));
        tasks.add(PrayerTask(id: nextId(), prayer: 'isha', kind: 'surah', surah: 67, offset: 20));
        tasks.add(PrayerTask(id: nextId(), prayer: 'fajr', kind: 'dhikr', title: 'أذكار الصباح', offset: 10));
        break;
    }
    await _save();
  }
}

