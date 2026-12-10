import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:azkar/core/storage/prefs_store.dart';
import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/data/models/app_models.dart';
import 'package:azkar/data/models/library_data.dart';
import 'package:azkar/features/activity/data/activity_log.dart';

/// ورد الأدعية (عشوائي بدون تكرار، ومربوط بالبوب أب) وعدّاد الأدعية اليومي.
class DuaWirdViewModel extends ChangeNotifier {
  final PrefsStore _p;
  final ActivityLog log;
  final Random _rnd;
  DuaWirdViewModel(this._p, this.log, {Random? rnd}) : _rnd = rnd ?? Random() {
    log.addListener(notifyListeners);
  }

  int dwGoal = 5, dwKhatmas = 0;
  List<String> dwDeck = []; // ترتيب عشوائي لأدعية الدورة الحالية (اللي لسه ما اتقرأتش)
  Map<String, int> dwDays = {};

  void load() {
    final r = _p.raw;
    dwGoal = r.getInt('dwGoal') ?? 5;
    dwKhatmas = r.getInt('dwKhatmas') ?? 0;
    dwDeck = _p.getJson('dwDeck', (d) => (d as List).map((e) => e as String).toList()) ?? [];
    dwDays = _p.getJson('dwDays', (d) => (d as Map).map((k, v) => MapEntry(k as String, (v as num).toInt()))) ?? {};
    dwEnsureDeck();
  }

  Future<void> save() async {
    await _p.raw.setInt('dwGoal', dwGoal);
    await _p.raw.setInt('dwKhatmas', dwKhatmas);
    await _p.setJson('dwDeck', dwDeck);
    await _p.setJson('dwDays', dwDays);
  }

  Future<void> change() async {
    await save();
    await log.commit();
  }

  int duasOn(DateTime d) {
    final k = dayKey(d);
    return log.hist.where((h) => h.src == 'dua' && dayKey(DateTime.fromMillisecondsSinceEpoch(h.ts)) == k).length;
  }

  bool duaReadToday(String id) => (log.prog['${dayKey()}|dua_$id'] ?? 0) > 0;

  Future<void> recordDua(String id, String text) async {
    final k = '${dayKey()}|dua_$id';
    if ((log.prog[k] ?? 0) > 0) return;
    log.prog[k] = 1;
    final first = text.split('\n').first;
    log.hist.add(Hist(first.length > 60 ? first.substring(0, 60) : first, 1, DateTime.now().millisecondsSinceEpoch, 'dua'));
    await log.commit();
  }

  int dwToday([DateTime? d]) => dwDays[dayKey(d)] ?? 0;

  List<String> get _allDuaIds => [for (final s in Library.duas) for (final i in s.items) i.id];

  /// يتأكد إن الدورة فيها أدعية: يشيل أي رقم قديم، ولو فاضية يخلط كل الأدعية من جديد.
  void dwEnsureDeck() {
    final ids = _allDuaIds;
    if (ids.isEmpty) return;
    final set = ids.toSet();
    dwDeck = dwDeck.where(set.contains).toList();
    if (dwDeck.isEmpty) dwDeck = [...ids]..shuffle(_rnd);
  }

  void _dwHabit(String k) => log.mark('duawird', k, (dwDays[k] ?? 0) >= dwGoal);

  /// يحسب دعاء مقروء (من التطبيق أو من البوب أب) في ورد اليوم المطلوب [k] (دون حفظ).
  void consume(String id, String k) {
    dwDays[k] = (dwDays[k] ?? 0) + 1;
    dwDeck.remove(id);
    if (dwDeck.isEmpty) {
      dwKhatmas++;
      dwEnsureDeck();
    }
    _dwHabit(k);
  }

  /// قراءة دعاء من شاشة الورد: يتسجل في عدّاد الأدعية اليومي ويتحسب في الورد.
  Future<void> dwRead(DuaItem item) async {
    final already = duaReadToday(item.id);
    consume(item.id, dayKey());
    if (already) {
      await change();
    } else {
      await save();
      await recordDua(item.id, item.text);
    }
  }

  /// دعاء آخر: ينقل الحالي لآخر الدورة.
  Future<void> dwSkip() async {
    if (dwDeck.length > 1) dwDeck.add(dwDeck.removeAt(0));
    await change();
  }

  Future<void> dwSetGoal(int g) async {
    dwGoal = g.clamp(1, 194).toInt();
    _dwHabit(dayKey());
    await change();
  }

  @override
  void dispose() {
    log.removeListener(notifyListeners);
    super.dispose();
  }
}
