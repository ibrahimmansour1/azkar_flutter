import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:azkar/core/platform/platform_features.dart';
import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/features/muhasaba/data/muhasaba_db.dart';
import 'package:azkar/features/time/domain/time_models.dart';

/// تتبّع وقت الاستخدام + قواعد الحجب + التقارير. كل شيء محلي، ولا شيء يخرج من الجهاز.
class TimeService extends ChangeNotifier {
  final MuhasabaDb db;
  final PlatformFeatures platform;
  TimeService(this.db, this.platform);

  TimeSettings settings = const TimeSettings();
  List<BlockRule> rules = [];
  List<LimitRule> limits = [];
  List<AppUsage> today = [];
  List<BlockEventRow> events = [];
  List<Map<String, dynamic>> apps = []; // التطبيقات القابلة للتشغيل: pkg,label,cat,exempt
  Map<String, dynamic> info = const {'a11yAvailable': false, 'a11yEnabled': false, 'overlay': false, 'usage': false, 'battery': false};
  bool loaded = false;

  bool get usageGranted => info['usage'] == true;
  bool get overlayGranted => info['overlay'] == true;
  /// «استثناء 5 دقايق» مرة في اليوم: هل استُخدمت اليوم؟
  bool get snoozeUsed => info['snoozeUsed'] == true;
  bool get a11yAvailable => info['a11yAvailable'] == true;
  bool get a11yEnabled => info['a11yEnabled'] == true;

  /// الحجب الفعلي ممكن؟ يلزم إذن الوصول للاستخدام + (عرض فوق التطبيقات أو إمكانية الوصول).
  bool get blockingReady => usageGranted && (overlayGranted || a11yEnabled);

  Future<void> init() async {
    settings = await db.kvJson('time_settings', (d) => TimeSettings.fromJson(Map<String, dynamic>.from(d as Map))) ?? const TimeSettings();
    rules = await db.kvJson('block_rules', (d) => [for (final e in d as List) BlockRule.fromJson(Map<String, dynamic>.from(e as Map))]) ?? [];
    limits = await db.kvJson('limit_rules', (d) => [for (final e in d as List) LimitRule.fromJson(Map<String, dynamic>.from(e as Map))]) ?? [];
    loaded = true;
    await refresh();
  }

  /// يقرأ الأذونات والاستخدام الحالي ويسحب أحداث الحجب. يُستدعى عند الرجوع من الإعدادات أيضًا (تحقق تلقائي).
  Future<void> refresh() async {
    info = await platform.guardInfo();
    if (usageGranted && settings.tracking) {
      today = parseUsage(await platform.usageToday());
    } else {
      today = const [];
    }
    await syncEvents();
    events = await db.events(limit: 30);
    notifyListeners();
  }

  Future<void> loadApps() async {
    try {
      apps = [for (final e in jsonDecode(await platform.launchableApps()) as List) Map<String, dynamic>.from(e as Map)]
        ..sort((a, b) => '${a['label']}'.compareTo('${b['label']}'));
    } catch (_) {
      apps = [];
    }
    notifyListeners();
  }

  // ---------------- الحفظ + الدفع للنواة ----------------
  Future<void> _save() async {
    await db.setKvJson('time_settings', settings.toJson());
    await db.setKvJson('block_rules', [for (final r in rules) r.toJson()]);
    await db.setKvJson('limit_rules', [for (final l in limits) l.toJson()]);
    await pushGuard();
    notifyListeners();
  }

  /// يدمج الحد الكلي وحد السوشيال الافتراضيين مع حدود المستخدم، ثم يدفع كل شيء للنواة.
  Future<void> pushGuard() async {
    final all = <LimitRule>[
      if (settings.tracking) LimitRule('lim_total', 'وقت الشاشة', 'all', settings.dailyLimitMin),
      if (settings.tracking) LimitRule('lim_social', 'السوشيال', 'cat:social', settings.socialLimitMin),
      ...limits,
    ];
    await platform.pushGuard(guardJson(settings, rules, all));
  }

  Future<void> updateSettings(TimeSettings s) async {
    settings = s;
    await _save();
  }

  Future<void> setTracking(bool on) async {
    settings = settings.copyWith(tracking: on);
    await _save();
    await refresh();
  }

  Future<void> upsertRule(BlockRule r) async {
    final i = rules.indexWhere((x) => x.id == r.id);
    rules = [...rules];
    if (i >= 0) {
      rules[i] = r;
    } else {
      rules.add(r);
    }
    await _save();
  }

  Future<void> removeRule(String id) async {
    rules = [for (final r in rules) if (r.id != id) r];
    await _save();
  }

  Future<void> toggleRule(String id, bool on) async {
    rules = [for (final r in rules) r.id == id ? r.copyWith(on: on) : r];
    await _save();
  }

  Future<void> upsertLimit(LimitRule l) async {
    limits = [for (final x in limits) if (x.id != l.id) x, l];
    await _save();
  }

  Future<void> removeLimit(String id) async {
    limits = [for (final l in limits) if (l.id != id) l];
    await _save();
  }

  /// «أوقف الحجب» من الشاشة الرئيسية للموديول: قابل للإيقاف دايمًا.
  Future<void> setBlocking(bool on) async {
    settings = settings.copyWith(blocking: on, pauseUntil: on ? 0 : settings.pauseUntil);
    await _save();
  }

  /// حجب مؤقت لفئات (مثلًا «اقفل حاجة دلوقتي» أو عقوبة اخترتها): ينتهي لوحده.
  Future<void> startTimedBlock(List<String> cats, int minutes, {String name = 'حجب مؤقت'}) async {
    final until = DateTime.now().add(Duration(minutes: minutes)).millisecondsSinceEpoch;
    final id = 'timed_${DateTime.now().millisecondsSinceEpoch}';
    rules = [
      for (final r in rules) if (!(r.kind == RuleKind.timed && r.until < DateTime.now().millisecondsSinceEpoch)) r,
      for (final c in cats) BlockRule(id: '${id}_$c', name: '$name · ${kCatNames[c] ?? c}', target: 'cat:$c', kind: RuleKind.timed, until: until),
    ];
    settings = settings.copyWith(blocking: true);
    await _save();
  }

  /// «يوم راحة من الحجب» (مكافأة): الحجب يقف حتى آخر اليوم.
  Future<void> pauseForToday() async {
    final n = DateTime.now();
    final end = DateTime(n.year, n.month, n.day + 1).millisecondsSinceEpoch;
    settings = settings.copyWith(pauseUntil: end);
    await _save();
  }

  /// يسحب أحداث الحجب من النواة؛ لو المستخدم أوقف الحجب من شاشة الحجب نعكسه هنا.
  Future<void> syncEvents() async {
    try {
      final raw = jsonDecode(await platform.guardEvents()) as List;
      final rows = [
        for (final e in raw) BlockEventRow((e['ts'] as num).toInt(), '${e['event']}', '${e['pkg']}', '${e['rule']}'),
      ];
      if (rows.isEmpty) return;
      await db.addEvents(rows);
      if (rows.any((r) => r.event == 'disabled') && settings.blocking) {
        settings = settings.copyWith(blocking: false);
        await db.setKvJson('time_settings', settings.toJson());
      }
    } catch (_) {}
  }

  // ---------------- الاستخدام والتقارير ----------------
  int get todayTotalMs => totalMs(today);
  int get todaySocialMs => today.where((a) => a.cat == 'social').fold(0, (s, a) => s + a.ms);

  static (int, int) dayRange(DateTime d) => (DateTime(d.year, d.month, d.day).millisecondsSinceEpoch, DateTime(d.year, d.month, d.day + 1).millisecondsSinceEpoch);

  /// يسجّل الأيام الماضية (آخر 14) التي لم تُسجَّل بعد، مرة واحدة لكل يوم. يرجع عدد الأيام المضافة.
  Future<int> recordPastDays({DateTime? now}) async {
    if (!usageGranted || !settings.tracking) return 0;
    final n = now ?? DateTime.now();
    var added = 0;
    for (var i = 1; i <= 14; i++) {
      final d = DateTime(n.year, n.month, n.day - i);
      final k = dkey(d);
      if (await db.hasUsage(k)) continue;
      final (a, b) = dayRange(d);
      final list = parseUsage(await platform.usageRange(a, b));
      // نظام أندرويد يحتفظ ببيانات الأحداث لأيام قليلة؛ يوم بلا أي بيانات لا نسجّله (قد يكون فات)
      if (list.isEmpty && i > 7) continue;
      await db.putUsage(k, [for (final u in list) UsageRow(k, u.pkg, u.label, u.cat, u.ms, u.opens)]);
      added++;
    }
    return added;
  }

  /// إجمالي الوقت لكل يوم من [from] لـ[to] (شاملة) من الأيام المسجّلة.
  Future<Map<String, int>> dailyTotals(DateTime from, DateTime to) async {
    final rows = await db.usageRange(dkey(from), dkey(to));
    final m = <String, int>{};
    for (final r in rows) {
      m[r.date] = (m[r.date] ?? 0) + r.ms;
    }
    return m;
  }

  Future<WeekSummary> weekSummary({DateTime? now}) async {
    final n = now ?? DateTime.now();
    final end = DateTime(n.year, n.month, n.day);
    final thisFrom = DateTime(end.year, end.month, end.day - 6);
    final totals = await dailyTotals(DateTime(end.year, end.month, end.day - 13), end);
    // اليوم الحالي من القراءة الحية
    totals[dkey(end)] = todayTotalMs;
    final cur = [for (var i = 0; i < 7; i++) totals[dkey(DateTime(thisFrom.year, thisFrom.month, thisFrom.day + i))] ?? 0];
    final prev = [for (var i = 7; i < 14; i++) if (totals.containsKey(dkey(DateTime(end.year, end.month, end.day - i)))) totals[dkey(DateTime(end.year, end.month, end.day - i))]!];
    final prevAvg = prev.isEmpty ? 0 : prev.fold(0, (a, b) => a + b) ~/ prev.length;
    return WeekSummary(cur, prevAvg);
  }

  Future<List<AppUsage>> weekTop({DateTime? now}) async {
    final n = now ?? DateTime.now();
    final end = DateTime(n.year, n.month, n.day);
    final rows = await db.usageRange(dkey(DateTime(end.year, end.month, end.day - 6)), dkey(end));
    final m = <String, AppUsage>{};
    for (final r in rows) {
      final c = m[r.pkg];
      m[r.pkg] = AppUsage(r.pkg, r.label, r.cat, (c?.ms ?? 0) + r.ms, (c?.opens ?? 0) + r.opens);
    }
    for (final u in today) {
      final c = m[u.pkg];
      m[u.pkg] = AppUsage(u.pkg, u.label, u.cat, (c?.ms ?? 0) + u.ms, (c?.opens ?? 0) + u.opens);
    }
    return topApps(m.values.toList());
  }

  // ---------------- بند «تقليل الموبايل» ----------------
  /// قيمة البند (0..1) ليوم [d] من البيانات الحقيقية، أو null لو التتبّع مقفول/لا بيانات (فيرجع يدوي).
  Future<double?> lessPhoneValue(DateTime d) async {
    if (!settings.tracking || !usageGranted) return null;
    final k = dkey(d);
    final isToday = k == dkey(DateTime.now());
    List<AppUsage> list;
    if (isToday) {
      list = today;
    } else {
      final rows = await db.usageRange(k, k);
      if (rows.isEmpty && !await db.hasUsage(k)) return null;
      list = [for (final r in rows) AppUsage(r.pkg, r.label, r.cat, r.ms, r.opens)];
    }
    final total = totalMs(list);
    final social = list.where((a) => a.cat == 'social').fold(0, (s, a) => s + a.ms);
    var quiet = 0;
    if (settings.quietOn && isToday) {
      quiet = await _quietUseMs(d);
    }
    final f1 = lessPhoneFraction(usedMs: total, limitMin: settings.dailyLimitMin, quietUseMs: quiet, quietOn: settings.quietOn);
    final f2 = lessPhoneFraction(usedMs: social, limitMin: settings.socialLimitMin);
    return f1 < f2 ? f1 : f2;
  }

  Future<int> _quietUseMs(DateTime d) async {
    // الفترة الممنوعة التي بدأت مساء أمس وانتهت صباح اليوم، + مساء اليوم لو بدأت
    final start = DateTime(d.year, d.month, d.day);
    int sum = 0;
    Future<void> add(DateTime a, DateTime b) async {
      final e = DateTime.now();
      final to = b.isAfter(e) ? e : b;
      if (!to.isAfter(a)) return;
      sum += totalMs(parseUsage(await platform.usageRange(a.millisecondsSinceEpoch, to.millisecondsSinceEpoch)));
    }

    DateTime at(DateTime day, int min) => DateTime(day.year, day.month, day.day, min ~/ 60, min % 60);
    final qf = settings.quietFrom, qt = settings.quietTo;
    if (qf > qt) {
      await add(start, at(start, qt));
      await add(at(start, qf), DateTime(d.year, d.month, d.day + 1));
    } else {
      await add(at(start, qf), at(start, qt));
    }
    return sum;
  }

  /// نقاط الهدوء (ملحق §14.3): يوم كامل تحت الحد +2، وأسبوع كامل +20. تُمنح مرة واحدة لكل يوم/أسبوع.
  Future<int> awardCalm({DateTime? now}) async {
    if (!settings.tracking) return 0;
    final n = now ?? DateTime.now();
    var gained = 0;
    final totals = await dailyTotals(DateTime(n.year, n.month, n.day - 14), DateTime(n.year, n.month, n.day - 1));
    final lim = settings.dailyLimitMin * 60000;
    for (final e in totals.entries) {
      if (e.value <= lim && await db.addPoints('calm:${e.key}', 2, 'يوم هادي مع الموبايل')) gained += 2;
    }
    for (var i = 1; i <= 8; i++) {
      final end = DateTime(n.year, n.month, n.day - i);
      final keys = [for (var j = 0; j < 7; j++) dkey(DateTime(end.year, end.month, end.day - j))];
      if (keys.every((k) => totals.containsKey(k) && totals[k]! <= lim) && await db.addPoints('calmweek:${keys.first}', 20, 'أسبوع هادي مع الموبايل')) gained += 20;
    }
    return gained;
  }
}
