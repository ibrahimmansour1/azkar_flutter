import 'package:flutter/foundation.dart';
import 'package:azkar/core/storage/prefs_store.dart';
import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/features/activity/data/activity_log.dart';
import 'package:azkar/features/wird/domain/wird_math.dart';

/// ورد القرآن اليومي: الهدف والموضع والختمات وإعدادات شاشة الورد الأصلية.
class QuranWirdViewModel extends ChangeNotifier {
  final PrefsStore _p;
  final ActivityLog log;
  QuranWirdViewModel(this._p, this.log) {
    log.addListener(notifyListeners);
  }

  int wGoal = 5, wPos = 1, wKhatmas = 0, wStart = 300, wDur = 10; // البداية بالدقائق من منتصف الليل (300 = 5:00)
  bool wLock = false, wUntil = true, wSkip = false;
  Map<String, int> wDays = {};

  void load() {
    final r = _p.raw;
    wGoal = r.getInt('wGoal') ?? 5;
    wPos = (r.getInt('wPos') ?? 1).clamp(1, quranPages).toInt();
    wKhatmas = r.getInt('wKhatmas') ?? 0;
    wStart = r.getInt('wStart') ?? 300;
    wDur = r.getInt('wDur') ?? 10;
    wLock = r.getBool('wLock') ?? false;
    wUntil = r.getBool('wUntil') ?? true;
    wSkip = r.getBool('wSkip') ?? false;
    wDays = _p.getJson('wDays', (d) => (d as Map).map((k, v) => MapEntry(k as String, (v as num).toInt()))) ?? {};
  }

  Future<void> save() async {
    final r = _p.raw;
    await r.setInt('wGoal', wGoal);
    await r.setInt('wPos', wPos);
    await r.setInt('wKhatmas', wKhatmas);
    await r.setInt('wStart', wStart);
    await r.setInt('wDur', wDur);
    await r.setBool('wLock', wLock);
    await r.setBool('wUntil', wUntil);
    await r.setBool('wSkip', wSkip);
    await _p.setJson('wDays', wDays);
  }

  /// يُستدعى بعد تعديل الإعدادات يدويًا من الواجهة.
  Future<void> change() async {
    await save();
    await log.commit();
  }

  void _syncHabit(String date) => log.mark('quran', date, (wDays[date] ?? 0) >= wGoal);

  /// صفحات قُرئت من شاشة الورد الأصلية والتطبيق مقفول (دون حفظ).
  void applyPending(String date, int n) {
    if (n == 0) return;
    wDays[date] = ((wDays[date] ?? 0) + n).clamp(0, quranPages).toInt();
    final a = advanceWird(pos: wPos, khatmas: wKhatmas, pages: n);
    wPos = a.pos;
    wKhatmas = a.khatmas;
    _syncHabit(date);
  }

  int wToday([DateTime? d]) => wDays[dayKey(d)] ?? 0;

  /// يضيف (أو يطرح لو [n] سالب) صفحات لقراءة اليوم ويحرّك موضع الورد؛ ويكمل عادة "ورد القرآن" لو تحقق الهدف.
  Future<void> wAdd(int n) async {
    final k = dayKey();
    final cur = wDays[k] ?? 0;
    final nv = (cur + n).clamp(0, quranPages).toInt();
    final real = nv - cur;
    if (real == 0) return;
    wDays[k] = nv;
    final a = advanceWird(pos: wPos, khatmas: wKhatmas, pages: real);
    wPos = a.pos;
    wKhatmas = a.khatmas;
    _syncHabit(k);
    await change();
  }

  Future<void> wSetGoal(int g) async {
    wGoal = g.clamp(1, quranPages).toInt();
    _syncHabit(dayKey());
    await change();
  }

  Future<void> wSetPos(int page) async {
    wPos = page.clamp(1, quranPages).toInt();
    await change();
  }

  @override
  void dispose() {
    log.removeListener(notifyListeners);
    super.dispose();
  }
}
