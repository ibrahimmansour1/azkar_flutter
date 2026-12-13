import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/features/muhasaba/data/auto_signals.dart';
import 'package:azkar/features/muhasaba/data/muhasaba_db.dart';
import 'package:azkar/features/muhasaba/domain/draft.dart';
import 'package:azkar/features/muhasaba/domain/library.dart';
import 'package:azkar/features/muhasaba/domain/models.dart';
import 'package:azkar/features/muhasaba/domain/presets.dart';
import 'package:azkar/features/muhasaba/domain/rewards.dart';
import 'package:azkar/features/muhasaba/domain/scoring.dart';
import 'package:azkar/features/muhasaba/domain/streak.dart';
import 'package:azkar/features/time/data/time_service.dart';

/// حالة «محاسبتي»: النسخ، يوم اليوم، السلسلة، النقاط، المكافآت والعقوبات.
class MuhasabaViewModel extends ChangeNotifier {
  final MuhasabaDb db;
  final AutoSignals signals;
  final TimeService? time;
  final DateTime Function() clock;
  MuhasabaViewModel(this.db, {this.signals = const NoSignals(), this.time, DateTime Function()? clock}) : clock = clock ?? DateTime.now;

  bool ready = false;
  List<ItemSetVersion> versions = [];
  List<ItemSpec> customs = [];
  DayRecord? today;
  Map<String, DayRecord> days = {}; // آخر 60 يوم (للسلسلة والتقارير)
  int streak = 0;
  int balance = 0;
  List<Consequence> consequences = [...kDefaultConsequences];
  List<PendingConsequence> pending = [];
  int threshold = 60;
  bool penaltiesOn = false;
  bool rewardsOn = true;
  bool onboarded = false;
  bool reminderOn = true;
  int reminderMin = 21 * 60;
  String lastMessage = '';
  /// يُستدعى لما تتغير إعدادات التذكير اليومي أو يكتمل أول تشغيل (لإعادة جدولة الإشعار).
  Future<void> Function()? onReminderChanged;
  Map<String, double> autoValues = {};

  String get todayKey => dkey(clock());
  DateTime get now => clock();

  // ---------------- التحميل ----------------
  Future<void> load() async {
    versions = await db.versions();
    customs = [for (final j in await db.customItems()) _customFromJson(j)];
    final s = await db.kvJson('settings', (d) => Map<String, dynamic>.from(d as Map)) ?? {};
    threshold = (s['threshold'] as num?)?.toInt() ?? 60;
    penaltiesOn = s['penalties'] == true;
    rewardsOn = s['rewards'] != false;
    onboarded = s['onboarded'] == true || versions.isNotEmpty;
    reminderOn = s['reminder'] != false;
    reminderMin = (s['reminderMin'] as num?)?.toInt() ?? 21 * 60;
    consequences = await db.kvJson('consequences', (d) => [for (final e in d as List) Consequence.fromJson(Map<String, dynamic>.from(e as Map))]) ?? [...kDefaultConsequences];
    pending = await db.kvJson('pending_cons', (d) => [for (final e in d as List) PendingConsequence.fromJson(Map<String, dynamic>.from(e as Map))]) ?? [];
    ready = true;
    await refresh();
  }

  Future<void> _saveSettings() => db.setKvJson('settings', {
        'threshold': threshold, 'penalties': penaltiesOn, 'rewards': rewardsOn, 'onboarded': onboarded,
        'reminder': reminderOn, 'reminderMin': reminderMin,
      });

  /// يعيد بناء اليوم والسلسلة والنقاط. يُستدعى بعد أي تغيير وعند العودة للتطبيق.
  Future<void> refresh() async {
    if (!ready) return;
    await _autoCloseOld();
    today = await ensureDay(now);
    if (today != null) await _applyAuto(now);
    final from = DateTime(now.year, now.month, now.day - 59);
    days = await db.daysBetween(dkey(from), todayKey);
    if (today != null) days[todayKey] = today!;
    streak = muhasabaStreak(days, DateTime(now.year, now.month, now.day));
    balance = await db.balance();
    notifyListeners();
  }

  // ---------------- النسخ (versioning) ----------------
  /// النسخة السارية في تاريخ [d]: آخر نسخة تبدأ في أو قبله.
  ItemSetVersion? versionFor(DateTime d) {
    final k = dkey(d);
    ItemSetVersion? best;
    for (final v in versions) {
      if (v.effectiveFrom.compareTo(k) <= 0) best = v;
    }
    return best;
  }

  ItemSetVersion? get current => versionFor(now);

  /// يومٌ بلا سجل يأخذ بصمة النسخة السارية فيه ويُحفظ. الأيام المحفوظة لا تتغير أبدًا بعدها.
  Future<DayRecord?> ensureDay(DateTime d) async {
    final k = dkey(d);
    final ex = await db.day(k);
    if (ex != null) return ex;
    final v = versionFor(d);
    if (v == null) return null;
    final r = DayRecord(date: k, versionId: v.id, items: v.items);
    await db.putDay(r);
    return r;
  }

  Future<void> _autoCloseOld() async {
    final from = DateTime(now.year, now.month, now.day - 14);
    final old = await db.daysBetween(dkey(from), dkey(DateTime(now.year, now.month, now.day - 1)));
    for (final r in old.values) {
      if (r.reviewed || r.accounted) continue;
      await _applyAuto(kdate(r.date), only: r);
      final cur = (await db.day(r.date)) ?? r;
      final closed = closeDay(cur, threshold: threshold, reviewed: false);
      await db.putDay(closed.copyWith(accounted: closed.score != null));
      await _award(closed, penalize: false);
    }
  }

  // ---------------- القيم التلقائية ----------------
  Future<void> _applyAuto(DateTime d, {DayRecord? only}) async {
    final rec = only ?? (dkey(d) == todayKey ? today : await db.day(dkey(d)));
    if (rec == null) return;
    final sig = await signals.forDate(d);
    if (dkey(d) == todayKey) autoValues = sig;
    var entries = {...rec.entries};
    var changed = false;
    for (final it in rec.items) {
      if (it.isUpgrade) continue;
      final v = sig[it.id];
      if (v == null) continue;
      final e = entries[it.id];
      if (it.verify == Verify.auto || (it.verify == Verify.autoConfirm && e == null)) {
        final nv = it.type == ItemType.selfRating ? v : v;
        if (e == null || e.v != nv) {
          entries[it.id] = (e ?? const Entry()).copyWith(v: nv);
          changed = true;
        }
      } else if (it.id == 'less_phone' && e == null) {
        entries[it.id] = Entry(v: v);
        changed = true;
      }
    }
    if (changed) {
      final nr = rec.copyWith(entries: entries);
      await db.putDay(nr);
      if (only == null && dkey(d) == todayKey) today = nr;
    }
  }

  /// هل هذا البند يُسجَّل تلقائيًا الآن (فلا يُعدَّل يدويًا)؟
  bool isAutoNow(VItem it) {
    if (it.verify == Verify.auto) return autoValues.containsKey(it.id) || it.id == 'evening_review';
    if (it.id == 'less_phone') return autoValues.containsKey('less_phone');
    return false;
  }

  /// شارة التحقق: تلقائي / يدوي.
  String verifyBadge(VItem it) {
    if (it.id == 'less_phone') return autoValues.containsKey('less_phone') ? 'تلقائي' : 'يدوي';
    return switch (it.verify) { Verify.auto => 'تلقائي', Verify.autoConfirm => 'تلقائي + تأكيد', Verify.manual => 'يدوي' };
  }

  // ---------------- التسجيل ----------------
  int? get liveScore => today == null ? null : scoreDay(today!);

  Entry? entryOf(String id) => today?.entries[id];

  Future<void> setEntry(String id, Entry e) async {
    final t = today;
    if (t == null) return;
    today = t.copyWith(entries: {...t.entries, id: e});
    await db.putDay(today!);
    days[todayKey] = today!;
    notifyListeners();
  }

  Future<void> excuseItem(String id, bool on) async => setEntry(id, (entryOf(id) ?? const Entry()).copyWith(excused: on));

  Future<void> setDayExcused(bool on) async {
    final t = today;
    if (t == null) return;
    today = t.copyWith(excusedDay: on);
    await db.putDay(today!);
    await refresh();
  }

  Future<void> setNote(String note) async {
    final t = today;
    if (t == null) return;
    today = t.copyWith(note: note);
    await db.putDay(today!);
    notifyListeners();
  }

  // ---------------- المراجعة المسائية / إغلاق اليوم ----------------
  /// يغلق اليوم: يحدد الدرجة والالتزام، يمنح النقاط، ويقترح عقوبة اختيارية. يرجع الرسالة الهادئة.
  Future<String> closeToday() async {
    final t = today;
    if (t == null) return '';
    var entries = {...t.entries};
    if (t.items.any((i) => i.id == 'evening_review')) entries['evening_review'] = const Entry(v: 1);
    final closed = closeDay(t.copyWith(entries: entries), threshold: threshold);
    today = closed;
    await db.putDay(closed);
    await _award(closed, penalize: true);
    lastMessage = dayMessage(closed.score, excused: closed.excusedDay);
    await refresh();
    return lastMessage;
  }

  Future<void> _award(DayRecord r, {required bool penalize}) async {
    if (rewardsOn) {
      final pts = pointsForDay(r.score, threshold: threshold);
      if (pts > 0) await db.addPoints('day:${r.date}', pts, 'يوم ${r.date}');
      // مكافأة السلسلة: تُحسب على السلسلة حتى هذا اليوم
      final upto = await db.daysBetween(dkey(kdate(r.date).subtract(const Duration(days: 60))), r.date);
      upto[r.date] = r;
      final n = muhasabaStreak(upto, kdate(r.date));
      final b = streakBonus(n);
      if (b > 0) await db.addPoints('streak:$n:${r.date}', b, 'سلسلة $n يوم');
    }
    if (penalize && !r.excusedDay) {
      final had = r.entries.values.any((e) => e.v > 0 || e.excused);
      if (shouldPenalize(enabled: penaltiesOn, score: r.score, hadEntries: had) && !pending.any((p) => p.id == r.date)) {
        final c = pickPenalty(consequences, kdate(r.date).difference(DateTime(2020)).inDays);
        if (c != null) {
          pending = [...pending, PendingConsequence(id: r.date, date: r.date, consId: c.id, title: c.title)];
          await db.setKvJson('pending_cons', [for (final p in pending) p.toJson()]);
        }
      }
    }
  }

  // ---------------- العقوبات والمكافآت ----------------
  List<PendingConsequence> get openPending => [for (final p in pending) if (p.status == PendingStatus.pending) p];

  Future<void> resolvePending(String id, PendingStatus s) async {
    pending = [for (final p in pending) p.id == id ? p.withStatus(s) : p];
    await db.setKvJson('pending_cons', [for (final p in pending) p.toJson()]);
    final p = pending.firstWhere((x) => x.id == id);
    if (s == PendingStatus.done) {
      final c = consequences.where((x) => x.id == p.consId).firstOrNull;
      if (c != null && c.action == ConsAction.blockCats) await time?.startTimedBlock(c.cats, c.minutes, name: 'اخترته بنفسك');
    }
    notifyListeners();
  }

  /// يستبدل مكافأة بنقاط. يرجع null لو نجح، أو رسالة هادئة لو النقاط لا تكفي.
  Future<String?> claimReward(String consId) async {
    final c = consequences.firstWhere((x) => x.id == consId);
    if (balance < c.cost) return 'محتاج ${c.cost - balance} نقطة كمان. الأيام الجاية بتجمعها.';
    await db.addPoints('claim:${c.id}:${DateTime.now().microsecondsSinceEpoch}', -c.cost, 'مكافأة: ${c.title}');
    if (c.action == ConsAction.unblockDay) await time?.pauseForToday();
    balance = await db.balance();
    notifyListeners();
    return null;
  }

  Future<void> saveConsequences(List<Consequence> l) async {
    consequences = l;
    await db.setKvJson('consequences', [for (final c in l) c.toJson()]);
    notifyListeners();
  }

  Future<void> setPenalties(bool on) async {
    penaltiesOn = on;
    await _saveSettings();
    notifyListeners();
  }

  Future<void> setRewards(bool on) async {
    rewardsOn = on;
    await _saveSettings();
    notifyListeners();
  }

  Future<void> setThreshold(int v) async {
    threshold = v.clamp(30, 95);
    await _saveSettings();
    notifyListeners();
  }

  Future<void> setReminder(bool on, int min) async {
    reminderOn = on;
    reminderMin = min;
    await _saveSettings();
    notifyListeners();
    await onReminderChanged?.call();
  }

  // ---------------- التخصيص ----------------
  List<ItemSpec> get libraryAll => [...Library.all, ...customs];

  Draft draftFromCurrent() {
    final v = current;
    return v == null ? Draft.fromPreset(presetByKey(kDefaultPreset)!) : Draft.fromVersion(v);
  }

  /// يحفظ المسودة كنسخة جديدة. يسري من بكرة، إلا لو [fromToday] واليوم بلا أي تسجيل.
  Future<ItemSetVersion> saveDraft(Draft d, {bool fromToday = false, String note = ''}) async {
    final n = now;
    final eff = (fromToday && canApplyToday) ? dkey(n) : dkey(DateTime(n.year, n.month, n.day + 1));
    final v = d.toVersion(id: 'v${DateTime.now().microsecondsSinceEpoch}', effectiveFrom: eff, createdAt: n.millisecondsSinceEpoch, note: note);
    await db.putVersion(v);
    versions = await db.versions();
    if (eff == todayKey) await db.deleteDay(todayKey); // اليوم بلا تسجيل: يُعاد بناؤه بالنسخة الجديدة
    final first = !onboarded;
    onboarded = true;
    await _saveSettings();
    await refresh();
    if (first) await onReminderChanged?.call();
    return v;
  }

  /// هل يمكن عرض خيار «يسري من النهارده»؟ فقط لو اليوم بلا أي تسجيل.
  bool get canApplyToday => today == null || today!.entries.isEmpty && !today!.reviewed;

  /// أول تشغيل: باقة + بنود (تسري من اليوم لأنه لا يوجد سجل).
  Future<void> finishOnboarding(Draft d, {required bool penalties}) async {
    penaltiesOn = penalties;
    await saveDraft(d, fromToday: true, note: 'أول تشغيل');
  }

  /// يعيد نسخة قديمة كنسخة جديدة تسري من بكرة.
  Future<void> restoreVersion(String id) async {
    final v = versions.firstWhere((e) => e.id == id);
    await saveDraft(Draft.fromVersion(v), note: 'استرجاع نسخة ${v.effectiveFrom}');
  }

  /// «إرجاع الافتراضي»: نسخة المتوسط من بكرة، والسجل لا يتأثر. النسخة الحالية تبقى في «تاريخ بنودي».
  Future<void> resetToDefault() => saveDraft(Draft.fromPreset(presetByKey(kDefaultPreset)!), note: 'إرجاع الافتراضي');

  /// «مسح كل حاجة»: يمسح السجل كمان. منفصل تمامًا ويحتاج تأكيدًا كتابيًا من الواجهة.
  Future<void> wipeEverything() async {
    await db.wipeAll();
    versions = [];
    customs = [];
    today = null;
    days = {};
    streak = 0;
    balance = 0;
    pending = [];
    consequences = [...kDefaultConsequences];
    onboarded = false;
    penaltiesOn = false;
    autoValues = {};
    notifyListeners();
    await onReminderChanged?.call();
  }

  /// بند مخصص يُحفظ في المكتبة ويُعاد استخدامه.
  Future<ItemSpec> addCustom({required String name, String desc = '', Group group = Group.custom, ItemType type = ItemType.yesNo, int weight = 3, int target = 1, List<int>? weekdays}) async {
    final id = 'c_${DateTime.now().microsecondsSinceEpoch}';
    final s = ItemSpec(id: id, group: group, name: name.trim(), desc: desc.trim(), weight: weight.clamp(1, 10), verify: Verify.manual, type: type, target: target, custom: true, weekdays: weekdays);
    await db.putCustom(id, _customToJson(s));
    customs = [...customs, s];
    notifyListeners();
    return s;
  }

  Map<String, dynamic> _customToJson(ItemSpec s) => {
        'id': s.id, 'group': s.group.name, 'name': s.name, 'desc': s.desc, 'weight': s.weight, 'type': s.type.name, 'target': s.target, 'weekdays': s.weekdays,
      };

  ItemSpec _customFromJson(Map<String, dynamic> j) => ItemSpec(
        id: j['id'] as String,
        group: Group.values.firstWhere((g) => g.name == j['group'], orElse: () => Group.custom),
        name: j['name'] as String,
        desc: j['desc'] as String? ?? '',
        weight: (j['weight'] as num?)?.toInt() ?? 3,
        verify: Verify.manual,
        type: ItemType.values.firstWhere((t) => t.name == j['type'], orElse: () => ItemType.yesNo),
        target: (j['target'] as num?)?.toInt() ?? 1,
        custom: true,
        weekdays: (j['weekdays'] as List?)?.map((e) => (e as num).toInt()).toList(),
      );

  // ---------------- تقارير ----------------
  /// يوم أُعدّلت فيه البنود ضمن آخر 7 أيام (لسطر «عدّلت بنودك يوم …»).
  String? get recentEditNote {
    final from = dkey(DateTime(now.year, now.month, now.day - 6));
    final edits = versions.where((v) => v.effectiveFrom.compareTo(from) > 0 && v.effectiveFrom.compareTo(todayKey) <= 0 && v.note != 'أول تشغيل');
    if (edits.isEmpty) return null;
    final d = kdate(edits.last.effectiveFrom);
    return 'عدّلت بنودك يوم ${dayNames[jsDay(d)]}';
  }

  /// متوسط الدرجات لآخر [n] أيام محسوبة.
  double? average(int n) {
    final s = <int>[];
    for (var i = 0; i < n; i++) {
      final r = days[dkey(DateTime(now.year, now.month, now.day - i))];
      final sc = r?.reviewed == true || r?.accounted == true ? r?.score : (i == 0 ? null : r?.score);
      if (sc != null) s.add(sc);
    }
    return s.isEmpty ? null : s.reduce((a, b) => a + b) / s.length;
  }

  /// «3 أسابيع متتالية تحت 40»: نقترح تقليل البنود لا زيادة الاجتهاد.
  bool get suggestFewerItems {
    for (var w = 0; w < 3; w++) {
      final scores = <int>[];
      for (var i = 0; i < 7; i++) {
        final r = days[dkey(DateTime(now.year, now.month, now.day - (w * 7 + i)))];
        if (r?.score != null) scores.add(r!.score!);
      }
      if (scores.length < 4) return false;
      if (scores.reduce((a, b) => a + b) / scores.length >= 40) return false;
    }
    return true;
  }

  /// تصدير JSON (بيانات الاستخدام تدخل فقط لو طُلبت صراحة).
  Future<String> exportJson({bool includeUsage = false}) async {
    final all = await db.daysBetween('2000-01-01', '2999-12-31');
    return jsonEncode({
      'versions': [for (final v in versions) v.toJson()],
      'days': [for (final d in all.values) d.toJson()],
      'points': balance,
      if (includeUsage) 'usage': [for (final r in await db.usageRange('2000-01-01', '2999-12-31')) {'d': r.date, 'p': r.pkg, 'ms': r.ms}],
    });
  }
}
