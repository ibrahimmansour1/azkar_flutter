import 'package:flutter/foundation.dart';
import 'package:azkar/core/storage/prefs_store.dart';
import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/data/models/library_data.dart';
import 'package:azkar/data/models/static_data.dart';
import 'package:azkar/features/activity/data/activity_log.dart';
import 'package:azkar/features/habits/domain/streak.dart';
import 'package:azkar/core/ui/ui.dart';

/// عادات اليوم (أذكار + عبادات) المخصصة والمخفية والأيقونات، وأيام الإنجاز والسلاسل.
class HabitsViewModel extends ChangeNotifier {
  final PrefsStore _p;
  final ActivityLog log;
  HabitsViewModel(this._p, this.log) {
    log.addListener(notifyListeners);
  }

  List<Habit> custom = [];
  Set<String> hidden = {};
  Map<String, String> iconOv = {};

  Map<String, Set<String>> get hdays => log.hdays;

  void load() {
    custom = _p.getJson('custom', (d) => (d as List).map((e) => Habit.fromJson(e as Map<String, dynamic>)).toList()) ?? [];
    hidden = (_p.raw.getStringList('hidden') ?? <String>[]).toSet();
    iconOv = _p.getJson('iconov', (d) => (d as Map).map((k, v) => MapEntry(k as String, v as String))) ?? {};
  }

  Future<void> _change() async {
    await _p.setJson('custom', custom.map((e) => e.toJson()).toList());
    await _p.raw.setStringList('hidden', hidden.toList());
    await _p.setJson('iconov', iconOv);
    await log.commit();
  }

  List<Habit> habitsOf(String group) {
    if (group == 'hisn') {
      return [
        for (final c in Library.hisn)
          Habit('hisn_${c.id}', c.name, iconOv['hisn_${c.id}'] ?? hisnIconFor(c.name), 'hisn', hisn: c.id),
      ];
    }
    return [...(group == 'azkar' ? azkarHabits : worshipHabits), ...custom.where((h) => h.group == group)].where((h) => !hidden.contains(h.id)).toList();
  }

  bool hDone(String id, [DateTime? d]) => log.hDone(id, d);

  Future<void> setHabit(String id, bool v, [DateTime? d]) async {
    log.mark(id, dayKey(d), v);
    await log.commit();
  }

  Future<void> toggleHabit(String id, [DateTime? d]) => setHabit(id, !hDone(id, d), d);

  int streak(Habit h) => streakOf(applies: h.appliesOn, doneKeys: hdays[h.id] ?? const {}, today: DateTime.now());

  String iconFor(Habit h) => iconOv[h.id] ?? h.icon;

  Future<void> setIcon(String id, String icon) async {
    iconOv[id] = icon;
    await _change();
  }

  Future<void> addCustomHabit(String name, String icon, String group) async {
    custom.add(Habit('c${DateTime.now().millisecondsSinceEpoch}', name, icon, group, custom: true));
    await _change();
  }

  /// يضيف قسمًا من حصن المسلم كعادة (أو يُظهره لو كان موجودًا ومخفيًا).
  Future<void> addHisnHabit(int hisnId, String name) async {
    final ex = [...azkarHabits, ...custom].where((h) => h.hisn == hisnId).toList();
    if (ex.isNotEmpty) {
      for (final h in ex) { hidden.remove(h.id); }
    } else {
      custom.add(Habit('h$hisnId', name, hisnIconFor(name), 'azkar', hisn: hisnId, custom: true));
    }
    await _change();
  }

  bool hasHisnHabit(int hisnId) => [...azkarHabits, ...custom].any((h) => h.hisn == hisnId && !hidden.contains(h.id));

  Future<void> removeCustomHabit(String id) async {
    custom.removeWhere((h) => h.id == id);
    hdays.remove(id);
    await _change();
  }

  Future<void> setHidden(String id, bool v) async {
    v ? hidden.add(id) : hidden.remove(id);
    await _change();
  }

  @override
  void dispose() {
    log.removeListener(notifyListeners);
    super.dispose();
  }
}
