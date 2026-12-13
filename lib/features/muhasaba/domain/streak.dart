import 'models.dart';
import 'scoring.dart';

/// السلسلة: أيام ملتزمة متتالية (الدرجة ≥ العتبة).
/// - اليوم الحالي غير المكتمل لا يكسر السلسلة.
/// - يوم العذر الكامل يُتخطى (لا يُعدّ ولا يكسر).
/// - يوم واحد فائت مسموح في كل 7 أيام (قاعدة اليوم الاستثنائي).
/// - السلسلة تقرأ `committed` المحفوظ في اليوم، لا الدرجة المعاد حسابها، فتعديل الأوزان لا يغيّرها.
int muhasabaStreak(Map<String, DayRecord> days, DateTime today, {int maxLookback = 400}) {
  var n = 0;
  int? lastMissIdx;
  for (var i = 0; i < maxLookback; i++) {
    final d = DateTime(today.year, today.month, today.day - i);
    final r = days[_k(d)];
    if (r?.excusedDay == true) continue;
    if (r?.committed == true) {
      n++;
      continue;
    }
    if (i == 0) continue; // اليوم لسه ما خلصش
    if (lastMissIdx == null || i - lastMissIdx >= 7) {
      lastMissIdx = i;
      continue; // يوم مسموح
    }
    break;
  }
  return n;
}

String _k(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// هل اليوم «ملتزم» بهذه الدرجة؟
bool isCommitted(int? score, {int threshold = 60}) => score != null && score >= threshold;

/// يغلق اليوم: يحدد الدرجة والتزام اليوم (بند محسوب أو يوم عذر).
DayRecord closeDay(DayRecord d, {int threshold = 60, bool reviewed = true}) {
  final s = scoreDay(d);
  return d.copyWith(score: s, reviewed: reviewed || d.reviewed, accounted: s != null || d.excusedDay, committed: isCommitted(s, threshold: threshold));
}
