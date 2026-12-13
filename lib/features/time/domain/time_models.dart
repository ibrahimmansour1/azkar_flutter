import 'dart:convert';

class AppUsage {
  final String pkg, label, cat;
  final int ms, opens;
  const AppUsage(this.pkg, this.label, this.cat, this.ms, this.opens);
  factory AppUsage.fromJson(Map<String, dynamic> j) => AppUsage(j['pkg'] as String, j['label'] as String? ?? j['pkg'] as String, j['cat'] as String? ?? 'other', (j['ms'] as num).toInt(), (j['opens'] as num?)?.toInt() ?? 0);
}

List<AppUsage> parseUsage(String json) {
  try {
    return [for (final e in jsonDecode(json) as List) AppUsage.fromJson(Map<String, dynamic>.from(e as Map))];
  } catch (_) {
    return const [];
  }
}

const Map<String, String> kCatNames = {'social': 'سوشيال', 'video': 'فيديو', 'games': 'ألعاب', 'shopping': 'تسوّق', 'news': 'أخبار', 'other': 'أخرى'};
const List<String> kBlockableCats = ['social', 'video', 'games', 'shopping', 'news'];

enum RuleKind { timeLimit, schedule, session, opens, category, timed }

extension RuleKindX on RuleKind {
  String get wire => const ['time_limit', 'schedule', 'session', 'opens', 'category', 'timed'][index];
  String get title => const ['حد زمني', 'جدول', 'جلسة متواصلة', 'عدد الفتحات', 'تصنيف كامل', 'حجب مؤقت'][index];
}

/// target: `pkg:<package>` | `cat:<category>` | `all`
class BlockRule {
  final String id, name, target;
  final RuleKind kind;
  final bool on;
  final int limitMin, from, to, sessionMin, breakMin, maxOpens, until;
  final List<int> days; // Calendar.DAY_OF_WEEK: 1=الأحد..7=السبت
  const BlockRule({
    required this.id,
    required this.name,
    required this.target,
    required this.kind,
    this.on = true,
    this.limitMin = 0,
    this.from = -1,
    this.to = -1,
    this.sessionMin = 0,
    this.breakMin = 5,
    this.maxOpens = 0,
    this.until = 0,
    this.days = const [],
  });

  BlockRule copyWith({bool? on}) => BlockRule(
        id: id, name: name, target: target, kind: kind, on: on ?? this.on, limitMin: limitMin, from: from, to: to,
        sessionMin: sessionMin, breakMin: breakMin, maxOpens: maxOpens, until: until, days: days,
      );

  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'target': target, 'kind': kind.wire, 'on': on, 'limitMin': limitMin, 'from': from, 'to': to,
        'sessionMin': sessionMin, 'breakMin': breakMin, 'maxOpens': maxOpens, 'until': until, 'days': days,
      };

  factory BlockRule.fromJson(Map<String, dynamic> j) => BlockRule(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        target: j['target'] as String? ?? 'all',
        kind: RuleKind.values.firstWhere((k) => k.wire == j['kind'], orElse: () => RuleKind.timeLimit),
        on: j['on'] != false,
        limitMin: (j['limitMin'] as num?)?.toInt() ?? 0,
        from: (j['from'] as num?)?.toInt() ?? -1,
        to: (j['to'] as num?)?.toInt() ?? -1,
        sessionMin: (j['sessionMin'] as num?)?.toInt() ?? 0,
        breakMin: (j['breakMin'] as num?)?.toInt() ?? 5,
        maxOpens: (j['maxOpens'] as num?)?.toInt() ?? 0,
        until: (j['until'] as num?)?.toInt() ?? 0,
        days: [for (final d in (j['days'] as List? ?? const [])) (d as num).toInt()],
      );
}

/// حدّ يومي للتنبيه فقط (50/80/100٪) — لا يحجب.
class LimitRule {
  final String id, name, target;
  final int limitMin;
  const LimitRule(this.id, this.name, this.target, this.limitMin);
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'target': target, 'limitMin': limitMin};
  factory LimitRule.fromJson(Map<String, dynamic> j) => LimitRule(j['id'] as String, j['name'] as String? ?? '', j['target'] as String? ?? 'all', (j['limitMin'] as num?)?.toInt() ?? 0);
}

class TimeSettings {
  final bool tracking;
  final bool blocking; // المفتاح العام لإيقاف الحجب
  final int dailyLimitMin, socialLimitMin;
  final bool quietOn;
  final int quietFrom, quietTo; // دقائق من منتصف الليل
  final int graceDow; // -1 = بلا يوم راحة؛ وإلا Calendar.DAY_OF_WEEK
  final List<String> exempt; // استثناءات المستخدم (الأساسية مقفولة في النواة)
  final int pauseUntil;
  const TimeSettings({
    this.tracking = false,
    this.blocking = true,
    this.dailyLimitMin = 180,
    this.socialLimitMin = 60,
    this.quietOn = true,
    this.quietFrom = 23 * 60,
    this.quietTo = 4 * 60,
    this.graceDow = -1,
    this.exempt = const [],
    this.pauseUntil = 0,
  });

  TimeSettings copyWith({bool? tracking, bool? blocking, int? dailyLimitMin, int? socialLimitMin, bool? quietOn, int? quietFrom, int? quietTo, int? graceDow, List<String>? exempt, int? pauseUntil}) =>
      TimeSettings(
        tracking: tracking ?? this.tracking, blocking: blocking ?? this.blocking, dailyLimitMin: dailyLimitMin ?? this.dailyLimitMin,
        socialLimitMin: socialLimitMin ?? this.socialLimitMin, quietOn: quietOn ?? this.quietOn, quietFrom: quietFrom ?? this.quietFrom,
        quietTo: quietTo ?? this.quietTo, graceDow: graceDow ?? this.graceDow, exempt: exempt ?? this.exempt, pauseUntil: pauseUntil ?? this.pauseUntil,
      );

  Map<String, dynamic> toJson() => {
        'tracking': tracking, 'blocking': blocking, 'daily': dailyLimitMin, 'social': socialLimitMin, 'quietOn': quietOn,
        'qf': quietFrom, 'qt': quietTo, 'grace': graceDow, 'exempt': exempt, 'pause': pauseUntil,
      };
  factory TimeSettings.fromJson(Map<String, dynamic> j) => TimeSettings(
        tracking: j['tracking'] == true,
        blocking: j['blocking'] != false,
        dailyLimitMin: (j['daily'] as num?)?.toInt() ?? 180,
        socialLimitMin: (j['social'] as num?)?.toInt() ?? 60,
        quietOn: j['quietOn'] != false,
        quietFrom: (j['qf'] as num?)?.toInt() ?? 23 * 60,
        quietTo: (j['qt'] as num?)?.toInt() ?? 4 * 60,
        graceDow: (j['grace'] as num?)?.toInt() ?? -1,
        exempt: [for (final e in (j['exempt'] as List? ?? const [])) '$e'],
        pauseUntil: (j['pause'] as num?)?.toInt() ?? 0,
      );
}

/// JSON الذي يستلمه الكود الأصلي (Guard.kt).
String guardJson(TimeSettings s, List<BlockRule> rules, List<LimitRule> limits) => jsonEncode({
      'enabled': s.blocking,
      'pauseUntil': s.pauseUntil,
      'graceDow': s.graceDow,
      'exempt': s.exempt,
      'rules': [for (final r in rules) r.toJson()],
      'limits': [for (final l in limits) l.toJson()],
    });

/// نسبة التزام بند «تقليل الموبايل» (ملحق §14.2): تحت الحد = كاملة، فوقه بنسبة، والضعف = صفر.
double lessPhoneFraction({required int usedMs, required int limitMin, int quietUseMs = 0, bool quietOn = false}) {
  if (limitMin <= 0) return 1;
  final lim = limitMin * 60000;
  var f = (1 - ((usedMs - lim) / lim).clamp(0, double.infinity)).clamp(0.0, 1.0).toDouble();
  if (quietOn && quietUseMs >= 5 * 60000) f *= 0.5; // استخدام وقت الراحة ≥ 5 دقايق: البند ينزل للنص
  return f;
}

/// «3 ساعات» و«ساعة و40 دقيقة» و«45 دقيقة» — وحدات محترمة لا «180 دقيقة».
String humanDuration(int ms) {
  final totalMin = (ms / 60000).round();
  final h = totalMin ~/ 60, m = totalMin % 60;
  String ar(int n) => n.toString().replaceAllMapped(RegExp(r'\d'), (x) => '0123456789'[int.parse(x[0]!)]);
  String hours(int n) => n == 1 ? 'ساعة' : n == 2 ? 'ساعتين' : (n >= 3 && n <= 10) ? '${ar(n)} ساعات' : '${ar(n)} ساعة';
  String mins(int n) => n == 1 ? 'دقيقة' : n == 2 ? 'دقيقتين' : (n >= 3 && n <= 10) ? '${ar(n)} دقايق' : '${ar(n)} دقيقة';
  if (totalMin <= 0) return 'أقل من دقيقة';
  if (h == 0) return mins(m);
  if (m == 0) return hours(h);
  return '${hours(h)} و${mins(m)}';
}

/// ملخص أسبوع من إجمالي كل يوم (7 أرقام للأسبوع الحالي و7 للسابق).
class WeekSummary {
  final List<int> days; // ms لكل يوم من الأقدم
  final int prevAvg;
  const WeekSummary(this.days, this.prevAvg);
  int get avg => days.isEmpty ? 0 : days.fold(0, (a, b) => a + b) ~/ days.length;
  int get diff => avg - prevAvg;

  /// جملة وصفية بلا حكم: تذكر الفرق بهدوء.
  String get sentence {
    if (prevAvg == 0) return 'متوسط وقتك اليومي: ${humanDuration(avg)}.';
    final d = diff.abs();
    if (d < 5 * 60000) return 'متوسط وقتك اليومي: ${humanDuration(avg)}، قريب من الأسبوع اللي فات.';
    return diff < 0
        ? 'متوسط وقتك اليومي: ${humanDuration(avg)}. أقل من الأسبوع اللي فات بـ${humanDuration(d)}.'
        : 'متوسط وقتك اليومي: ${humanDuration(avg)}. أكتر من الأسبوع اللي فات بـ${humanDuration(d)}.';
  }
}

/// أكبر [n] تطبيقات حسب الوقت.
List<AppUsage> topApps(List<AppUsage> all, {int n = 5}) => ([...all]..sort((a, b) => b.ms.compareTo(a.ms))).take(n).toList();
int totalMs(List<AppUsage> all) => all.fold(0, (a, b) => a + b.ms);
