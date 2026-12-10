import 'package:azkar/features/habit_breaker/data/habit_models.dart';
import 'package:azkar/features/habit_breaker/domain/habit_config.dart';

/// محرك القسم: دوال نقية قابلة للاختبار (لا قاعدة بيانات ولا واجهة).

int stageDays(int stage) => switch (stage) { 1 => 7, 2 => 30, _ => 90 };

bool canAdvance({required int stage, required DateTime stageStartedAt, required DateTime now, required int relapsesInStage, required int relapsesLast30Days}) {
  final elapsed = now.difference(stageStartedAt).inDays;
  if (elapsed < stageDays(stage)) return false;
  if (stage == 3) return relapsesLast30Days == 0;
  return relapsesInStage <= 2;
}

class Streaks {
  final int total, current, best;
  const Streaks(this.total, this.current, this.best);
}

/// total لا ينقص بالتعثر. current يُصفَّر عند التعثر فقط، واليوم غير المسجل لا يقطع ولا يزيد.
Streaks computeStreaks(Iterable<DailyLog> logs) {
  final ls = logs.toList()..sort((a, b) => a.day.compareTo(b.day));
  var total = 0, run = 0, best = 0;
  for (final l in ls) {
    if (l.status.isCleanDay) { total++; run++; if (run > best) best = run; } else if (l.status == DayStatus.relapse) { run = 0; }
  }
  return Streaks(total, run, best);
}

int? nextMilestone(int total) { for (final d in milestoneDays) { if (total < d) return d; } return null; }

/// FNV-1a: ثابت بين التشغيلات.
int stableHash(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) { h = ((h ^ c) * 0x01000193) & 0x7fffffff; }
  return h;
}

int pickDailyIndex(String seed, DateTime day, int count) {
  if (count <= 1) return 0;
  String k(DateTime d) => '$seed-${d.year}-${d.month}-${d.day}';
  var n = stableHash(k(day)) % count;
  final prev = stableHash(k(day.subtract(const Duration(days: 1)))) % count;
  if (n == prev) n = (n + 1) % count;
  return n;
}

const weekdayAr = ['', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];

/// يقترح نافذة خطر عند 3 مُحرِّضات فأكثر في نفس يوم الأسبوع ونطاق ساعتين. لا يقدّم الارتباط سببًا مؤكدًا.
TriggerWindow? proposeDangerWindow(List<TriggerEvent> events, {List<int>? manual, List<SmartWindow> smart = const []}) {
  if (events.length < 3) return null;
  final buckets = <String, List<TriggerEvent>>{};
  for (final e in events) {
    final d = DateTime.fromMillisecondsSinceEpoch(e.at);
    buckets.putIfAbsent('${d.weekday}-${d.hour ~/ 2}', () => []).add(e);
  }
  final top = buckets.entries.reduce((a, b) => a.value.length >= b.value.length ? a : b);
  if (top.value.length < 3) return null;
  final p = top.key.split('-');
  final wd = int.parse(p[0]), start = int.parse(p[1]) * 120;
  if (manual != null && manual[0] <= start && manual[1] >= start + 120) return null;
  if (smart.where((s) => s.active).length >= 2) return null;
  if (smart.any((s) => s.weekday == wd && s.startMinute == start)) return null;
  return TriggerWindow(wd, start, start + 120, count: top.value.length, total: events.length);
}

class TriggerStat {
  final String label;
  final int count;
  TriggerStat(this.label, this.count);
}

/// تجميع المحفزات حسب الفئة (مكان/حالة/سبب تعثر) من سجلات حقيقية فقط.
List<TriggerStat> triggerRanking(Iterable<String?> labels) {
  final m = <String, int>{};
  for (final l in labels) { if (l != null && l.isNotEmpty) m[l] = (m[l] ?? 0) + 1; }
  final out = m.entries.map((e) => TriggerStat(e.key, e.value)).toList()..sort((a, b) => b.count.compareTo(a.count));
  return out;
}

/// خريطة حرارية: عدد الأحداث في كل ساعة (0..23) وكل يوم أسبوع (1..7).
List<int> hourHistogram(Iterable<int> times) { final h = List.filled(24, 0); for (final t in times) { h[DateTime.fromMillisecondsSinceEpoch(t).hour]++; } return h; }
List<int> weekdayHistogram(Iterable<int> times) { final h = List.filled(7, 0); for (final t in times) { h[DateTime.fromMillisecondsSinceEpoch(t).weekday - 1]++; } return h; }

/// درجة نمو الشجرة: مجموع أفعال حقيقية. لا تنقص أبدًا (التعثر لا يخصم شيئًا، يتوقف النمو فقط).
int growthPoints({required int cleanDays, required int wins, required int altsDone, required int tasksDone, required int reviews, required int triggersLogged, required int stagesDone}) =>
    cleanDays + wins * 2 + altsDone + tasksDone + reviews * 2 + (triggersLogged ~/ 3) + stagesDone * 5;

int treeStageFor(int points) { var s = 0; for (var i = 0; i < treeThresholds.length; i++) { if (points >= treeThresholds[i]) s = i; } return s; }
int? nextTreeThreshold(int points) { for (final t in treeThresholds) { if (points < t) return t; } return null; }

/// ترتيب البدائل: تطابق المحفز والوقت، ثم المفضلة، ثم نسبة «ساعدني» السابقة.
const Map<String, List<String>> triggerKeywords = {
  'الملل': ['ملل', 'فراغ', 'وحد'],
  'الوحدة': ['وحد', 'ملل'],
  'الغضب': ['غضب', 'جدال', 'خلاف', 'استفزاز'],
  'القلق': ['قلق', 'مفاجئ'],
  'التعب': ['نوم', 'تعب', 'مفاجئ'],
  'الفراغ': ['فراغ', 'ملل'],
  'الهاتف': ['هاتف', 'تطبيق', 'إنترنت', 'خلاصة'],
  'موقف اجتماعي': ['أصحاب', 'مجلس', 'اجتماع', 'مقهى', 'زحمة'],
  'شخص معين': ['شخص', 'أصحاب', 'صاحب'],
};

List<int> rankReplacements(Habit h, {String? reason, int? hour, Set<int> favorites = const {}, Map<int, double> helpRate = const {}}) {
  final keys = reason == null ? <String>[] : (triggerKeywords[reason] ?? [reason]);
  final scores = <int, double>{};
  for (var i = 0; i < h.replacements.length; i++) {
    final r = h.replacements[i];
    var s = 0.0;
    for (final k in keys) { if (r.trigger.contains(k) || r.action.contains(k)) s += 3; }
    if (hour != null && (hour >= 22 || hour < 5) && (r.trigger.contains('نوم') || r.trigger.contains('ليل') || r.action.contains('نوم'))) s += 2;
    if (favorites.contains(i)) s += 1.5;
    s += (helpRate[i] ?? 0.5);
    scores[i] = s;
  }
  final idx = scores.keys.toList()..sort((a, b) => scores[b]!.compareTo(scores[a]!) != 0 ? scores[b]!.compareTo(scores[a]!) : a.compareTo(b));
  return idx;
}

/// تصنيف مكتبة البدائل من نص البديل نفسه (لا نصوص جديدة).
List<(String, bool Function(Replacement))> altCategories = [
  ('بدائل في دقيقة', (r) => r.minutes <= 2),
  ('بدائل في خمس دقائق', (r) => r.minutes > 2 && r.minutes <= 5),
  ('بدائل في عشر دقائق', (r) => r.minutes > 5),
  ('بدائل إيمانية', (r) => RegExp('سورة|ذكر|وضوء|وضوء|قرآن|صلاة|ركعتان|دعاء').hasMatch(r.action)),
  ('بدائل حركية', (r) => RegExp('امش|مشي|قم|اخرج|غيّر مكان|غير مكان|رياضة|حركة').hasMatch(r.action)),
  ('بدائل اجتماعية', (r) => RegExp('كلّم|كلم|اتصل|صديق|اعتذر|شخص').hasMatch(r.action)),
  ('بدائل للملل', (r) => r.trigger.contains('ملل') || r.trigger.contains('فراغ')),
  ('بدائل للغضب', (r) => r.trigger.contains('غضب') || r.trigger.contains('جدال') || r.trigger.contains('خلاف')),
  ('بدائل للوحدة', (r) => r.trigger.contains('وحد')),
  ('بدائل قبل النوم', (r) => r.trigger.contains('نوم') || r.action.contains('نوم')),
  ('بدائل دون هاتف', (r) => RegExp('هاتف|سماعات|أغلق').hasMatch(r.action) || r.action.contains('صمت')),
];

/// تقدير التوفير للتدخين: تقديري ويُوضَّح ذلك للمستخدم.
({int avoided, double money}) smokingSavings(Baseline b, int cleanDays) {
  final cigs = (b.perDay * cleanDays).round();
  final perCig = b.packSize <= 0 ? 0.0 : b.packPrice / b.packSize;
  return (avoided: cigs, money: cigs * perCig);
}

/// تخصيص الشاشة الرئيسية بقواعد محلية.
enum UserSegment { newUser, steady, repeatedUrges, returning, recentSlip, stageDone, graduated }

UserSegment segmentFor({required bool hasPlans, required int daysSinceStart, required int daysSinceLastLog, required int relapsesLast3Days, required int panicLast3Days, required bool stageReady, required bool graduated}) {
  if (graduated) return UserSegment.graduated;
  if (!hasPlans || daysSinceStart < 2) return UserSegment.newUser;
  if (relapsesLast3Days > 0) return UserSegment.recentSlip;
  if (daysSinceLastLog >= 4) return UserSegment.returning;
  if (stageReady) return UserSegment.stageDone;
  if (panicLast3Days >= 3) return UserSegment.repeatedUrges;
  return UserSegment.steady;
}

class SectionSettings {
  bool notificationsEnabled, hideNotificationText;
  int morningMinute, eveningMinute, weeklyReviewDay;
  SectionSettings({this.notificationsEnabled = true, this.hideNotificationText = false, this.morningMinute = 390, this.eveningMinute = 1290, this.weeklyReviewDay = 5});
}

class ScheduledNotification {
  final DateTime at;
  final String type; // morning | danger | evening | review
  const ScheduledNotification(this.at, this.type);
}

/// جدول يوم واحد: ثلاثة على الأكثر، لا شيء بين 23:30 و05:00 إلا نافذة الخطر، وفاصل 90 دقيقة، ودمج المتزامن.
List<ScheduledNotification> buildDailyPlan(SectionSettings s, bool hasPlans, DateTime day, {List<List<int>> windows = const [], List<SmartWindow> smart = const []}) {
  if (!s.notificationsEnabled || !hasPlans) return [];
  final base = DateTime(day.year, day.month, day.day);
  final raw = <(int, String, bool)>[(s.morningMinute, 'morning', false)];
  for (final w in windows) { raw.add(((w[0] - 15 + 1440) % 1440, 'danger', true)); }
  for (final w in smart.where((x) => x.active && x.weekday == day.weekday)) { raw.add(((w.startMinute - 15 + 1440) % 1440, 'danger', true)); }
  raw.add((s.eveningMinute, 'evening', false));
  if (day.weekday == s.weeklyReviewDay) raw.add((17 * 60, 'review', false));
  raw.sort((a, b) => a.$1.compareTo(b.$1));
  final out = <ScheduledNotification>[];
  var lastM = -9999, n = 0;
  for (final e in raw) {
    final quiet = e.$1 >= 23 * 60 + 30 || e.$1 < 300;
    if (!e.$3 && quiet) continue;
    if (e.$3) { if (e.$1 - lastM < 15 && out.isNotEmpty) continue; }
    else if (e.$1 - lastM < 90 || n >= 3) continue;
    out.add(ScheduledNotification(base.add(Duration(minutes: e.$1)), e.$2));
    lastM = e.$1; if (!e.$3) n++;
  }
  return out;
}

/// نصوص الإشعارات: النسخة أ من المرجع، أو (تذكير / افتح التطبيق.) عند الإخفاء.
(String, String) notificationText(String type, {required bool hide}) {
  if (hide) return ('تذكير', 'افتح التطبيق.');
  return switch (type) {
    'morning' => ('نية النهارده', 'دقيقة واحدة تحدد يومك. نوي إنك تعمل اللي عليك، والباقي على ربنا.'),
    'danger' => ('قبل الوقت بشوية', 'الوقت اللي حددته داخل على طول. خد قرارك دلوقتي وانت لسه قادر.'),
    'evening' => ('النهارده كان إيه؟', 'دقيقة واحدة تسجل فيها يومك. مفيش حساب، مفيش لوم.'),
    'care' => ('صباح الخير', 'أمس عدّى. النهارده ورقة جديدة. «وَهُوَ الَّذِي يَقْبَلُ التَّوْبَةَ عَنْ عِبَادِهِ».'),
    'review' => ('مراجعة الأسبوع', 'خمس دقايق تراجع فيها أسبوعك وتختار مهمة واحدة.'),
    'm7' => ('أسبوع كامل', 'سبع أيام. ده مش رقم صغير. افتح وشوف اتعلمت إيه.'),
    'm30' => ('شهر', 'شهر عدّى. الجسم والعقل بيبدأوا يتغيروا. كمّل.'),
    'm90' => ('90 يوم', 'خلصت المرحلة الأخيرة. شهادتك مستنياك في القسم.'),
    _ => ('تذكير', 'افتح التطبيق.'),
  };
}

const _banned = ['فشلت', 'رجعت', 'انتكست', 'خسرت', 'بدأ من الأول', 'لا تفعل', 'امتنع', 'حرام عليك'];
bool notificationIsSafe(String title, String body, Iterable<String> habitNames) {
  final t = '$title $body';
  if (_banned.any(t.contains) || habitNames.any(t.contains)) return false;
  if (RegExp(r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]', unicode: true).hasMatch(t)) return false;
  return true;
}
