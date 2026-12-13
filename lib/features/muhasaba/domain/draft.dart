import 'library.dart';
import 'models.dart';
import 'presets.dart';
import 'weights.dart';

const int kMaxActive = 20;

/// مسودة «تخصيص المحاسبة»: تُعدَّل لحظيًا ثم تُحفظ كنسخة جديدة. كلها دوال نقية (قيم ثابتة).
class Draft {
  final List<VItem> items;
  final bool absolute;
  final String presetKey;
  const Draft({required this.items, this.absolute = false, this.presetKey = 'custom'});

  static Draft empty() => const Draft(items: [], presetKey: 'custom');

  /// يبني مسودة من باقة. بنود الباقة مستقلة (للباقة نقاطها الخاصة).
  static Draft fromPreset(Preset p) {
    final specs = [for (final e in p.items) Library.of(e.$1)!];
    final rels = [for (final e in p.items) e.$2];
    final pts = distributeWeights(rels);
    return Draft(
      presetKey: p.key,
      items: [for (var i = 0; i < specs.length; i++) VItem.fromSpec(specs[i], rel: rels[i], points: pts[i])],
    );
  }

  static Draft fromVersion(ItemSetVersion v) => Draft(items: v.items, absolute: v.absolute, presetKey: v.presetKey);

  List<VItem> get base => [for (final i in items) if (!i.isUpgrade) i];
  int get activeCount => base.length;
  bool has(String id) => items.any((i) => i.id == id);
  VItem? find(String id) {
    for (final i in items) {
      if (i.id == id) return i;
    }
    return null;
  }

  int get total => base.fold(0, (a, b) => a + b.points);
  bool get balanced => total == 100;
  int get diff => 100 - total;
  bool get canAdd => activeCount < kMaxActive;
  bool get tooMany => activeCount > 10; // «الأفضل 7–10 بنود»

  /// بنود تتجاوز 40٪ من الدرجة (تنبيه لا منع).
  List<VItem> get heavy {
    final t = total;
    if (t == 0) return const [];
    return [for (final i in base) if (i.points * 100 / t > 40) i];
  }

  Draft _with(List<VItem> items, {bool? absolute, bool markCustom = true}) {
    final abs = absolute ?? this.absolute;
    final b = [for (final i in items) if (!i.isUpgrade) i];
    List<VItem> out = items;
    if (!abs && b.isNotEmpty) {
      final pts = distributeWeights([for (final i in b) i.rel]);
      final byId = {for (var k = 0; k < b.length; k++) b[k].id: pts[k]};
      out = [for (final i in items) i.isUpgrade ? i.copyWith(points: 0) : i.copyWith(points: byId[i.id]!)];
    }
    return Draft(items: out, absolute: abs, presetKey: markCustom ? 'custom' : presetKey);
  }

  /// تشغيل/إيقاف بند من المكتبة. الإيقاف يزيل ترقياته. التشغيل يتجاهل لو وصل الحد الأقصى.
  Draft toggle(ItemSpec s) {
    if (has(s.id)) {
      return _with([for (final i in items) if (i.id != s.id && i.parent != s.id) i]);
    }
    if (!canAdd && !s.isUpgrade) return this;
    if (s.isUpgrade) return toggleUpgrade(s);
    final it = VItem.fromSpec(s, rel: s.weight, points: absolute ? s.weight : 0);
    return _with([...items, it]);
  }

  /// ترقية تُطوى تحت أساسها (لو الأساس غير موجود لا تُضاف).
  Draft toggleUpgrade(ItemSpec u) {
    final p = u.parent;
    if (p == null || !has(p)) return this;
    if (has(u.id)) return _with([for (final i in items) if (i.id != u.id) i]);
    return _with([...items, VItem.fromSpec(u, rel: u.weight, points: 0, parent: p)]);
  }

  /// «خليه بند مستقل»: الترقية تصير بندًا بوزنها الكامل (التطبيق يحذّر في الواجهة أن الصلاة ستُحسب مرتين).
  Draft makeStandalone(String id) {
    final i = find(id);
    if (i == null || !i.isUpgrade) return this;
    return _with([for (final x in items) x.id == id ? x.copyWith(clearParent: true, points: absolute ? x.rel.round().clamp(1, 40) : 0) : x]);
  }

  Draft setRel(String id, num rel) {
    if (rel <= 0) return this;
    return _with([for (final i in items) i.id == id ? i.copyWith(rel: rel.clamp(1, 10)) : i]);
  }

  Draft setPoints(String id, int pts) =>
      _with([for (final i in items) i.id == id ? i.copyWith(points: pts.clamp(0, 100)) : i], absolute: true);

  Draft setAbsolute(bool abs) {
    if (abs == absolute) return this;
    if (abs) {
      // نثبّت النقاط الحالية كنقاط يدوية
      return Draft(items: items, absolute: true, presetKey: presetKey);
    }
    // العودة للنسبي: النقاط الحالية تصير الأوزان النسبية
    final scaled = [for (final i in items) i.isUpgrade ? i : i.copyWith(rel: i.points <= 0 ? 1 : i.points)];
    return _with(scaled, absolute: false, markCustom: false);
  }

  /// «وزّع الفرق / وزّع تلقائي»: يعيد توزيع النقاط على 100 بنفس نسبها الحالية.
  Draft redistribute() {
    final b = base;
    if (b.isEmpty) return this;
    final pts = distributeWeights([for (final i in b) i.points <= 0 ? 1 : i.points]);
    final byId = {for (var k = 0; k < b.length; k++) b[k].id: pts[k]};
    return Draft(items: [for (final i in items) i.isUpgrade ? i : i.copyWith(points: byId[i.id]!)], absolute: absolute, presetKey: presetKey);
  }

  Draft addCustom(ItemSpec s) => has(s.id) ? this : toggle(s);

  ItemSetVersion toVersion({required String id, required String effectiveFrom, required int createdAt, String note = ''}) =>
      ItemSetVersion(id: id, createdAt: createdAt, effectiveFrom: effectiveFrom, presetKey: presetKey, absolute: absolute, items: items, note: note);
}
