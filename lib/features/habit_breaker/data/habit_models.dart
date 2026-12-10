import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;

enum HabitFamily { desire, tongue, heart }

/// حالة اليوم المسجّلة. near_miss = «قاومت الإلحاح»: يُحسب يومًا ناجحًا.
enum DayStatus { clean, nearMiss, relapse, skipped }

extension DayStatusX on DayStatus {
  String get code => switch (this) { DayStatus.clean => 'clean', DayStatus.nearMiss => 'near_miss', DayStatus.relapse => 'relapse', DayStatus.skipped => 'skipped' };
  static DayStatus parse(String s) => switch (s) { 'near_miss' => DayStatus.nearMiss, 'relapse' => DayStatus.relapse, 'skipped' => DayStatus.skipped, _ => DayStatus.clean };
  String get label => switch (this) { DayStatus.clean => 'نجحت اليوم', DayStatus.nearMiss => 'قاومت الإلحاح', DayStatus.relapse => 'تعثرت', DayStatus.skipped => 'لم أسجل اليوم' };
  bool get isCleanDay => this == DayStatus.clean || this == DayStatus.nearMiss;
}

class PlanStage {
  final int index, days;
  final String title, transitionRule;
  final List<String> missions;
  PlanStage(this.index, this.days, this.title, this.missions, this.transitionRule);
  factory PlanStage.fromJson(Map j) => PlanStage(j['index'], j['days'], j['title'], List<String>.from(j['missions']), j['transitionRule']);
}

class Replacement {
  final String trigger, action;
  final int minutes;
  Replacement(this.trigger, this.action, this.minutes);
  /// معرّف ثابت للبديل داخل العادة (فهرسه في القائمة).
  factory Replacement.fromJson(Map j) => Replacement(j['trigger'], j['action'], j['minutes']);
}

class Dhikr {
  final String id, text, source, when, raw;
  final int target;
  Dhikr(this.id, this.text, this.source, this.target, this.when, this.raw);
  factory Dhikr.fromJson(Map j) => Dhikr(j['id'], j['text'], j['source'], j['target'], j['when'], j['raw']);
}

class RelapseScript {
  final String opening, closing;
  final List<String> questions, next24h;
  RelapseScript(this.opening, this.questions, this.next24h, this.closing);
  factory RelapseScript.fromJson(Map j) => RelapseScript(j['opening'], List<String>.from(j['questions']), List<String>.from(j['next24h']), j['closing']);
}

class Habit {
  final String id, nameAr, rulingKind, rulingSummary, rulingScreenText;
  final HabitFamily family;
  final int sortOrder;
  final List<String> evidence, harms, dailyQuestions, graduationCriteria, weeklyMissions;
  final List<PlanStage> stages;
  final List<Replacement> replacements;
  final List<Dhikr> adhkar;
  final RelapseScript relapseScript;
  final Map<String, String> notifications;
  final bool needsProfessionalHelp;
  Habit({required this.id, required this.nameAr, required this.family, required this.sortOrder, required this.rulingKind, required this.rulingSummary, required this.rulingScreenText, required this.evidence, required this.harms, required this.stages, required this.replacements, required this.weeklyMissions, required this.adhkar, required this.dailyQuestions, required this.relapseScript, required this.graduationCriteria, required this.notifications, required this.needsProfessionalHelp});

  factory Habit.fromJson(Map j) => Habit(
        id: j['id'], nameAr: j['nameAr'], family: HabitFamily.values.byName(j['family']), sortOrder: j['sortOrder'],
        rulingKind: j['rulingKind'], rulingSummary: j['rulingSummary'], rulingScreenText: j['rulingScreenText'] ?? '',
        evidence: List<String>.from(j['evidence']), harms: List<String>.from(j['harms']),
        stages: [for (final s in j['stages']) PlanStage.fromJson(s)],
        replacements: [for (final r in j['replacements']) Replacement.fromJson(r)],
        weeklyMissions: List<String>.from(j['weeklyMissions']),
        adhkar: [for (final d in j['adhkar']) Dhikr.fromJson(d)],
        dailyQuestions: List<String>.from(j['dailyQuestions']),
        relapseScript: RelapseScript.fromJson(j['relapseScript']),
        graduationCriteria: List<String>.from(j['graduationCriteria']),
        notifications: Map<String, String>.from(j['notifications']),
        needsProfessionalHelp: j['needsProfessionalHelp'] == true,
      );

  /// الأحكام الخاصة الإلزامية قبل بدء الخطة.
  bool get rulingMandatory => const {'music', 'smoking', 'deen'}.contains(id);
  bool get isAddiction => family == HabitFamily.desire;
}

class HelpEntry {
  final String name, phone, source, verified, note;
  HelpEntry(this.name, this.phone, this.source, this.verified, this.note);
}

/// بيانات القسم الثابتة من assets/habits_seed.json: لا تُكتب نصوص العادات في الكود.
class HabitSeed {
  final List<Habit> habits;
  final List<String> tawba;
  final HelpEntry egypt;
  HabitSeed(this.habits, this.tawba, this.egypt);
  Habit byId(String id) => habits.firstWhere((h) => h.id == id);
  static HabitSeed? _cache;
  static Future<HabitSeed> load() async {
    if (_cache != null) return _cache!;
    final j = jsonDecode(await rootBundle.loadString('assets/habits_seed.json')) as Map;
    final e = j['help']['egypt'] as Map;
    return _cache = HabitSeed([for (final h in j['habits']) Habit.fromJson(h)], List<String>.from(j['tawba']), HelpEntry(e['name'], e['phone'], e['source'], e['verified'], e['note']));
  }
}

class Plan {
  final int id;
  final String habitId;
  final int startedAt;
  int stage, stageStartedAt;
  int? graduatedAt, archivedAt;
  Plan({required this.id, required this.habitId, required this.startedAt, this.stage = 1, required this.stageStartedAt, this.graduatedAt, this.archivedAt});
  bool get active => graduatedAt == null && archivedAt == null;
  factory Plan.fromMap(Map<String, Object?> m) => Plan(id: m['id'] as int, habitId: m['habit_id'] as String, startedAt: m['started_at'] as int, stage: m['stage'] as int, stageStartedAt: m['stage_started_at'] as int, graduatedAt: m['graduated_at'] as int?, archivedAt: m['archived_at'] as int?);
}

class DailyLog {
  final int planId;
  final String day;
  final DayStatus status;
  final int? urge;
  final String? note, reason;
  DailyLog(this.planId, this.day, this.status, {this.urge, this.note, this.reason});
}

class RelapseRec {
  final int id, planId, at;
  final String? trigger, feeling, what, next;
  RelapseRec(this.id, this.planId, this.at, {this.trigger, this.feeling, this.what, this.next});
}

class TriggerEvent {
  final int planId, at, severity;
  final String? place, state, note;
  TriggerEvent(this.planId, this.at, {this.place, this.state, this.severity = 1, this.note});
}

class SmartWindow {
  final int id, planId, weekday, startMinute, endMinute;
  final bool active;
  SmartWindow(this.id, this.planId, this.weekday, this.startMinute, this.endMinute, this.active);
}

class TriggerWindow {
  final int weekday, startMinute, endMinute, count, total;
  TriggerWindow(this.weekday, this.startMinute, this.endMinute, {this.count = 0, this.total = 0});
}

/// جلسة مقاومة (غرفة المقاومة). الحالة تُحفظ ليستمر المؤقت بعد إغلاق التطبيق.
class ResistanceSession {
  final String id;
  final int planId, startedAt;
  String? reason, altKey, outcome; // outcome: gone | weaker | still | slip | abandoned
  int? timerEndAt, finishedAt;
  ResistanceSession(this.id, this.planId, this.startedAt, {this.reason, this.altKey, this.outcome, this.timerEndAt, this.finishedAt});
  bool get open => finishedAt == null;
  bool get confirmedWin => outcome == 'gone' || outcome == 'weaker';
}

class ReplacementLog {
  final String id, altKey, day;
  final int planId, at;
  bool? helped;
  ReplacementLog(this.id, this.planId, this.altKey, this.day, this.at, {this.helped});
}

class IfThenPlan {
  final int id, planId;
  final String situation, response;
  IfThenPlan(this.id, this.planId, this.situation, this.response);
}

class SafetyPlan {
  final int planId;
  final List<String> reasons, alts;
  final String trigger, safePlace, trustedName, trustedPhone, phrase, dhikrId;
  SafetyPlan({required this.planId, this.reasons = const [], this.alts = const [], this.trigger = '', this.safePlace = '', this.trustedName = '', this.trustedPhone = '', this.phrase = '', this.dhikrId = ''});
  bool get ready => reasons.isNotEmpty && alts.isNotEmpty;
}

class JournalEntry {
  final int id, planId, at;
  final String kind, text;
  JournalEntry(this.id, this.planId, this.at, this.kind, this.text);
}

class LetterRec {
  final int id, planId, createdAt;
  final String text, rule; // rule: d7 | d30 | stage | urge
  int? openedAt;
  LetterRec(this.id, this.planId, this.createdAt, this.text, this.rule, {this.openedAt});
}

class XpTx {
  final String key, kind;
  final int planId, amount, at;
  XpTx(this.key, this.planId, this.amount, this.kind, this.at);
}

class Baseline {
  final int planId;
  final double perDay, packPrice, packSize;
  Baseline(this.planId, this.perDay, this.packPrice, this.packSize);
}
