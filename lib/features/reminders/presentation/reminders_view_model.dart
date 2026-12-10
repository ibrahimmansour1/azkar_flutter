import 'package:azkar/core/platform/platform_features.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:azkar/data/models/reminder.dart';
import 'package:azkar/data/repositories/reminder_repository.dart';

/// ViewModel التنبيهات: يحفظ ويجدول عبر كود Android الأصلي (AlarmManager + مشغّل الصوت).
class RemindersViewModel extends ChangeNotifier {
  final ReminderRepository _repo;
  final PlatformFeatures _native;
  RemindersViewModel(this._native, [ReminderRepository? repo]) : _repo = repo ?? ReminderRepository();

  List<Reminder> items = [];

  Future<void> load() async {
    items = await _repo.load();
    await _native.scheduleReminders(_repo.encode(items)); // إعادة الجدولة عند كل فتح
    notifyListeners();
  }

  List<Reminder> get sorted => [...items]..sort((a, b) => (a.h * 60 + a.m).compareTo(b.h * 60 + b.m));

  Future<void> _commit() async {
    await _repo.save(items);
    await _native.scheduleReminders(_repo.encode(items));
    notifyListeners();
  }

  Future<void> upsert(Reminder r) async {
    final i = items.indexWhere((x) => x.id == r.id);
    i >= 0 ? items[i] = r : items.add(r);
    await _commit();
  }

  Future<void> toggle(Reminder r, bool on) async {
    r.on = on;
    await _commit();
  }

  Future<void> remove(Reminder r) async {
    items.removeWhere((x) => x.id == r.id);
    await _commit();
  }

  Future<void> test(Reminder r) => _native.testReminder(jsonEncode(r.toJson()));
  Future<void> preview(String spec, {bool loud = false, int vol = 100}) => _native.previewSound(spec, loud: loud, vol: vol);
  Future<void> stopPreview() => _native.stopSound();
  Future<ReminderSound?> pick(String kind) async {
    final m = await _native.pickSound(kind);
    return m == null ? null : ReminderSound(m['spec']!, m['name']!);
  }

  /// وصف مختصر لتكرار التنبيه.
  String repeatLabel(Reminder r) {
    const names = ['الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
    if (r.date.isNotEmpty) return r.date;
    if (r.days.isEmpty || r.days.length == 7) return 'كل يوم';
    return r.days.map((d) => names[d]).join('، ');
  }
}

