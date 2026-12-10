import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite/sqflite.dart';
import 'package:azkar/features/habit_breaker/data/habit_db.dart';
import 'package:azkar/features/habit_breaker/data/habit_models.dart';
import 'package:azkar/features/habit_breaker/domain/habit_config.dart';
import 'package:azkar/features/habit_breaker/domain/habit_engine.dart';

String dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime parseDay(String s) { final p = s.split('-'); return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2])); }
String weekStartOf(DateTime d) => dayKey(DateTime(d.year, d.month, d.day).subtract(Duration(days: d.weekday - 1)));
final _rnd = Random.secure();
String _uid() => '${DateTime.now().microsecondsSinceEpoch}-${_rnd.nextInt(1 << 31)}';

class WeeklyReport {
  final int planId;
  final String weekStart;
  final Map<String, dynamic> payload;
  int? readAt;
  WeeklyReport(this.planId, this.weekStart, this.payload, this.readAt);
}

class WeeklyMission {
  final int planId, idx;
  final String weekStart;
  bool postponed, light, done;
  WeeklyMission(this.planId, this.weekStart, this.idx, {this.postponed = false, this.light = false, this.done = false});
}

/// حالة القسم في الذاكرة مع كتابة فورية داخل معاملات إلى habits.db. المؤشرات تُعاد من السجلات الأصلية.
class HabitStore extends ChangeNotifier {
  late HabitSeed seed;
  Database? _d;
  bool loaded = false, unlocked = false;
  final _sec = const FlutterSecureStorage();
  final settingsMap = <String, String>{};
  final plans = <Plan>[];
  final logs = <int, Map<String, DailyLog>>{};
  final relapses = <RelapseRec>[];
  final triggers = <TriggerEvent>[];
  final tongue = <(int, int, String)>[]; // planId, at, kind(win|slip)
  final panic = <(int, int, String)>[]; // planId, at, outcome
  final adhkar = <String, int>{};
  final tasks = <String, (String, bool)>{};
  final seen = <String>{}, pendingMs = <String>{};
  final smart = <SmartWindow>[];
  final reports = <WeeklyReport>[];
  final missions = <String, WeeklyMission>{};
  final sessions = <ResistanceSession>[];
  final altLogs = <ReplacementLog>[];
  final favorites = <String>{}; // planId|altKey
  final xp = <String, XpTx>{};
  final earned = <String, int>{}; // achievement id -> at
  final unshown = <String>{};
  final safety = <int, SafetyPlan>{};
  final ifThen = <IfThenPlan>[];
  final journal = <JournalEntry>[];
  final letters = <LetterRec>[];
  final baselines = <int, Baseline>{};
  final reviews = <String>{}; // planId|weekStart

  // ---------------- التحميل ----------------
  Future<void> load() async {
    if (loaded) return;
    seed = await HabitSeed.load();
    final d = _d = await HabitDb.open();
    if ((await d.query('habits')).isEmpty) {
      final now = DateTime.now().millisecondsSinceEpoch;
      await d.transaction((t) async { for (final h in seed.habits) { await t.insert('habits', {'id': h.id, 'name_ar': h.nameAr, 'family': h.family.name, 'sort_order': h.sortOrder, 'created_at': now}); } });
    }
    for (final r in await d.query('settings')) { settingsMap[r['key'] as String] = r['value'] as String; }
    plans..clear()..addAll((await d.query('plans')).map(Plan.fromMap));
    logs.clear();
    for (final r in await d.query('daily_logs')) {
      final pid = r['plan_id'] as int;
      (logs[pid] ??= {})[r['day'] as String] = DailyLog(pid, r['day'] as String, DayStatusX.parse(r['status'] as String), urge: r['urge_level'] as int?, note: r['note'] as String?, reason: r['near_miss_reason'] as String?);
    }
    relapses..clear()..addAll((await d.query('relapses')).map((r) => RelapseRec(r['id'] as int, r['plan_id'] as int, r['at'] as int, trigger: r['trigger_category'] as String?, feeling: r['feeling_before'] as String?, what: r['what_happened'] as String?, next: r['next_step'] as String?)));
    triggers..clear()..addAll((await d.query('trigger_events')).map((r) => TriggerEvent(r['plan_id'] as int, r['at'] as int, place: r['place'] as String?, state: r['state'] as String?, severity: r['severity'] as int, note: r['note'] as String?)));
    tongue..clear()..addAll((await d.query('tongue_events')).map((r) => (r['plan_id'] as int, r['at'] as int, r['kind'] as String)));
    panic..clear()..addAll((await d.query('panic_events')).map((r) => (r['plan_id'] as int, r['at'] as int, r['outcome'] as String)));
    adhkar.clear();
    for (final r in await d.query('adhkar_log')) { adhkar['${r['plan_id']}|${r['dhikr_id']}|${r['day']}'] = r['count'] as int; }
    tasks.clear();
    for (final r in await d.query('daily_tasks')) { tasks['${r['plan_id']}|${r['day']}'] = (r['task'] as String, (r['done'] as int) == 1); }
    final ms = await d.query('milestones_seen');
    seen..clear()..addAll(ms.map((r) => '${r['plan_id']}:${r['milestone']}'));
    pendingMs..clear()..addAll(ms.where((r) => r['seen_at'] == 0).map((r) => '${r['plan_id']}:${r['milestone']}'));
    smart..clear()..addAll((await d.query('smart_windows')).map((r) => SmartWindow(r['id'] as int, r['plan_id'] as int, r['weekday'] as int, r['start_minute'] as int, r['end_minute'] as int, (r['active'] as int) == 1)));
    reports..clear()..addAll((await d.query('weekly_reports')).map((r) => WeeklyReport(r['plan_id'] as int, r['week_start'] as String, Map<String, dynamic>.from(jsonDecode(r['payload'] as String)), r['read_at'] as int?)));
    missions.clear();
    for (final r in await d.query('weekly_missions')) { missions['${r['plan_id']}|${r['week_start']}'] = WeeklyMission(r['plan_id'] as int, r['week_start'] as String, r['idx'] as int, postponed: (r['postponed'] as int) == 1, light: (r['light'] as int) == 1, done: (r['done'] as int) == 1); }
    sessions..clear()..addAll((await d.query('resistance_sessions')).map((r) => ResistanceSession(r['id'] as String, r['plan_id'] as int, r['started_at'] as int, reason: r['reason'] as String?, altKey: r['alt_key'] as String?, outcome: r['outcome'] as String?, timerEndAt: r['timer_end_at'] as int?, finishedAt: r['finished_at'] as int?)));
    altLogs..clear()..addAll((await d.query('replacement_logs')).map((r) => ReplacementLog(r['id'] as String, r['plan_id'] as int, r['alt_key'] as String, r['day'] as String, r['at'] as int, helped: r['helped'] == null ? null : (r['helped'] as int) == 1)));
    favorites..clear()..addAll((await d.query('favorite_alts')).map((r) => '${r['plan_id']}|${r['alt_key']}'));
    xp..clear();
    for (final r in await d.query('xp_transactions')) { xp[r['tx_key'] as String] = XpTx(r['tx_key'] as String, r['plan_id'] as int, r['amount'] as int, r['kind'] as String, r['at'] as int); }
    earned..clear(); unshown.clear();
    for (final r in await d.query('achievements')) { earned[r['id'] as String] = r['earned_at'] as int; if ((r['shown'] as int) == 0) unshown.add(r['id'] as String); }
    safety.clear();
    for (final r in await d.query('personal_plans')) {
      final pid = r['plan_id'] as int;
      safety[pid] = SafetyPlan(planId: pid, reasons: List<String>.from(jsonDecode(r['reasons'] as String)), alts: List<String>.from(jsonDecode(r['alts'] as String)), trigger: r['trigger'] as String, safePlace: r['safe_place'] as String, trustedName: r['trusted_name'] as String, trustedPhone: r['trusted_phone'] as String, phrase: r['phrase'] as String, dhikrId: r['dhikr_id'] as String);
    }
    ifThen..clear()..addAll((await d.query('if_then_plans')).map((r) => IfThenPlan(r['id'] as int, r['plan_id'] as int, r['situation'] as String, r['response'] as String)));
    journal..clear()..addAll((await d.query('journal_entries', orderBy: 'at DESC')).map((r) => JournalEntry(r['id'] as int, r['plan_id'] as int, r['at'] as int, r['kind'] as String, r['text'] as String)));
    letters..clear()..addAll((await d.query('letters')).map((r) => LetterRec(r['id'] as int, r['plan_id'] as int, r['created_at'] as int, r['text'] as String, r['rule'] as String, openedAt: r['opened_at'] as int?)));
    baselines..clear();
    for (final r in await d.query('habit_baselines')) { baselines[r['plan_id'] as int] = Baseline(r['plan_id'] as int, (r['per_day'] as num).toDouble(), (r['pack_price'] as num).toDouble(), (r['pack_size'] as num).toDouble()); }
    reviews..clear()..addAll((await d.query('weekly_reviews')).map((r) => '${r['plan_id']}|${r['week_start']}'));
    loaded = true;
    notifyListeners();
  }

  // ---------------- الإعدادات ----------------
  String? setting(String k) => settingsMap[k];
  bool flag(String k, [bool def = false]) => settingsMap[k] == null ? def : settingsMap[k] == '1';
  Future<void> put(String k, String v) async {
    settingsMap[k] = v;
    await _d!.insert('settings', {'key': k, 'value': v}, conflictAlgorithm: ConflictAlgorithm.replace);
    notifyListeners();
  }
  Future<void> putFlag(String k, bool v) => put(k, v ? '1' : '0');
  bool get onboarded => flag('onboarded');
  bool get lockEnabled => flag('lock_enabled');
  bool get biometricOn => flag('biometric_enabled');
  bool get hideText => flag('hide_notification_text');
  bool get hideNames => flag('hide_habit_names');
  bool get notifOn => flag('notifications_enabled', true);
  bool get reduceMotion => flag('reduce_motion');
  bool get haptics => flag('haptics_on', true);
  int minuteOf(String k, int def) { final v = settingsMap[k]; if (v == null) return def; final p = v.split(':'); return int.parse(p[0]) * 60 + int.parse(p[1]); }
  Future<void> putMinute(String k, int m) => put(k, '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}');
  SectionSettings get sectionSettings => SectionSettings(notificationsEnabled: notifOn, hideNotificationText: hideText, morningMinute: minuteOf('morning_time', 390), eveningMinute: minuteOf('evening_time', 1290), weeklyReviewDay: int.tryParse(settingsMap['weekly_review_day'] ?? '') ?? 5);

  // ---------------- القفل (الرقم محفوظ مجزّأ في التخزين الآمن) ----------------
  String _hash(String pin, String salt) => stableHash('hb:$salt:$pin').toRadixString(16) + stableHash('$pin:$salt:hb').toRadixString(16);
  Future<bool> hasPin() async => (await _sec.read(key: 'hb_pin_hash')) != null;
  Future<void> setPin(String pin) async {
    final salt = _uid();
    await _sec.write(key: 'hb_pin_salt', value: salt);
    await _sec.write(key: 'hb_pin_hash', value: _hash(pin, salt));
    await putFlag('lock_enabled', true);
    unlocked = true; notifyListeners();
  }
  Future<bool> checkPin(String pin) async {
    final salt = await _sec.read(key: 'hb_pin_salt') ?? '';
    final ok = (await _sec.read(key: 'hb_pin_hash')) == _hash(pin, salt);
    if (ok) { unlocked = true; notifyListeners(); }
    return ok;
  }
  Future<void> removePin() async { await _sec.delete(key: 'hb_pin_hash'); await _sec.delete(key: 'hb_pin_salt'); await putFlag('lock_enabled', false); await putFlag('biometric_enabled', false); }
  void markUnlocked() { unlocked = true; notifyListeners(); }
  void relock() { if (lockEnabled && unlocked) { unlocked = false; notifyListeners(); } }
  int? _leftAt;
  void onBackground() { _leftAt = DateTime.now().millisecondsSinceEpoch; }
  /// يُقفل القسم إن غاب المستخدم عنه 30 ثانية فأكثر.
  void onForeground() { if (_leftAt != null && DateTime.now().millisecondsSinceEpoch - _leftAt! >= 30000) relock(); _leftAt = null; }

  // ---------------- الخطط ----------------
  List<Plan> get activePlans => plans.where((p) => p.active).toList();
  List<Plan> get archivedPlans => plans.where((p) => p.archivedAt != null).toList();
  List<Plan> get graduatedPlans => plans.where((p) => p.graduatedAt != null && p.archivedAt == null).toList();
  Plan planById(int id) => plans.firstWhere((p) => p.id == id);
  Habit habitOf(Plan p) => seed.byId(p.habitId);
  String nameOf(Plan p) => hideNames ? 'رحلتي ${plans.indexOf(p) + 1}' : habitOf(p).nameAr;
  bool hasHabit(String id) => plans.any((p) => p.habitId == id && p.active);
  bool ruled(String id) => flag('ruled_$id');
  Future<void> acceptRuling(String id) => putFlag('ruled_$id', true);

  Future<List<Plan>> startPlans(List<String> ids) async {
    final out = <Plan>[];
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final id in ids) {
      if (hasHabit(id) || activePlans.length + out.length >= 3) continue;
      final pid = await _d!.insert('plans', {'habit_id': id, 'started_at': now, 'stage': 1, 'stage_started_at': now});
      final p = Plan(id: pid, habitId: id, startedAt: now, stageStartedAt: now);
      plans.add(p); out.add(p);
      await _award(p.id, 'start:$pid', 0, 'start');
      await checkAchievements();
    }
    notifyListeners();
    return out;
  }

  List<int>? dangerOf(int planId) { final v = settingsMap['danger_$planId']; if (v == null) return null; final x = v.split(','); return [int.parse(x[0]), int.parse(x[1])]; }
  Future<void> setDanger(int planId, int start, int end) => put('danger_$planId', '$start,$end');
  Future<void> setProfile(int planId, String key, String v) => put('prof:$planId:$key', v);
  String? profile(int planId, String key) => settingsMap['prof:$planId:$key'];

  // ---------------- التسجيل اليومي ----------------
  DailyLog? logOn(int planId, String day) => logs[planId]?[day];
  DailyLog? today(int planId) => logOn(planId, dayKey(DateTime.now()));
  Iterable<DailyLog> logsOf(int planId) => (logs[planId] ?? {}).values;
  Streaks streaks(int planId) => computeStreaks(logsOf(planId));

  /// تسجيل يوم واحد: سجل واحد لكل (خطة، يوم). يمنع التكرار ويمنح XP مرة واحدة فقط لكل حدث.
  Future<DailyLog?> setDay(int planId, DayStatus s, {int? urge, String? note, String? reason, String? day}) async {
    final k = day ?? dayKey(DateTime.now());
    final prev = logOn(planId, k);
    final l = DailyLog(planId, k, s, urge: urge ?? prev?.urge, note: note ?? prev?.note, reason: reason ?? prev?.reason);
    await _d!.transaction((t) async {
      await t.insert('daily_logs', {'plan_id': planId, 'day': k, 'status': s.code, 'urge_level': l.urge, 'note': l.note, 'near_miss_reason': l.reason, 'created_at': DateTime.now().millisecondsSinceEpoch}, conflictAlgorithm: ConflictAlgorithm.replace);
    });
    (logs[planId] ??= {})[k] = l;
    await _recompute(planId);
    if (s.isCleanDay) {
      await _award(planId, 'daily:$planId:$k', XpConfig.dailyLog, 'daily_log');
      await _award(planId, 'clean:$planId:$k', XpConfig.cleanDay, 'clean_day');
      final lastSlip = relapses.where((r) => r.planId == planId).fold<RelapseRec?>(null, (a, r) => a == null || r.at > a.at ? r : a);
      if (lastSlip != null && DateTime.fromMillisecondsSinceEpoch(lastSlip.at).isBefore(parseDay(k).add(const Duration(days: 1))) && dayKey(DateTime.fromMillisecondsSinceEpoch(lastSlip.at)) != k) {
        await _award(planId, 'resume:${lastSlip.id}', XpConfig.resume, 'resume');
        await _markAch('fresh_start');
      }
    }
    await _afterChange(planId);
    return prev;
  }

  Future<void> restoreDay(int planId, DailyLog? prev, {String? day}) async {
    final k = day ?? dayKey(DateTime.now());
    if (prev == null) { logs[planId]?.remove(k); await _d!.delete('daily_logs', where: 'plan_id=? AND day=?', whereArgs: [planId, k]); await _recompute(planId); notifyListeners(); }
    else { await setDay(planId, prev.status, urge: prev.urge, note: prev.note, reason: prev.reason, day: k); }
  }

  Future<void> setReason(int planId, String reason) async { final l = today(planId); if (l != null) await setDay(planId, l.status, reason: reason); }

  Future<void> _recompute(int planId) async {
    final s = streaks(planId);
    await _d!.update('plans', {'total_clean_days': s.total, 'current_streak': s.current, 'best_streak': s.best}, where: 'id=?', whereArgs: [planId]);
  }

  // ---------------- المراحل ----------------
  int relapsesInStage(Plan p) => relapses.where((r) => r.planId == p.id && r.at >= p.stageStartedAt).length;
  int relapses30(Plan p) => relapses.where((r) => r.planId == p.id && r.at >= DateTime.now().subtract(const Duration(days: 30)).millisecondsSinceEpoch).length;
  int elapsedDays(Plan p) => DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(p.stageStartedAt)).inDays;
  bool canAdv(Plan p) => p.active && canAdvance(stage: p.stage, stageStartedAt: DateTime.fromMillisecondsSinceEpoch(p.stageStartedAt), now: DateTime.now(), relapsesInStage: relapsesInStage(p), relapsesLast30Days: relapses30(p));
  bool canGrad(Plan p) => p.stage == 3 && canAdv(p);

  Future<void> advance(Plan p) async {
    if (!canAdv(p) || p.stage >= 3) return;
    await _award(p.id, 'stage:${p.id}:${p.stage}', XpConfig.stageDone[p.stage]!, 'stage');
    await _markAch('stage${p.stage}');
    p.stage += 1; p.stageStartedAt = DateTime.now().millisecondsSinceEpoch;
    await _d!.update('plans', {'stage': p.stage, 'stage_started_at': p.stageStartedAt}, where: 'id=?', whereArgs: [p.id]);
    await _afterChange(p.id);
  }

  Future<void> graduate(Plan p) async {
    if (!canGrad(p)) return;
    await _award(p.id, 'stage:${p.id}:3', XpConfig.stageDone[3]!, 'stage');
    await _markAch('stage3');
    p.graduatedAt = DateTime.now().millisecondsSinceEpoch;
    await _d!.update('plans', {'graduated_at': p.graduatedAt}, where: 'id=?', whereArgs: [p.id]);
    await _afterChange(p.id);
  }

  Future<void> archive(Plan p) async { p.archivedAt = DateTime.now().millisecondsSinceEpoch; await _d!.update('plans', {'archived_at': p.archivedAt}, where: 'id=?', whereArgs: [p.id]); notifyListeners(); }
  /// استئناف رحلة مؤرشفة أو متخرجة بدعم جديد: تعود المرحلة الأولى والرصيد والسجل محفوظان.
  Future<void> resumePlan(Plan p) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    p..archivedAt = null..graduatedAt = null..stage = 1..stageStartedAt = now;
    await _d!.update('plans', {'archived_at': null, 'graduated_at': null, 'stage': 1, 'stage_started_at': now}, where: 'id=?', whereArgs: [p.id]);
    await _markAch('resume');
    notifyListeners();
  }

  Future<void> resetHabit(Plan p) async {
    final id = p.id, now = DateTime.now().millisecondsSinceEpoch;
    await _d!.transaction((t) async {
      for (final tb in ['daily_logs', 'relapses', 'adhkar_log', 'tongue_events', 'panic_events', 'trigger_events', 'daily_tasks', 'weekly_reports', 'milestones_seen', 'smart_windows', 'weekly_missions', 'resistance_sessions', 'replacement_logs', 'favorite_alts', 'if_then_plans', 'journal_entries', 'letters', 'weekly_reviews']) { await t.delete(tb, where: 'plan_id=?', whereArgs: [id]); }
      await t.update('plans', {'stage': 1, 'stage_started_at': now, 'graduated_at': null, 'total_clean_days': 0, 'current_streak': 0, 'best_streak': 0}, where: 'id=?', whereArgs: [id]);
    });
    logs.remove(id); relapses.removeWhere((r) => r.planId == id); triggers.removeWhere((r) => r.planId == id); tongue.removeWhere((r) => r.$1 == id); panic.removeWhere((r) => r.$1 == id);
    adhkar.removeWhere((k, _) => k.startsWith('$id|')); tasks.removeWhere((k, _) => k.startsWith('$id|')); seen.removeWhere((k) => k.startsWith('$id:')); pendingMs.removeWhere((k) => k.startsWith('$id:'));
    smart.removeWhere((s) => s.planId == id); reports.removeWhere((r) => r.planId == id); missions.removeWhere((k, _) => k.startsWith('$id|')); sessions.removeWhere((s) => s.planId == id);
    altLogs.removeWhere((a) => a.planId == id); favorites.removeWhere((k) => k.startsWith('$id|')); ifThen.removeWhere((x) => x.planId == id); journal.removeWhere((x) => x.planId == id); letters.removeWhere((x) => x.planId == id); reviews.removeWhere((k) => k.startsWith('$id|'));
    p..stage = 1..stageStartedAt = now..graduatedAt = null;
    notifyListeners();
  }

  /// التعثر: لا يمس الرصيد الكلي. الثالث في المرحلة يعيد المرحلة الحالية فقط. لا خصم ولا نقاط لتسجيله.
  Future<String?> recordRelapse(Plan p, {String? trigger, String? feeling, String? what, String? next}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = await _d!.insert('relapses', {'plan_id': p.id, 'at': now, 'trigger_category': trigger, 'feeling_before': feeling, 'what_happened': what, 'next_step': next});
    relapses.add(RelapseRec(id, p.id, now, trigger: trigger, feeling: feeling, what: what, next: next));
    await setDay(p.id, DayStatus.relapse);
    String? msg;
    if (relapsesInStage(p) >= 3) {
      p.stageStartedAt = now + 1;
      await _d!.update('plans', {'stage_started_at': p.stageStartedAt}, where: 'id=?', whereArgs: [p.id]);
      msg = 'المرحلة بتبدأ من أولها تاني، والرصيد الكلي زي ما هو. ده مش رجوع للصفر، ده تثبيت.';
    }
    notifyListeners();
    return msg;
  }
  Future<void> updateRelapse(int id, {String? trigger, String? feeling, String? next}) async {
    await _d!.update('relapses', {if (trigger != null) 'trigger_category': trigger, if (feeling != null) 'feeling_before': feeling, if (next != null) 'next_step': next}, where: 'id=?', whereArgs: [id]);
    final i = relapses.indexWhere((r) => r.id == id);
    if (i >= 0) { final r = relapses[i]; relapses[i] = RelapseRec(r.id, r.planId, r.at, trigger: trigger ?? r.trigger, feeling: feeling ?? r.feeling, what: r.what, next: next ?? r.next); }
    notifyListeners();
  }
  Future<void> completeReturnPlan(Plan p) async { await _markAch('return_plan'); await checkAchievements(); notifyListeners(); }

  // ---------------- غرفة المقاومة ----------------
  ResistanceSession? get openSession { for (final s in sessions.reversed) { if (s.open) return s; } return null; }
  ResistanceSession? sessionById(String id) { for (final s in sessions) { if (s.id == id) return s; } return null; }

  Future<ResistanceSession> startSession(Plan p) async {
    final ex = sessions.where((s) => s.planId == p.id && s.open && DateTime.now().millisecondsSinceEpoch - s.startedAt < 6 * 3600 * 1000);
    if (ex.isNotEmpty) return ex.last;
    final s = ResistanceSession(_uid(), p.id, DateTime.now().millisecondsSinceEpoch);
    sessions.add(s);
    await _d!.insert('resistance_sessions', {'id': s.id, 'plan_id': p.id, 'started_at': s.startedAt});
    await _d!.insert('panic_events', {'plan_id': p.id, 'at': s.startedAt, 'outcome': 'unknown', 'extended': 0});
    panic.add((p.id, s.startedAt, 'unknown'));
    notifyListeners();
    return s;
  }
  Future<void> updateSession(ResistanceSession s, {String? reason, String? altKey, int? timerEnd}) async {
    if (reason != null) s.reason = reason;
    if (altKey != null) s.altKey = altKey;
    if (timerEnd != null) s.timerEndAt = timerEnd;
    await _d!.update('resistance_sessions', {'reason': s.reason, 'alt_key': s.altKey, 'timer_end_at': s.timerEndAt}, where: 'id=?', whereArgs: [s.id]);
    notifyListeners();
  }
  /// نتيجة المقاومة يحددها المستخدم. XP يُمنح مرة واحدة لكل جلسة، ولا يُمنح لمجرد انتهاء المؤقت.
  Future<void> finishSession(ResistanceSession s, String outcome) async {
    if (!s.open) return;
    s..outcome = outcome..finishedAt = DateTime.now().millisecondsSinceEpoch;
    await _d!.update('resistance_sessions', {'outcome': outcome, 'finished_at': s.finishedAt}, where: 'id=?', whereArgs: [s.id]);
    final oc = (outcome == 'gone' || outcome == 'weaker') ? 'win' : (outcome == 'slip' ? 'relapse' : 'unknown');
    await _d!.update('panic_events', {'outcome': oc}, where: 'plan_id=? AND at=?', whereArgs: [s.planId, s.startedAt]);
    final i = panic.indexWhere((e) => e.$1 == s.planId && e.$2 == s.startedAt);
    if (i >= 0) panic[i] = (s.planId, s.startedAt, oc);
    if (s.confirmedWin) {
      await _award(s.planId, 'res:${s.id}', XpConfig.resistance, 'resistance');
      if (s.altKey != null) await logAlt(planById(s.planId), s.altKey!, award: true);
      if (!seen.contains('${s.planId}:urge')) await markMilestone(s.planId, 'urge', pending: true);
    }
    await _afterChange(s.planId);
  }
  int winsOf(int planId) => sessions.where((s) => s.planId == planId && s.confirmedWin).length + tongue.where((e) => e.$1 == planId && e.$3 == 'win').length + checkinWins(planId);
  int checkinWins(int planId) => logsOf(planId).where((l) => l.status == DayStatus.nearMiss).length;
  int panicToday(int planId) { final a = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day).millisecondsSinceEpoch; return panic.where((e) => e.$1 == planId && e.$2 >= a).length; }

  // ---------------- البدائل ----------------
  String altKeyFor(String habitId, int i) => '$habitId#$i';
  bool isFav(int planId, String key) => favorites.contains('$planId|$key');
  Future<void> toggleFav(int planId, String key) async {
    final k = '$planId|$key';
    if (favorites.remove(k)) { await _d!.delete('favorite_alts', where: 'plan_id=? AND alt_key=?', whereArgs: [planId, key]); }
    else { favorites.add(k); await _d!.insert('favorite_alts', {'plan_id': planId, 'alt_key': key}, conflictAlgorithm: ConflictAlgorithm.ignore); }
    notifyListeners();
  }
  Future<void> logAlt(Plan p, String key, {bool award = true}) async {
    final day = dayKey(DateTime.now()), id = 'alt:${p.id}:$day:$key';
    if (altLogs.any((a) => a.id == id)) return;
    final l = ReplacementLog(id, p.id, key, day, DateTime.now().millisecondsSinceEpoch);
    altLogs.add(l);
    await _d!.insert('replacement_logs', {'id': id, 'plan_id': p.id, 'alt_key': key, 'day': day, 'at': l.at}, conflictAlgorithm: ConflictAlgorithm.ignore);
    if (award) await _award(p.id, id, XpConfig.replacement, 'replacement');
    await _afterChange(p.id);
  }
  Future<void> rateAlt(String logId, bool helped) async {
    final l = altLogs.where((a) => a.id == logId).firstOrNull;
    if (l == null) return;
    l.helped = helped;
    await _d!.update('replacement_logs', {'helped': helped ? 1 : 0}, where: 'id=?', whereArgs: [logId]);
    notifyListeners();
  }
  Map<int, double> helpRate(Plan p) {
    final h = habitOf(p);
    final out = <int, double>{};
    for (var i = 0; i < h.replacements.length; i++) {
      final ls = altLogs.where((a) => a.planId == p.id && a.altKey == altKeyFor(h.id, i) && a.helped != null).toList();
      if (ls.isNotEmpty) out[i] = ls.where((a) => a.helped == true).length / ls.length;
    }
    return out;
  }
  Set<int> favIdx(Plan p) { final h = habitOf(p); return {for (var i = 0; i < h.replacements.length; i++) if (isFav(p.id, altKeyFor(h.id, i))) i}; }
  List<int> ranked(Plan p, {String? reason}) => rankReplacements(habitOf(p), reason: reason, hour: DateTime.now().hour, favorites: favIdx(p), helpRate: helpRate(p));
  int distinctAltsTried(int planId) => altLogs.where((a) => a.planId == planId).map((a) => a.altKey).toSet().length;

  // ---------------- أذكار / لسان / مُحرِّضات ----------------
  int dhikrCount(int pid, String did, String day) => adhkar['$pid|$did|$day'] ?? 0;
  Future<void> tapDhikr(int pid, Dhikr d) async {
    final day = dayKey(DateTime.now()), k = '$pid|${d.id}|$day', c = ((adhkar[k] ?? 0) + 1).clamp(0, d.target < 1 ? 1 : d.target);
    adhkar[k] = c;
    await _d!.insert('adhkar_log', {'plan_id': pid, 'dhikr_id': d.id, 'day': day, 'count': c}, conflictAlgorithm: ConflictAlgorithm.replace);
    notifyListeners();
  }

  int tongueOn(int pid, DateTime day, String kind) { final a = DateTime(day.year, day.month, day.day).millisecondsSinceEpoch, b = a + 86400000; return tongue.where((e) => e.$1 == pid && e.$3 == kind && e.$2 >= a && e.$2 < b).length; }
  Future<void> addTongue(Plan p, String kind) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    tongue.add((p.id, now, kind));
    await _d!.insert('tongue_events', {'plan_id': p.id, 'habit_id': p.habitId, 'at': now, 'kind': kind});
    if (kind == 'win' && tongueOn(p.id, DateTime.now(), 'win') <= 3) await _award(p.id, 'tongue:${p.id}:$now', XpConfig.resistance, 'resistance');
    await _afterChange(p.id);
  }
  Future<void> removeTongue(Plan p, String kind) async {
    final s = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day).millisecondsSinceEpoch;
    for (var i = tongue.length - 1; i >= 0; i--) {
      if (tongue[i].$1 == p.id && tongue[i].$3 == kind && tongue[i].$2 >= s) {
        final at = tongue[i].$2; tongue.removeAt(i);
        await _d!.delete('tongue_events', where: 'id = (SELECT id FROM tongue_events WHERE plan_id=? AND at=? AND kind=? LIMIT 1)', whereArgs: [p.id, at, kind]);
        break;
      }
    }
    notifyListeners();
  }

  List<TriggerEvent> triggersOf(int pid) => triggers.where((t) => t.planId == pid).toList();
  Future<void> addTrigger(Plan p, {String? place, String? state, int severity = 1, String? note}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    triggers.add(TriggerEvent(p.id, now, place: place, state: state, severity: severity, note: note));
    await _d!.insert('trigger_events', {'plan_id': p.id, 'at': now, 'place': place, 'state': state, 'severity': severity, 'note': note});
    await _afterChange(p.id);
  }
  List<SmartWindow> smartOf(int pid) => smart.where((s) => s.planId == pid).toList();
  Future<void> acceptSmart(int pid, TriggerWindow w) async {
    final id = await _d!.insert('smart_windows', {'plan_id': pid, 'weekday': w.weekday, 'start_minute': w.startMinute, 'end_minute': w.endMinute, 'accepted_at': DateTime.now().millisecondsSinceEpoch, 'active': 1});
    smart.add(SmartWindow(id, pid, w.weekday, w.startMinute, w.endMinute, true));
    await _markAch('trigger_found');
    notifyListeners();
  }
  Future<void> removeSmart(int id) async { smart.removeWhere((s) => s.id == id); await _d!.delete('smart_windows', where: 'id=?', whereArgs: [id]); notifyListeners(); }
  Future<void> declineSmart(int pid) => put('smart_declined_$pid', '${triggersOf(pid).length}');
  bool smartDeclined(int pid) => settingsMap['smart_declined_$pid'] == '${triggersOf(pid).length}';

  /// كل أحداث المحفزات للتحليل: السجل اليدوي + أسباب التعثر + أسباب جلسات المقاومة.
  List<int> urgeTimes(int pid) => [...triggersOf(pid).map((t) => t.at), ...relapses.where((r) => r.planId == pid).map((r) => r.at), ...sessions.where((s) => s.planId == pid).map((s) => s.startedAt)];
  List<String?> triggerLabels(int pid) => [...triggersOf(pid).expand((t) => [t.place, t.state]), ...relapses.where((r) => r.planId == pid).expand((r) => [r.trigger, r.feeling]), ...sessions.where((s) => s.planId == pid).map((s) => s.reason)];

  // ---------------- المهام ----------------
  (String, bool)? taskOn(int pid, String day) => tasks['$pid|$day'];
  /// مهمة اليوم تُختار حتميًا من مهام المرحلة الحالية. لا نقاط مكررة.
  String dailyTaskText(Plan p) {
    final h = habitOf(p), st = h.stages[p.stage - 1].missions;
    return st[pickDailyIndex('${h.id}-${p.stage}', DateTime.now(), st.length)];
  }
  Future<void> setTask(int pid, String day, String task, {required bool done}) async {
    final wasDone = tasks['$pid|$day']?.$2 ?? false;
    tasks['$pid|$day'] = (task, done);
    await _d!.insert('daily_tasks', {'plan_id': pid, 'day': day, 'task': task, 'done': done ? 1 : 0}, conflictAlgorithm: ConflictAlgorithm.replace);
    if (done && !wasDone) await _award(pid, 'task:$pid:$day', XpConfig.dailyMission, 'task');
    await _afterChange(pid);
  }
  WeeklyMission missionFor(Plan p) {
    final ws = weekStartOf(DateTime.now()), k = '${p.id}|$ws';
    final ex = missions[k];
    if (ex != null) return ex;
    final h = habitOf(p);
    final list = h.weeklyMissions.isNotEmpty ? h.weeklyMissions : h.stages[p.stage - 1].missions;
    final wk = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(p.startedAt)).inDays ~/ 7;
    final m = missions[k] = WeeklyMission(p.id, ws, wk % list.length);
    saveMission(m, notify: false);
    return m;
  }
  String missionText(Plan p, WeeklyMission m) {
    final h = habitOf(p);
    final list = h.weeklyMissions.isNotEmpty ? h.weeklyMissions : h.stages[p.stage - 1].missions;
    return list[m.idx % list.length];
  }
  Future<void> saveMission(WeeklyMission m, {bool notify = true}) async {
    await _d!.insert('weekly_missions', {'plan_id': m.planId, 'week_start': m.weekStart, 'idx': m.idx, 'postponed': m.postponed ? 1 : 0, 'light': m.light ? 1 : 0, 'done': m.done ? 1 : 0}, conflictAlgorithm: ConflictAlgorithm.replace);
    if (m.done) await _award(m.planId, 'wmission:${m.planId}:${m.weekStart}', XpConfig.weeklyMission, 'weekly_mission');
    if (notify) await _afterChange(m.planId);
  }

  // ---------------- المعالم ----------------
  Future<void> markMilestone(int pid, String m, {bool pending = false}) async {
    final k = '$pid:$m';
    if (seen.contains(k)) return;
    seen.add(k);
    if (pending) pendingMs.add(k);
    await _d!.insert('milestones_seen', {'plan_id': pid, 'milestone': m, 'seen_at': pending ? 0 : DateTime.now().millisecondsSinceEpoch}, conflictAlgorithm: ConflictAlgorithm.ignore);
  }
  Future<void> ackMilestone(int pid, String m) async {
    pendingMs.remove('$pid:$m');
    await _d!.update('milestones_seen', {'seen_at': DateTime.now().millisecondsSinceEpoch}, where: 'plan_id=? AND milestone=?', whereArgs: [pid, m]);
    notifyListeners();
  }
  List<(Plan, String)> get pendingNow {
    final out = <(Plan, String)>[];
    for (final k in pendingMs) {
      final i = k.indexOf(':');
      final p = plans.where((x) => x.id == int.parse(k.substring(0, i))).firstOrNull;
      if (p != null && p.active) out.add((p, k.substring(i + 1)));
    }
    return out;
  }

  // ---------------- التقرير الأسبوعي (نسخة ثابتة) ----------------
  WeeklyReport reportFor(Plan p) {
    final ws = weekStartOf(DateTime.now());
    final ex = reports.where((r) => r.planId == p.id && r.weekStart == ws).firstOrNull;
    if (ex != null) return ex;
    final now = DateTime.now();
    int c = 0, n = 0, rl = 0, tn = 0, tp = 0, wins = 0, winsPrev = 0;
    final from = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6)).millisecondsSinceEpoch;
    final prevFrom = from - 7 * 86400000;
    for (var i = 0; i < 7; i++) {
      final d = now.subtract(Duration(days: i)), l = logOn(p.id, dayKey(d));
      if (l != null) { if (l.status == DayStatus.clean) c++; if (l.status == DayStatus.nearMiss) n++; if (l.status == DayStatus.relapse) rl++; }
      tn += tongueOn(p.id, d, 'slip'); tp += tongueOn(p.id, d.subtract(const Duration(days: 7)), 'slip');
    }
    wins = sessions.where((s) => s.planId == p.id && s.confirmedWin && s.startedAt >= from).length + tongue.where((e) => e.$1 == p.id && e.$3 == 'win' && e.$2 >= from).length;
    winsPrev = sessions.where((s) => s.planId == p.id && s.confirmedWin && s.startedAt >= prevFrom && s.startedAt < from).length;
    final top = triggerRanking(triggerLabels(p.id).where((_) => true));
    final altCount = <String, int>{};
    for (final a in altLogs.where((a) => a.planId == p.id && a.at >= from && a.helped != false)) { altCount[a.altKey] = (altCount[a.altKey] ?? 0) + 1; }
    String best = '';
    if (altCount.isNotEmpty) {
      final k = (altCount.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
      final i = int.tryParse(k.split('#').last) ?? 0;
      final h = habitOf(p);
      if (i < h.replacements.length) best = h.replacements[i].action;
    }
    final maxPanic = [for (var i = 0; i < 7; i++) () { final d = now.subtract(Duration(days: i)); final a = DateTime(d.year, d.month, d.day).millisecondsSinceEpoch; return panic.where((e) => e.$1 == p.id && e.$2 >= a && e.$2 < a + 86400000).length; }()].fold(0, max);
    final h = habitOf(p);
    final mission = h.weeklyMissions.isNotEmpty ? h.weeklyMissions[(missionFor(p).idx + 1) % h.weeklyMissions.length] : h.replacements[pickDailyIndex(h.id, now, h.replacements.length)].action;
    final recorded = c + n + rl;
    final payload = {'clean': c, 'near_miss': n, 'relapse': rl, 'recorded': recorded, 'tongue': tn, 'tongue_prev': tp, 'wins': wins, 'wins_prev': winsPrev, 'top_trigger': top.isEmpty ? null : top.first.label, 'best': best, 'panic_day': maxPanic, 'hard': rl >= 2 || (rl >= 1 && c < 3), 'mission': mission, 'generated_at': now.toIso8601String()};
    final r = WeeklyReport(p.id, ws, payload, null);
    reports.add(r);
    _d!.insert('weekly_reports', {'plan_id': p.id, 'week_start': ws, 'payload': jsonEncode(payload)}, conflictAlgorithm: ConflictAlgorithm.ignore);
    return r;
  }
  Future<void> markReportRead(WeeklyReport r) async {
    r.readAt = DateTime.now().millisecondsSinceEpoch;
    await _d!.update('weekly_reports', {'read_at': r.readAt}, where: 'plan_id=? AND week_start=?', whereArgs: [r.planId, r.weekStart]);
    await markMilestone(r.planId, 'report', pending: true);
    await _award(r.planId, 'review:${r.planId}:${r.weekStart}', XpConfig.weeklyReview, 'weekly_review');
    reviews.add('${r.planId}|${r.weekStart}');
    await _d!.insert('weekly_reviews', {'plan_id': r.planId, 'week_start': r.weekStart, 'done_at': r.readAt}, conflictAlgorithm: ConflictAlgorithm.ignore);
    await _markAch('weekly_review');
    await _afterChange(r.planId);
  }
  bool get hasUnreadReport => reports.any((r) => r.readAt == null);

  // ---------------- خطة النجدة وإذا-فسأفعل ----------------
  Future<void> saveSafety(SafetyPlan sp) async {
    safety[sp.planId] = sp;
    await _d!.insert('personal_plans', {'plan_id': sp.planId, 'reasons': jsonEncode(sp.reasons), 'trigger': sp.trigger, 'alts': jsonEncode(sp.alts), 'safe_place': sp.safePlace, 'trusted_name': sp.trustedName, 'trusted_phone': sp.trustedPhone, 'phrase': sp.phrase, 'dhikr_id': sp.dhikrId}, conflictAlgorithm: ConflictAlgorithm.replace);
    if (sp.ready) await _award(sp.planId, 'safety:${sp.planId}', XpConfig.safetyPlan, 'safety_plan');
    await _afterChange(sp.planId);
  }
  Future<void> addIfThen(int pid, String situation, String response) async {
    final id = await _d!.insert('if_then_plans', {'plan_id': pid, 'situation': situation, 'response': response});
    ifThen.add(IfThenPlan(id, pid, situation, response));
    await _markAch('ifthen_plan');
    await _afterChange(pid);
  }
  Future<void> editIfThen(IfThenPlan x, String situation, String response) async {
    await _d!.update('if_then_plans', {'situation': situation, 'response': response}, where: 'id=?', whereArgs: [x.id]);
    final i = ifThen.indexWhere((e) => e.id == x.id);
    if (i >= 0) ifThen[i] = IfThenPlan(x.id, x.planId, situation, response);
    notifyListeners();
  }
  Future<void> delIfThen(int id) async { ifThen.removeWhere((e) => e.id == id); await _d!.delete('if_then_plans', where: 'id=?', whereArgs: [id]); notifyListeners(); }

  // ---------------- الدفتر والرسالة والتأسيس ----------------
  Future<void> addJournal(int pid, String kind, String text) async {
    final at = DateTime.now().millisecondsSinceEpoch;
    final id = await _d!.insert('journal_entries', {'plan_id': pid, 'at': at, 'kind': kind, 'text': text});
    journal.insert(0, JournalEntry(id, pid, at, kind, text));
    notifyListeners();
  }
  Future<void> delJournal(int id) async { journal.removeWhere((e) => e.id == id); await _d!.delete('journal_entries', where: 'id=?', whereArgs: [id]); notifyListeners(); }
  Future<void> saveLetter(int pid, String text, String rule) async {
    final at = DateTime.now().millisecondsSinceEpoch;
    final id = await _d!.insert('letters', {'plan_id': pid, 'created_at': at, 'text': text, 'rule': rule});
    letters.add(LetterRec(id, pid, at, text, rule));
    notifyListeners();
  }
  /// تُفتح الرسالة حسب القاعدة: بعد 7 أيام، بعد 30، عند إتمام مرحلة، أو عند الحاجة إلى المقاومة (بطلب المستخدم).
  bool letterOpenable(LetterRec l) {
    final age = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(l.createdAt)).inDays;
    final p = plans.where((x) => x.id == l.planId).firstOrNull;
    return switch (l.rule) { 'd7' => age >= 7, 'd30' => age >= 30, 'stage' => p != null && (p.stage > 1 || p.graduatedAt != null), _ => true };
  }
  Future<void> openLetter(LetterRec l) async { l.openedAt = DateTime.now().millisecondsSinceEpoch; await _d!.update('letters', {'opened_at': l.openedAt}, where: 'id=?', whereArgs: [l.id]); notifyListeners(); }
  Future<void> saveBaseline(Baseline b) async {
    baselines[b.planId] = b;
    await _d!.insert('habit_baselines', {'plan_id': b.planId, 'per_day': b.perDay, 'pack_price': b.packPrice, 'pack_size': b.packSize}, conflictAlgorithm: ConflictAlgorithm.replace);
    notifyListeners();
  }
  bool protDone(int pid, String id) => flag('prot:$pid:$id');
  Future<void> setProt(int pid, String id, bool v) => putFlag('prot:$pid:$id', v);

  // ---------------- XP والمستويات والإنجازات والشجرة ----------------
  Future<bool> _award(int planId, String key, int amount, String kind) async {
    if (xp.containsKey(key)) return false;
    final at = DateTime.now().millisecondsSinceEpoch;
    xp[key] = XpTx(key, planId, amount, kind, at);
    await _d!.insert('xp_transactions', {'tx_key': key, 'plan_id': planId, 'amount': amount, 'kind': kind, 'at': at}, conflictAlgorithm: ConflictAlgorithm.ignore);
    return true;
  }
  int get totalXp => xp.values.fold(0, (a, t) => a + t.amount);
  int xpOf(int planId) => xp.values.where((t) => t.planId == planId).fold(0, (a, t) => a + t.amount);
  HbLevel get level => levelForXp(totalXp);

  Future<void> _markAch(String id) async {
    if (earned.containsKey(id)) return;
    final at = DateTime.now().millisecondsSinceEpoch;
    earned[id] = at; unshown.add(id);
    await _d!.insert('achievements', {'id': id, 'earned_at': at, 'shown': 0}, conflictAlgorithm: ConflictAlgorithm.ignore);
  }
  Future<void> ackAchievement(String id) async { unshown.remove(id); await _d!.update('achievements', {'shown': 1}, where: 'id=?', whereArgs: [id]); notifyListeners(); }

  int totalCleanAll() => activePlans.fold(0, (a, p) => a + streaks(p.id).total);
  Future<void> checkAchievements() async {
    if (plans.isNotEmpty) await _markAch('first_step');
    var clean = 0, wins = 0, alts = 0;
    for (final p in plans) { clean = max(clean, streaks(p.id).total); wins += winsOf(p.id); alts += altLogs.where((a) => a.planId == p.id).length; }
    if (clean >= 1) await _markAch('first_clean');
    for (final d in const [7, 14, 30, 60, 90]) { if (clean >= d) await _markAch('d$d'); }
    if (alts >= 1) await _markAch('first_alt');
    if (wins >= 1) await _markAch('first_resist');
    for (final n in const [5, 10, 25, 50]) { if (wins >= n) await _markAch('r$n'); }
    if (plans.any((p) => distinctAltsTried(p.id) >= 5)) await _markAch('alts5');
    for (final p in plans) { final t = streaks(p.id).total; for (final d in milestoneDays) { if (t >= d) await markMilestone(p.id, '$d', pending: true); } }
  }

  /// نقاط نمو الشجرة (من السجلات الأصلية، لا تنقص).
  int growthOf(int planId) {
    final st = streaks(planId);
    return growthPoints(
      cleanDays: st.total,
      wins: sessions.where((s) => s.planId == planId && s.confirmedWin).length + tongue.where((e) => e.$1 == planId && e.$3 == 'win').length,
      altsDone: altLogs.where((a) => a.planId == planId).length,
      tasksDone: tasks.entries.where((e) => e.key.startsWith('$planId|') && e.value.$2).length + missions.values.where((m) => m.planId == planId && m.done).length,
      reviews: reviews.where((k) => k.startsWith('$planId|')).length,
      triggersLogged: triggersOf(planId).length,
      stagesDone: plans.where((p) => p.id == planId).map((p) => p.stage - 1 + (p.graduatedAt != null ? 1 : 0)).fold(0, max),
    );
  }
  int treeStageOf(Iterable<Plan> ps) => treeStageFor(ps.fold(0, (a, p) => a + growthOf(p.id)));
  int growthAll(Iterable<Plan> ps) => ps.fold(0, (a, p) => a + growthOf(p.id));

  Future<void> _afterChange(int planId) async { await checkAchievements(); notifyListeners(); }

  UserSegment segment() {
    final ps = activePlans;
    final now = DateTime.now();
    final g = graduatedPlans.isNotEmpty && ps.isEmpty;
    var since = 999, lastLog = 999, rel3 = 0, pan3 = 0;
    var ready = false;
    for (final p in ps) {
      since = min(since, now.difference(DateTime.fromMillisecondsSinceEpoch(p.startedAt)).inDays);
      final ls = logsOf(p.id).toList()..sort((a, b) => b.day.compareTo(a.day));
      if (ls.isNotEmpty) lastLog = min(lastLog, now.difference(parseDay(ls.first.day)).inDays);
      rel3 += relapses.where((r) => r.planId == p.id && now.millisecondsSinceEpoch - r.at < 3 * 86400000).length;
      pan3 += panic.where((e) => e.$1 == p.id && now.millisecondsSinceEpoch - e.$2 < 3 * 86400000).length;
      if (canAdv(p)) ready = true;
    }
    return segmentFor(hasPlans: ps.isNotEmpty, daysSinceStart: ps.isEmpty ? 0 : since, daysSinceLastLog: lastLog, relapsesLast3Days: rel3, panicLast3Days: pan3, stageReady: ready, graduated: g);
  }

  // ---------------- تصدير وحذف ----------------
  Future<String> exportJson() async {
    final out = <String, Object?>{};
    for (final t in ['habits', 'plans', 'daily_logs', 'relapses', 'adhkar_log', 'tongue_events', 'panic_events', 'trigger_events', 'daily_tasks', 'weekly_reports', 'milestones_seen', 'smart_windows', 'weekly_missions', 'resistance_sessions', 'replacement_logs', 'xp_transactions', 'achievements', 'personal_plans', 'if_then_plans', 'journal_entries', 'letters', 'habit_baselines', 'weekly_reviews']) { out[t] = await _d!.query(t); }
    await put('last_backup_at', DateTime.now().toIso8601String());
    return const JsonEncoder.withIndent(' ').convert(out);
  }
  Future<void> wipe() async {
    await _sec.delete(key: 'hb_pin_hash'); await _sec.delete(key: 'hb_pin_salt');
    await HabitDb.deleteAll();
    for (final c in [settingsMap, adhkar, tasks, missions, xp, earned, safety, baselines]) { c.clear(); }
    for (final c in <List>[plans, relapses, triggers, tongue, panic, smart, reports, sessions, altLogs, ifThen, journal, letters]) { c.clear(); }
    for (final c in [seen, pendingMs, favorites, unshown, reviews]) { c.clear(); }
    logs.clear();
    loaded = false; unlocked = false;
    await load();
  }
}

