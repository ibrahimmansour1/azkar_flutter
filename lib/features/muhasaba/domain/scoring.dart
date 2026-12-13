import 'models.dart';
import 'library.dart';

/// مستويات التقييم الذاتي (لا يوجد «صفر» صادم في البنود الحسّاسة).
const double kRateFull = 1.0, kRateMid = 0.6, kRateLow = 0.3;

/// حصة الترقيات من درجة البند الأساسي (ملحق §4: بحد أقصى 20٪).
const double kUpgradeShare = 0.2;

/// نسبة إنجاز بند (0..1) من قيمته. الترقيات (إن وُجدت) تُحسب جوّا الأساس.
double itemFraction(VItem it, Entry? e, List<VItem> upgrades) {
  if (e == null) return 0;
  double base;
  switch (it.type) {
    case ItemType.count:
    case ItemType.duration:
      base = (e.v / (it.target <= 0 ? 1 : it.target)).clamp(0, 1).toDouble();
      break;
    case ItemType.yesNo:
    case ItemType.amount:
      base = e.v >= 1 ? 1 : 0;
      break;
    case ItemType.selfRating:
      base = e.v.clamp(0, 1).toDouble();
      break;
  }
  if (upgrades.isEmpty) return base;
  // بند الصلاة: ترقية = عدد الفروض (من 5)؛ غيره 0/1. الأساس 80٪ والترقيات 20٪ مقسومة بالتساوي.
  double sum = 0;
  for (final u in upgrades) {
    final v = e.up[u.id] ?? 0;
    final denom = it.type == ItemType.count ? (it.target <= 0 ? 1 : it.target) : 1;
    sum += (v / denom).clamp(0, 1);
  }
  final bonus = sum / upgrades.length;
  return (1 - kUpgradeShare) * base + kUpgradeShare * bonus;
}

/// درجة اليوم (0..100) من بصمة اليوم. null لو لا يوجد بند منطبق.
/// المقام = مجموع نقاط البنود المنطبقة اليوم غير المعذورة، فاليوم الكامل = 100 دائمًا.
int? scoreDay(DayRecord d) {
  if (d.excusedDay) return null;
  final date = kdateOf(d.date);
  var num = 0.0, den = 0.0;
  for (final it in d.items) {
    if (it.isUpgrade || !it.appliesOn(date)) continue;
    final e = d.entries[it.id];
    if (e?.excused == true) continue;
    final w = it.points.toDouble();
    if (w <= 0) continue;
    den += w;
    num += w * itemFraction(it, e, [for (final u in d.items) if (u.parent == it.id) u]);
  }
  if (den == 0) return null;
  return (num / den * 100).round();
}

DateTime kdateOf(String k) {
  final p = k.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

/// بنود اليوم المنطبقة (بدون ترقيات).
List<VItem> activeItems(DayRecord d) {
  final date = kdateOf(d.date);
  return [for (final it in d.items) if (!it.isUpgrade && it.appliesOn(date)) it];
}
