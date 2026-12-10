import 'package:azkar/features/habits/presentation/habits_view_model.dart';
import 'package:azkar/features/wird/presentation/quran_wird_view_model.dart';
import 'package:azkar/core/utils/dates.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:azkar/data/models/static_data.dart';

/// أنواع الأوراد العلمية: التفسير (بالصفحة من المصحف) ورياض الصالحين (بالحديث).
const Map<String, String> readingKinds = {'tafsir': 'ورد التفسير', 'riyad': 'ورد رياض الصالحين'};
/// التفاسير المتاحة (معرّف الملف, الاسم).
const List<(String, String)> tafsirBooks = [('saadi', 'تفسير السعدي'), ('muyassar', 'التفسير الميسر'), ('mukhtasar', 'المختصر في التفسير'), ('ibn_kathir', 'تفسير ابن كثير')];
const Map<String, List<double>> readingGoals = {'tafsir': [1, 3, 5, 10, 20], 'riyad': [1, 3, 5, 10]};
/// التفسير: 6236 آية. رياض الصالحين: 1774 وحدة (حديث مع رواياته وشرحه) بحسب تقسيم النص.
const Map<String, double> readingTotals = {'tafsir': 6236, 'riyad': 1774};

String bookName(String kind, String id) => kind == 'tafsir' ? tafsirBooks.firstWhere((b) => b.$1 == id, orElse: () => tafsirBooks.first).$2 : 'رياض الصالحين';

/// الآية رقم [idx] (1–6236) → (سورة, آية).
(int, int) ayahAt(int idx) {
  var i = (idx - 1).clamp(0, 6235).toInt();
  for (var s = 0; s < 114; s++) {
    if (i < surahAyahs[s]) return (s + 1, i + 1);
    i -= surahAyahs[s];
  }
  return (114, 6);
}

/// (سورة, آية) → الرقم التسلسلي 1–6236.
int ayahIndex(int surah, int ayah) {
  var n = 0;
  for (var s = 0; s < surah - 1; s++) { n += surahAyahs[s]; }
  return n + ayah.clamp(1, surahAyahs[surah - 1]).toInt();
}

class ReadingPlan {
  String kind, book;
  double pos, total, goal;
  int cyc;
  Map<String, double> days;
  ReadingPlan({required this.kind, required this.book, this.pos = 1, required this.total, required this.goal, this.cyc = 0, Map<String, double>? days}) : days = days ?? {};
  String get unit => kind == 'tafsir' ? 'آية' : 'حديث';
  Map<String, dynamic> toJson() => {'kind': kind, 'book': book, 'pos': pos, 'total': total, 'goal': goal, 'cyc': cyc, 'days': days};
  factory ReadingPlan.fromJson(Map j) => ReadingPlan(
        kind: j['kind'] as String, book: j['book'] as String, pos: (j['pos'] as num).toDouble(), total: (j['total'] as num).toDouble(),
        goal: (j['goal'] as num).toDouble(), cyc: ((j['cyc'] ?? 0) as num).toInt(),
        days: ((j['days'] ?? {}) as Map).map((k, v) => MapEntry(k as String, (v as num).toDouble())),
      );
}

String fmtUnits(double v, String kind) {
  final n = v.round();
  if (kind == 'tafsir') return n == 1 ? 'آية' : n == 2 ? 'آيتان' : n <= 10 ? '$n آيات' : '$n آية';
  return n == 1 ? 'حديث' : n == 2 ? 'حديثان' : n <= 10 ? '$n أحاديث' : '$n حديثًا';
}

/// خطط التفسير ورياض الصالحين: موضع القراءة، هدف اليوم، الدورات، وتعليم العادة تلقائيًا.
class ReadingVm extends ChangeNotifier {
  final HabitsViewModel habits;
  ReadingVm(this.habits);
  final Map<String, ReadingPlan> plans = {};
  String get today => dayKey();

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    try {
      for (final e in (jsonDecode(p.getString('reading_plans_v2') ?? '[]') as List)) {
        final r = ReadingPlan.fromJson(e as Map);
        plans[r.kind] = r;
      }
    } catch (_) {}
    for (final r in plans.values) {
      final ks = r.days.keys.toList()..sort();
      for (final k in ks.take((ks.length - 60).clamp(0, 999))) { r.days.remove(k); }
    }
  }

  Future<void> _save(String kind) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('reading_plans_v2', jsonEncode([for (final r in plans.values) r.toJson()]));
    notifyListeners();
    final r = plans[kind];
    final habit = kind == 'tafsir' ? 'tafsirwird' : 'riyadwird';
    final ok = r != null && doneToday(kind) >= r.goal;
    if (habits.hDone(habit) != ok) await habits.setHabit(habit, ok);
  }

  double doneToday(String kind) => plans[kind]?.days[today] ?? 0;

  Future<void> create(String kind, String book, double goal, double start, double total) async {
    start = start.roundToDouble();
    plans[kind] = ReadingPlan(kind: kind, book: book, goal: goal, pos: start.clamp(1, total).toDouble(), total: total);
    await _save(kind);
  }

  Future<void> delete(String kind) async { plans.remove(kind); await _save(kind); }
  Future<void> edit(String kind, {String? book, double? goal, double? total}) async {
    final r = plans[kind]; if (r == null) return;
    if (book != null) r.book = book;
    if (goal != null) r.goal = goal;
    if (total != null) { r.total = total; if (r.pos > total + 1) r.pos = total; }
    await _save(kind);
  }

  Future<void> setPos(String kind, double pos) async {
    final r = plans[kind]; if (r == null) return;
    r.pos = pos.clamp(1, r.total).toDouble();
    await _save(kind);
  }

  /// dir = 1: قرأتُ هدف اليوم، -1: تراجع.
  /// [units] لتسجيل كمية مختلفة عن الهدف (مثل قراءة آيات إضافية).
  Future<void> read(String kind, int dir, [double? units]) async {
    final r = plans[kind]; if (r == null) return;
    final one = units ?? r.goal;
    final amt = one * dir;
    final cur = r.days[today] ?? 0;
    final real = dir > 0 ? amt : -(cur < one ? cur : one);
    r.days[today] = (cur + real).clamp(0, 9999).toDouble();
    r.pos += real;
    if (r.pos > r.total) { r.cyc++; r.pos = 1; }
    if (r.pos < 1) r.pos = 1;
    await _save(kind);
  }

  /// أيام متبقية لإتمام دورة بالهدف الحالي.
  int daysLeft(String kind) {
    final r = plans[kind]; if (r == null) return 0;
    return ((r.total - r.pos + 1) / r.goal).ceil();
  }

  /// آخر 7 أيام (الأقدم أولًا): هل قرأتَ فيه؟
  List<(String, bool)> last7(String kind) {
    final r = plans[kind];
    const names = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    final now = DateTime.now();
    return [
      for (var i = 6; i >= 0; i--)
        () {
          final d = now.subtract(Duration(days: i));
          return (names[d.weekday - 1], (r?.days[dayKey(d)] ?? 0) > 0);
        }()
    ];
  }

  String taskLabel(String kind) {
    final r = plans[kind];
    return r == null ? readingKinds[kind]! : '${readingKinds[kind]}: ${fmtUnits(r.goal, kind)} (${bookName(kind, r.book)})';
  }
}

