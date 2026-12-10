import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:azkar/core/storage/prefs_store.dart';
import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/data/models/app_models.dart';
import 'package:azkar/data/models/static_data.dart';
import 'package:azkar/features/activity/data/activity_log.dart';

/// الأذكار القابلة للتعديل (التي تظهر عند الفتح)، وتقدم أذكار الصباح/المساء/النوم.
class ItemsViewModel extends ChangeNotifier {
  final PrefsStore _p;
  final ActivityLog log;
  final Random _rnd;
  ItemsViewModel(this._p, this.log, {Random? rnd}) : _rnd = rnd ?? Random() {
    log.addListener(notifyListeners);
  }

  List<Item> items = [];
  int last = 0;

  List<Hist> get hist => log.hist;
  Map<String, int> get prog => log.prog;

  void load() {
    items = _p.getJson('items', (d) => (d as List).map((e) => Item.fromJson(e as Map<String, dynamic>)).toList()) ?? [];
    if (items.isEmpty) {
      var i = 1;
      items = [for (final d in defaultDhikrs) Item(id: i++, text: d[0] as String, target: d[1] as int, virtue: d[2] as String)];
      save(); // the native overlay reads these from prefs, so persist the defaults
    }
    last = _p.raw.getInt('last') ?? 0;
  }

  Future<void> save() async {
    await _p.setJson('items', items.map((e) => e.toJson()).toList());
    await _p.raw.setInt('last', last);
  }

  Future<void> change() async {
    await save();
    await log.commit();
  }

  Item? pick() {
    final pool = items.where((i) => i.on).toList();
    if (pool.isEmpty) return null;
    final cand = pool.length > 1 ? pool.where((i) => i.id != last).toList() : pool;
    final c = cand[_rnd.nextInt(cand.length)];
    last = c.id;
    save();
    return c;
  }

  Future<void> record(String text, int count, String src) async {
    if (count <= 0) return;
    hist.add(Hist(text, count, DateTime.now().millisecondsSinceEpoch, src));
    await log.commit();
  }

  int done(Cat c, int i) => prog['${dayKey()}|${c.name}_$i'] ?? 0;

  Future<void> bump(Cat c, int i) async {
    final r = routines[c]![i];
    final k = '${dayKey()}|${c.name}_$i';
    final n = prog[k] ?? 0;
    if (n >= r.count) return;
    prog[k] = n + 1;
    if (n + 1 == r.count) {
      hist.add(Hist(r.text.length > 40 ? r.text.substring(0, 40) : r.text, r.count, DateTime.now().millisecondsSinceEpoch, 'daily'));
    }
    final all = routines[c]!;
    var ok = true;
    for (var j = 0; j < all.length; j++) {
      if (done(c, j) < all[j].count) { ok = false; break; }
    }
    if (ok) log.mark(c.name, dayKey(), true);
    await log.commit();
  }

  Future<void> resetDay(Cat c) async {
    for (var i = 0; i < routines[c]!.length; i++) {
      prog.remove('${dayKey()}|${c.name}_$i');
    }
    await log.commit();
  }

  @override
  void dispose() {
    log.removeListener(notifyListeners);
    super.dispose();
  }
}
