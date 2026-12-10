import 'package:azkar/core/platform/platform_features.dart';
import 'package:azkar/features/dhikr/presentation/items_view_model.dart';
import 'package:azkar/features/wird/presentation/quran_wird_view_model.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/data/models/pages.dart';
import 'package:azkar/data/models/productivity_models.dart';

class Prod extends ChangeNotifier {
  final ItemsViewModel dhikr;
  final QuranWirdViewModel wirdVm;
  final PlatformFeatures _native;
  Prod(this.dhikr, this.wirdVm, this._native);
  List<Task> tasks = [];
  List<Map<String, dynamic>> tlog = []; // {ts,id,pri,proj}
  List<Map<String, dynamic>> plog = []; // {ts,min,task}
  List<String> projects = ['شخصي', 'عمل', 'دراسة', 'عبادة'];
  Map<String, List<Map<String, dynamic>>> wkGoals = {};
  Map<String, Map<String, String>> wkNotes = {};
  // بومودورو
  String pmMode = 'f', pmDh = '';
  bool pmRun = false, pmAuto = false, pmQuiet = true;
  String pmSound = 'res:bell';
  int pmEnd = 0, pmRem = 0, pmCyc = 0, pmTask = 0, pmF = 25, pmS = 5, pmL = 15, pmEvery = 4;
  // خطط الورد
  Map<String, dynamic>? plan; // {days,start,startPos,g}
  bool splitOn = false;
  List<String> splitSlots = ['fajr', 'asr', 'isha'];
  Map<String, List<String>> splitDone = {};
  List<Track> tracks = [];
  List<String> fixedOn = ['kahf', 'mulk'];
  Map<String, List<String>> fixedDone = {};

  Timer? _tick;
  String? message; // رسالة قصيرة تعرضها الواجهة

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString('prod');
    if (s != null) {
      try {
        final m = jsonDecode(s) as Map;
        tasks = [for (final e in (m['tasks'] ?? []) as List) Task.fromJson(e as Map)];
        tlog = [for (final e in (m['tlog'] ?? []) as List) Map<String, dynamic>.from(e as Map)];
        plog = [for (final e in (m['plog'] ?? []) as List) Map<String, dynamic>.from(e as Map)];
        projects = [for (final e in (m['projects'] ?? projects) as List) e as String];
        wkGoals = ((m['wkGoals'] ?? {}) as Map).map((k, v) => MapEntry(k as String, [for (final e in v as List) Map<String, dynamic>.from(e as Map)]));
        wkNotes = ((m['wkNotes'] ?? {}) as Map).map((k, v) => MapEntry(k as String, Map<String, String>.from(v as Map)));
        pmMode = (m['pmMode'] ?? 'f') as String;
        pmDh = (m['pmDh'] ?? '') as String;
        pmSound = (m['pmSound'] ?? 'res:bell') as String;
        pmRun = m['pmRun'] == true;
        pmAuto = m['pmAuto'] == true;
        pmQuiet = m['pmQuiet'] != false;
        pmEnd = ((m['pmEnd'] ?? 0) as num).toInt();
        pmRem = ((m['pmRem'] ?? 0) as num).toInt();
        pmCyc = ((m['pmCyc'] ?? 0) as num).toInt();
        pmTask = ((m['pmTask'] ?? 0) as num).toInt();
        pmF = ((m['pmF'] ?? 25) as num).toInt();
        pmS = ((m['pmS'] ?? 5) as num).toInt();
        pmL = ((m['pmL'] ?? 15) as num).toInt();
        pmEvery = ((m['pmEvery'] ?? 4) as num).toInt();
        plan = m['plan'] == null ? null : Map<String, dynamic>.from(m['plan'] as Map);
        splitOn = m['splitOn'] == true;
        splitSlots = [for (final e in (m['splitSlots'] ?? splitSlots) as List) e as String];
        splitDone = ((m['splitDone'] ?? {}) as Map).map((k, v) => MapEntry(k as String, [for (final e in v as List) e as String]));
        tracks = [for (final e in (m['tracks'] ?? []) as List) Track.fromJson(e as Map)];
        fixedOn = [for (final e in (m['fixedOn'] ?? fixedOn) as List) e as String];
        fixedDone = ((m['fixedDone'] ?? {}) as Map).map((k, v) => MapEntry(k as String, [for (final e in v as List) e as String]));
      } catch (_) {}
    }
    if (pmRun) _startTicker();
  }

  Future<void> change() async {
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('prod', jsonEncode({
      'tasks': tasks.map((e) => e.toJson()).toList(), 'tlog': tlog, 'plog': plog, 'projects': projects,
      'wkGoals': wkGoals, 'wkNotes': wkNotes,
      'pmMode': pmMode, 'pmDh': pmDh, 'pmSound': pmSound, 'pmRun': pmRun, 'pmAuto': pmAuto, 'pmQuiet': pmQuiet, 'pmEnd': pmEnd, 'pmRem': pmRem,
      'pmCyc': pmCyc, 'pmTask': pmTask, 'pmF': pmF, 'pmS': pmS, 'pmL': pmL, 'pmEvery': pmEvery,
      'plan': plan, 'splitOn': splitOn, 'splitSlots': splitSlots, 'splitDone': splitDone,
      'tracks': tracks.map((e) => e.toJson()).toList(), 'fixedOn': fixedOn, 'fixedDone': fixedDone,
    }));
  }

  void say(String m) {
    message = m;
    notifyListeners();
  }

  // ---------- المهام ----------
  List<Task> get open => tasks.where((t) => !t.done).toList();

  int _cmp(Task a, Task b) {
    final da = a.due.isEmpty ? '9' : a.due, db = b.due.isEmpty ? '9' : b.due;
    final c = da.compareTo(db);
    if (c != 0) return c;
    if (a.pri != b.pri) return a.pri - b.pri;
    return (a.time.isEmpty ? '99' : a.time).compareTo(b.time.isEmpty ? '99' : b.time);
  }

  List<Task> sorted(Iterable<Task> l) => l.toList()..sort(_cmp);

  /// إضافة سريعة بلغة طبيعية: !1 أولوية • #مشروع • @وسم • غدا/السبت • 14:30 • ~2 بومودورو • كل يوم/كل أسبوع.
  Task parseQuick(String s) {
    var t = ' $s ';
    var pri = 4, est = 0;
    var proj = '', time = '', due = '', rep = '';
    final tags = <String>[];
    var repDays = <int>[];
    t = t.replaceFirstMapped(RegExp(r'\s!([1-4])(?=\s)'), (m) { pri = int.parse(m[1]!); return ' '; });
    t = t.replaceFirstMapped(RegExp(r'\s#(\S+)'), (m) { proj = m[1]!.replaceAll('_', ' '); return ' '; });
    t = t.replaceAllMapped(RegExp(r'\s@(\S+)'), (m) { tags.add(m[1]!); return ' '; });
    t = t.replaceFirstMapped(RegExp(r'\s~(\d+)(?=\s)'), (m) { est = int.parse(m[1]!); return ' '; });
    t = t.replaceFirstMapped(RegExp(r'\s(\d{1,2}):(\d{2})(?=\s)'), (m) { time = '${m[1]!.padLeft(2, '0')}:${m[2]}'; return ' '; });
    final now = DateTime.now();
    void setD(int n) => due = dkey(DateTime(now.year, now.month, now.day + n));
    final after = RegExp(r'\sبعد (غد|غدا|بكرة|بكره)(?=\s)'), tom = RegExp(r'\s(غدا|غداً|غدًا|بكرة|بكره)(?=\s)'), tod = RegExp(r'\sاليوم(?=\s)');
    if (after.hasMatch(t)) {
      setD(2);
      t = t.replaceFirst(after, ' ');
    } else if (tom.hasMatch(t)) {
      setD(1);
      t = t.replaceFirst(tom, ' ');
    } else if (tod.hasMatch(t)) {
      setD(0);
      t = t.replaceFirst(tod, ' ');
    } else {
      const al = ['الأحد|الاحد', 'الإثنين|الاثنين', 'الثلاثاء', 'الأربعاء|الاربعاء', 'الخميس', 'الجمعة', 'السبت'];
      for (var i = 0; i < 7; i++) {
        final r = RegExp('\\s(${al[i]})(?=\\s)');
        if (r.hasMatch(t)) {
          setD((i - jsDay(now) + 7) % 7);
          t = t.replaceFirst(r, ' ');
          break;
        }
      }
    }
    if (RegExp(r'\sكل يوم(?=\s)').hasMatch(t)) {
      rep = 'daily';
      t = t.replaceFirst(RegExp(r'\sكل يوم'), ' ');
    } else if (RegExp(r'\sكل أسبوع(?=\s)').hasMatch(t)) {
      rep = 'days';
      t = t.replaceFirst(RegExp(r'\sكل أسبوع'), ' ');
      repDays = [jsDay(due.isEmpty ? now : kdate(due))];
    } else if (RegExp(r'\sكل شهر(?=\s)').hasMatch(t)) {
      rep = 'monthly';
      t = t.replaceFirst(RegExp(r'\sكل شهر'), ' ');
    }
    if (rep.isNotEmpty && due.isEmpty) setD(0);
    return Task(title: t.replaceAll(RegExp(r'\s+'), ' ').trim(), pri: pri, proj: proj, tags: tags, est: est, time: time, due: due, rep: rep, repDays: repDays);
  }

  Future<void> quickAdd(String s, [String due = '']) async {
    final t = parseQuick(s);
    if (t.title.isEmpty) return;
    if (due.isNotEmpty && t.due.isEmpty) t.due = due;
    if (t.proj.isNotEmpty && !projects.contains(t.proj)) projects.add(t.proj);
    tasks.add(t);
    await change();
  }

  String nextDue(Task t) {
    if (t.rep == 'monthly') {
      var d = kdate(t.due.isEmpty ? todayK() : t.due);
      d = DateTime(d.year, d.month + 1, d.day);
      while (dkey(d).compareTo(todayK()) <= 0) { d = DateTime(d.year, d.month + 1, d.day); }
      return dkey(d);
    }
    var d = kdate(t.due.isNotEmpty && t.due.compareTo(todayK()) > 0 ? t.due : todayK());
    bool ok(DateTime x) => t.rep == 'daily' || (t.rep == 'weekdays' && jsDay(x) <= 4) || (t.rep == 'days' && t.repDays.contains(jsDay(x)));
    for (var i = 0; i < 8; i++) {
      d = DateTime(d.year, d.month, d.day + 1);
      if (ok(d)) return dkey(d);
    }
    return dkey(d);
  }

  /// هل يقع تكرار المهمة (غير المنجزة) في اليوم [k]؟
  bool occurs(Task t, String k) {
    if (t.done) return false;
    if (t.rep.isEmpty) return t.due == k;
    if (k.compareTo(t.due.isEmpty ? todayK() : t.due) < 0) return false;
    final d = kdate(k);
    return t.rep == 'daily' || (t.rep == 'weekdays' && jsDay(d) <= 4) || (t.rep == 'days' && t.repDays.contains(jsDay(d))) || (t.rep == 'monthly' && t.due.isNotEmpty && kdate(t.due).day == d.day);
  }

  Future<void> toggle(Task t) async {
    HapticFeedback.selectionClick();
    final ts = DateTime.now().millisecondsSinceEpoch;
    if (!t.done && t.rep.isNotEmpty) {
      tlog.add({'ts': ts, 'id': t.id, 'pri': t.pri, 'proj': t.proj});
      t.due = nextDue(t);
      for (final s in t.sub) { s.d = false; }
      say('✓ تم — القادم: ${dueLabel(t.due)}');
    } else if (!t.done) {
      t.done = true;
      t.doneTs = ts;
      tlog.add({'ts': ts, 'id': t.id, 'pri': t.pri, 'proj': t.proj});
    } else {
      tlog.removeWhere((x) => x['id'] == t.id && x['ts'] == t.doneTs);
      t.done = false;
      t.doneTs = 0;
    }
    await change();
  }

  Future<void> deleteTask(Task t) async {
    tasks.removeWhere((x) => x.id == t.id);
    if (pmTask == t.id) pmTask = 0;
    await change();
  }

  Future<void> saveTask(Task t, {required bool isNew}) async {
    if (t.rep.isNotEmpty && t.due.isEmpty) t.due = todayK();
    if (t.proj.isNotEmpty && !projects.contains(t.proj)) projects.add(t.proj);
    if (isNew) {
      tasks.add(t);
    } else {
      final i = tasks.indexWhere((x) => x.id == t.id);
      if (i >= 0) tasks[i] = t;
    }
    await change();
  }

  Future<void> moveOverdueToToday() async {
    for (final t in open) { if (t.due.isNotEmpty && t.due.compareTo(todayK()) < 0) t.due = todayK(); }
    await change();
  }

  int doneOn(String k) => tlog.where((x) => dkey(DateTime.fromMillisecondsSinceEpoch((x['ts'] as num).toInt())) == k).length;
  int pomosOn(String k) => plog.where((x) => dkey(DateTime.fromMillisecondsSinceEpoch((x['ts'] as num).toInt())) == k).length;
  int minutesOn(String k) => plog.where((x) => dkey(DateTime.fromMillisecondsSinceEpoch((x['ts'] as num).toInt())) == k).fold<int>(0, (a, x) => a + (x['min'] as num).toInt());

  int get streak {
    final days = {for (final x in tlog) dkey(DateTime.fromMillisecondsSinceEpoch((x['ts'] as num).toInt()))};
    var d = todayK();
    if (!days.contains(d)) d = addK(d, -1);
    var n = 0;
    while (days.contains(d)) { n++; d = addK(d, -1); }
    return n;
  }

  // ---------- بومودورو ----------
  int get _modeMs => (pmMode == 'f' ? pmF : pmMode == 's' ? pmS : pmL) * 60000;
  int get totalMs => _modeMs;
  int get leftMs => pmRun ? (pmEnd - DateTime.now().millisecondsSinceEpoch).clamp(0, 1 << 40).toInt() : (pmRem > 0 ? pmRem : _modeMs);
  bool get quietNow => pmQuiet && pmRun && pmMode == 'f';

  void _startTicker() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!pmRun) { _tick?.cancel(); return; }
      if (pmEnd - DateTime.now().millisecondsSinceEpoch <= 0) { finish(false); } else { notifyListeners(); }
    });
  }

  /// تنبيه نهاية الجلسة في الخلفية عبر المنبّه الأصلي (يعمل والتطبيق مقفول).
  Future<void> _syncAlarm() async {
    if (!pmRun) {
      await _native.pomoAlarm(0, null);
      return;
    }
    final focus = pmMode == 'f';
    await _native.pomoAlarm(pmEnd, jsonEncode({
      'id': 1, 'title': focus ? '🍅 انتهت جلسة التركيز' : '☕ انتهت الاستراحة', 'body': focus ? 'أحسنت! خذ استراحة' : 'هيا نركّز من جديد',
      'sound': pmSound, 'loud': false, 'vibrate': true, 'vol': 100, 'h': 0, 'm': 0,
    }));
  }

  Future<void> pmStart() async {
    pmRem = pmRem > 0 ? pmRem : _modeMs;
    pmEnd = DateTime.now().millisecondsSinceEpoch + pmRem;
    pmRun = true;
    _startTicker();
    await change();
    await _syncAlarm();
  }

  Future<void> pmPause() async {
    pmRem = (pmEnd - DateTime.now().millisecondsSinceEpoch).clamp(1000, 1 << 40).toInt();
    pmRun = false;
    await change();
    await _syncAlarm();
  }

  Future<void> pmReset() async {
    pmRun = false;
    pmRem = 0;
    await change();
    await _syncAlarm();
  }

  Future<void> pmSetMode(String m) async {
    pmMode = m;
    pmRun = false;
    pmRem = 0;
    pmDh = m == 'f' ? '' : (dhikr.pick()?.text ?? '');
    await change();
    await _syncAlarm();
  }

  Future<void> setPmSound(String spec) async {
    pmSound = spec;
    await change();
    await _syncAlarm();
  }

  Future<void> setPm({int? f, int? s, int? l, int? every, bool? auto, bool? quiet}) async {
    if (f != null) pmF = f.clamp(1, 180).toInt();
    if (s != null) pmS = s.clamp(1, 180).toInt();
    if (l != null) pmL = l.clamp(1, 180).toInt();
    if (every != null) pmEvery = every.clamp(1, 12).toInt();
    if (auto != null) pmAuto = auto;
    if (quiet != null) pmQuiet = quiet;
    if (!pmRun) pmRem = 0;
    await change();
  }

  Future<void> finish(bool skip) async {
    if (pmMode == 'f') {
      if (!skip) {
        plog.add({'ts': DateTime.now().millisecondsSinceEpoch, 'min': pmF, 'task': pmTask});
        final i = tasks.indexWhere((x) => x.id == pmTask);
        if (i >= 0) tasks[i].pos++;
        pmCyc++;
        pmMode = pmCyc % pmEvery == 0 ? 'l' : 's';
      } else {
        pmMode = 's';
      }
      pmDh = dhikr.pick()?.text ?? '';
    } else {
      pmMode = 'f';
      pmDh = '';
    }
    pmRun = false;
    pmRem = 0;
    if (!skip) {
      HapticFeedback.heavyImpact();
      say(pmMode == 'f' ? 'انتهت الاستراحة — هيا نركّز 🍅' : 'أحسنت! خذ استراحة ☕');
    }
    if (pmAuto && !skip) {
      await pmStart();
    } else {
      await change();
      await _syncAlarm();
    }
  }

  // ---------- خطط الورد ----------
  Map<String, dynamic>? planStat() {
    final p = plan;
    if (p == null) return null;
    final t = todayK();
    final el = kdate(t).difference(kdate(p['start'] as String)).inDays.clamp(0, 100000).toInt();
    var before = 0, tot = 0;
    wirdVm.wDays.forEach((k, v) {
      if (k.compareTo(p['start'] as String) >= 0) {
        tot += v;
        if (k.compareTo(t) < 0) before += v;
      }
    });
    final days = (p['days'] as num).toInt(), g = (p['g'] as num).toInt();
    final exp = (el * g).clamp(0, 604).toInt(), left = (days - el).clamp(1, 100000).toInt();
    return {'el': el, 'before': before, 'tot': tot, 'exp': exp, 'diff': before - exp, 'need': ((604 - before).clamp(0, 604) / left).ceil(), 'left': left, 'end': addK(p['start'] as String, days), 'done': tot >= 604};
  }

  Future<void> planSet(int n) async {
    n = n.clamp(1, 1000).toInt();
    final g = (604 / n).ceil().clamp(1, 604).toInt();
    plan = {'days': n, 'start': todayK(), 'startPos': wirdVm.wPos, 'g': g};
    await wirdVm.wSetGoal(g);
    await change();
  }

  Future<void> planCancel() async {
    plan = null;
    await change();
  }

  /// توزيع الورد اليومي على الصلوات المختارة: [(id, عدد الصفحات)].
  List<(String, int)> portions() {
    final sl = splitSlots.where((x) => prayerSlots.any((s) => s.$1 == x)).toList();
    final g = wirdVm.wGoal;
    final n = (sl.length < g ? sl.length : g).clamp(1, 6).toInt();
    final base = g ~/ n, rem = g % n;
    return [for (var i = 0; i < n && i < sl.length; i++) (sl[i], base + (i < rem ? 1 : 0))];
  }

  Future<void> splitToggle(String id, int pages) async {
    final a = splitDone.putIfAbsent(todayK(), () => []);
    if (a.contains(id)) {
      a.remove(id);
      await wirdVm.wAdd(-pages);
    } else {
      a.add(id);
      await wirdVm.wAdd(pages);
    }
    await change();
  }

  Future<void> splitSlot(String id) async {
    splitSlots.contains(id) ? splitSlots.remove(id) : splitSlots.add(id);
    if (splitSlots.isEmpty) splitSlots.add('fajr');
    await change();
  }

  Future<void> addTrack(String kind, String name, int fromSurah, int toSurah, double goal) async {
    final from = Pages.pageOf(fromSurah, 1);
    final to = toSurah < 114 ? Pages.pageOf(toSurah + 1, 1) - 1 : 604;
    tracks.add(Track(id: DateTime.now().millisecondsSinceEpoch, kind: kind, name: name.isEmpty ? (kind == 'hifz' ? 'حفظ' : 'مراجعة') : name, from: from, to: to < from ? from : to, goal: goal));
    await change();
  }

  Future<void> trackStep(Track k, int dir) async {
    final t = todayK();
    if (dir > 0) {
      final before = k.pos;
      k.pos += k.goal;
      if (k.pos > k.to + 1) {
        if (k.kind == 'review') {
          k.cyc++;
          k.pos = k.from + (k.pos - (k.to + 1));
        } else {
          k.pos = (k.to + 1).toDouble();
        }
      }
      final gained = k.kind == 'hifz' ? ((k.to + 1) - before).clamp(0.0, k.goal).toDouble() : k.goal;
      k.days[t] = (k.days[t] ?? 0) + gained;
    } else {
      if ((k.days[t] ?? 0) <= 0) return;
      k.pos = (k.pos - k.goal).clamp(k.from.toDouble(), 1e9).toDouble();
      k.days[t] = ((k.days[t] ?? 0) - k.goal).clamp(0, 1e9).toDouble();
    }
    HapticFeedback.selectionClick();
    await change();
  }

  Future<void> deleteTrack(Track k) async {
    tracks.removeWhere((x) => x.id == k.id);
    await change();
  }

  String trackRange(Track k) {
    final a = (k.pos + 1e-9).floor();
    if (a > k.to) return 'اكتملت 🎉';
    final b = ((k.pos + k.goal - 1e-9).ceil() - 1).clamp(a, k.to).toInt();
    return '${a == b ? 'صفحة $a' : 'من صفحة $a إلى $b'} • ${Pages.startLabel(a)}';
  }

  Future<void> fixedToggle(String id) async {
    final a = fixedDone.putIfAbsent(todayK(), () => []);
    a.contains(id) ? a.remove(id) : a.add(id);
    HapticFeedback.selectionClick();
    await change();
  }

  Future<void> fixedSet(String id) async {
    fixedOn.contains(id) ? fixedOn.remove(id) : fixedOn.add(id);
    await change();
  }

  int fixedStreak(String id, List<int>? days) {
    var d = DateTime.now(), n = 0;
    for (var i = 0; i < 400; i++) {
      final ok = days == null || days.contains(jsDay(d));
      if (ok) {
        if ((fixedDone[dkey(d)] ?? const []).contains(id)) { n++; } else if (i > 0) { break; }
      }
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }
}

