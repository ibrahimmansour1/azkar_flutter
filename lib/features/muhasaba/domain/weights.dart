/// توزيع الأوزان النسبية على 100 نقطة بالضبط (طريقة أكبر باقٍ)، وحساب درجة اليوم. بلا Flutter ولا I/O.

const int kDayPoints = 100;
const int kMinItemPoints = 1;
const int kMaxItemPoints = 40;

/// يحوّل أوزانًا نسبية (أي أعداد موجبة) إلى نقاط صحيحة مجموعها 100 تمامًا.
/// الحد الأدنى نقطة، والأقصى 40 (يخفّ تلقائيًا لو العناصر أقل من 3 حتى يبقى الـ100 ممكنًا).
List<int> distributeWeights(List<num> weights) {
  final n = weights.length;
  if (n == 0) return const [];
  if (weights.any((w) => w <= 0)) throw ArgumentError('weights must be positive');
  if (n > kDayPoints) throw ArgumentError('too many items');

  final cap = n * kMaxItemPoints >= kDayPoints ? kMaxItemPoints : (kDayPoints / n).ceil();
  final fixed = <int, int>{}; // index -> points
  var free = [for (var i = 0; i < n; i++) i];

  // water-filling: ثبّت من تجاوز السقف أو نزل عن الأدنى ثم أعد التوزيع على الباقي
  while (true) {
    final remaining = kDayPoints - fixed.values.fold<int>(0, (a, b) => a + b);
    final sum = free.fold<double>(0, (a, i) => a + weights[i]);
    var changed = false;
    for (final i in List<int>.from(free)) {
      final share = remaining * weights[i] / sum;
      if (share > cap) {
        fixed[i] = cap; free.remove(i); changed = true;
      } else if (share < kMinItemPoints) {
        fixed[i] = kMinItemPoints; free.remove(i); changed = true;
      }
    }
    if (!changed || free.isEmpty) break;
  }

  final out = List<int>.filled(n, 0);
  fixed.forEach((i, p) => out[i] = p);
  if (free.isEmpty) return _fixTotal(out, weights, cap);

  final remaining = kDayPoints - fixed.values.fold<int>(0, (a, b) => a + b);
  final sum = free.fold<double>(0, (a, i) => a + weights[i]);
  final exact = {for (final i in free) i: remaining * weights[i] / sum};
  var given = 0;
  for (final i in free) { out[i] = exact[i]!.floor(); given += out[i]; }
  final order = List<int>.from(free)
    ..sort((a, b) {
      final fa = exact[a]! - exact[a]!.floor(), fb = exact[b]! - exact[b]!.floor();
      final c = fb.compareTo(fa);
      return c != 0 ? c : a.compareTo(b);
    });
  var left = remaining - given;
  for (var k = 0; left > 0; k = (k + 1) % order.length) {
    if (out[order[k]] < cap) { out[order[k]]++; left--; }
  }
  return _fixTotal(out, weights, cap);
}

/// حماية أخيرة: لو بقي فرق (حالات حدّية بعد التثبيت) نصحّحه على أكبر/أصغر وزن ضمن الحدود.
List<int> _fixTotal(List<int> out, List<num> w, int cap) {
  var diff = kDayPoints - out.fold<int>(0, (a, b) => a + b);
  final idx = [for (var i = 0; i < out.length; i++) i]..sort((a, b) => w[b].compareTo(w[a]));
  var guard = 0;
  while (diff != 0 && guard++ < 1000) {
    for (final i in diff > 0 ? idx : idx.reversed) {
      if (diff > 0 && out[i] < cap) { out[i]++; diff--; }
      else if (diff < 0 && out[i] > kMinItemPoints) { out[i]--; diff++; }
      if (diff == 0) break;
    }
  }
  return out;
}

/// بند يوم واحد كما في بصمة اليوم: وزنه ومقدار إنجازه (0..1) وهل هو معذور.
class ScoredItem {
  final num weight;
  final double done;
  final bool excused;
  const ScoredItem({required this.weight, required this.done, this.excused = false});
}

/// درجة اليوم 0..100. البنود المعذورة تخرج من المقام. لا بنود فعّالة = 0.
int dayScore(List<ScoredItem> items) {
  final active = items.where((e) => !e.excused).toList();
  final denom = active.fold<double>(0, (a, e) => a + e.weight);
  if (denom <= 0) return 0;
  final got = active.fold<double>(0, (a, e) => a + e.weight * e.done.clamp(0.0, 1.0));
  return (got / denom * 100).round().clamp(0, 100);
}
