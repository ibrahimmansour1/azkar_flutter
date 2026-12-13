import 'library.dart';

/// بند داخل نسخة (بصمة): نسخة كاملة من بيانات البند ووزنه وقت الحفظ، فلا يتأثر بتغيّر المكتبة لاحقًا.
class VItem {
  final String id, name, desc;
  final Group group;
  final ItemType type;
  final Verify verify;
  final int target;
  final bool sensitive, custom, whiteDays;
  final String? parent; // معرّف الأساس لو هذا البند «ترقية» مطوية (بلا نقاط مستقلة)
  final String? seasonal;
  final List<int>? weekdays;
  final num rel; // الوزن النسبي (1–10) أو النقاط لو الوضع «مطلق»
  final int points; // النقاط بعد التوزيع (ترقيات: 0)
  const VItem({
    required this.id,
    required this.name,
    required this.desc,
    required this.group,
    required this.type,
    required this.verify,
    required this.target,
    required this.sensitive,
    required this.custom,
    required this.whiteDays,
    required this.rel,
    required this.points,
    this.parent,
    this.seasonal,
    this.weekdays,
  });

  bool get isUpgrade => parent != null;

  bool appliesOn(DateTime d) => specApplies(weekdays: weekdays, whiteDays: whiteDays, seasonal: seasonal, d: d);

  VItem copyWith({int? points, num? rel, String? parent, bool clearParent = false}) => VItem(
        id: id, name: name, desc: desc, group: group, type: type, verify: verify, target: target, sensitive: sensitive,
        custom: custom, whiteDays: whiteDays, rel: rel ?? this.rel, points: points ?? this.points,
        parent: clearParent ? null : (parent ?? this.parent), seasonal: seasonal, weekdays: weekdays,
      );

  factory VItem.fromSpec(ItemSpec s, {num? rel, int points = 0, String? parent, bool keepParent = false}) => VItem(
        id: s.id, name: s.name, desc: s.desc, group: s.group, type: s.type, verify: s.verify, target: s.target,
        sensitive: s.sensitive, custom: s.custom, whiteDays: s.whiteDays, rel: rel ?? s.weight, points: points,
        parent: keepParent ? s.parent : parent, seasonal: s.seasonal, weekdays: s.weekdays,
      );

  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'desc': desc, 'group': group.name, 'type': type.name, 'verify': verify.name, 'target': target,
        'sensitive': sensitive, 'custom': custom, 'white': whiteDays, 'rel': rel, 'points': points,
        if (parent != null) 'parent': parent,
        if (seasonal != null) 'seasonal': seasonal,
        if (weekdays != null) 'weekdays': weekdays,
      };

  static T _enum<T extends Enum>(List<T> v, String? n, T d) => v.firstWhere((e) => e.name == n, orElse: () => d);

  factory VItem.fromJson(Map<String, dynamic> j) => VItem(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        desc: j['desc'] as String? ?? '',
        group: _enum(Group.values, j['group'] as String?, Group.custom),
        type: _enum(ItemType.values, j['type'] as String?, ItemType.yesNo),
        verify: _enum(Verify.values, j['verify'] as String?, Verify.manual),
        target: (j['target'] as num?)?.toInt() ?? 1,
        sensitive: j['sensitive'] == true,
        custom: j['custom'] == true,
        whiteDays: j['white'] == true,
        rel: (j['rel'] as num?) ?? 1,
        points: (j['points'] as num?)?.toInt() ?? 0,
        parent: j['parent'] as String?,
        seasonal: j['seasonal'] as String?,
        weekdays: (j['weekdays'] as List?)?.map((e) => (e as num).toInt()).toList(),
      );
}

/// نسخة من مجموعة البنود تسري من تاريخ معيّن (ملحق §8).
class ItemSetVersion {
  final String id;
  final int createdAt;
  final String effectiveFrom; // yyyy-MM-dd
  final String presetKey; // basic|medium|advanced|ramadan|student|busy|custom
  final bool absolute; // وضع الوزن: false = نسبي، true = مطلق (نقاط)
  final List<VItem> items;
  final String note;
  const ItemSetVersion({
    required this.id,
    required this.createdAt,
    required this.effectiveFrom,
    required this.presetKey,
    required this.items,
    this.absolute = false,
    this.note = '',
  });

  /// البنود المستقلة (التي لها نقاط).
  List<VItem> get base => [for (final i in items) if (!i.isUpgrade) i];
  List<VItem> upgradesOf(String id) => [for (final i in items) if (i.parent == id) i];
  int get totalPoints => base.fold(0, (a, b) => a + b.points);

  Map<String, dynamic> toJson() => {
        'id': id, 'createdAt': createdAt, 'effectiveFrom': effectiveFrom, 'preset': presetKey, 'abs': absolute, 'note': note,
        'items': items.map((e) => e.toJson()).toList(),
      };

  factory ItemSetVersion.fromJson(Map<String, dynamic> j) => ItemSetVersion(
        id: j['id'] as String,
        createdAt: (j['createdAt'] as num?)?.toInt() ?? 0,
        effectiveFrom: j['effectiveFrom'] as String,
        presetKey: j['preset'] as String? ?? 'custom',
        absolute: j['abs'] == true,
        note: j['note'] as String? ?? '',
        items: [for (final e in (j['items'] as List? ?? const [])) VItem.fromJson(Map<String, dynamic>.from(e as Map))],
      );
}

/// ما سجّله المستخدم لبند في يوم.
class Entry {
  /// عدّاد/مدة: الكمية. نعم/لا ومبلغ: 1 أو 0. تقييم ذاتي: 1.0 / 0.6 / 0.3 / 0.
  final double v;
  final bool excused;
  final double? amount; // مبلغ الصدقة/المصروف للسياق فقط
  final Map<String, double> up; // قيم الترقيات (لبند الصلاة: عدد الفروض؛ غيره 0/1)
  const Entry({this.v = 0, this.excused = false, this.amount, this.up = const {}});

  Entry copyWith({double? v, bool? excused, double? amount, Map<String, double>? up}) =>
      Entry(v: v ?? this.v, excused: excused ?? this.excused, amount: amount ?? this.amount, up: up ?? this.up);

  Map<String, dynamic> toJson() => {'v': v, if (excused) 'x': true, if (amount != null) 'a': amount, if (up.isNotEmpty) 'up': up};
  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
        v: (j['v'] as num?)?.toDouble() ?? 0,
        excused: j['x'] == true,
        amount: (j['a'] as num?)?.toDouble(),
        up: {for (final e in (j['up'] as Map? ?? const {}).entries) e.key as String: (e.value as num).toDouble()},
      );
}

/// يوم محاسبة: بصمة البنود وقت أول فتح + ما سُجّل. الدرجة المحفوظة لا تتغير بتعديل الأوزان لاحقًا.
class DayRecord {
  final String date;
  final String versionId;
  final List<VItem> items; // البصمة
  final Map<String, Entry> entries;
  final bool reviewed; // أغلق اليوم بالمراجعة المسائية
  final bool excusedDay; // يوم عذر كامل (سفر/مرض): لا يكسر السلسلة ولا يُحسب
  final String note;
  final int? score; // محفوظ عند الإغلاق
  final bool accounted, committed;
  const DayRecord({
    required this.date,
    required this.versionId,
    required this.items,
    this.entries = const {},
    this.reviewed = false,
    this.excusedDay = false,
    this.note = '',
    this.score,
    this.accounted = false,
    this.committed = false,
  });

  DayRecord copyWith({
    Map<String, Entry>? entries, bool? reviewed, bool? excusedDay, String? note, int? score, bool? accounted, bool? committed,
  }) =>
      DayRecord(
        date: date, versionId: versionId, items: items, entries: entries ?? this.entries, reviewed: reviewed ?? this.reviewed,
        excusedDay: excusedDay ?? this.excusedDay, note: note ?? this.note, score: score ?? this.score,
        accounted: accounted ?? this.accounted, committed: committed ?? this.committed,
      );

  Map<String, dynamic> toJson() => {
        'date': date, 'versionId': versionId, 'reviewed': reviewed, 'excusedDay': excusedDay, 'note': note,
        'score': score, 'accounted': accounted, 'committed': committed,
        'items': items.map((e) => e.toJson()).toList(),
        'entries': entries.map((k, v) => MapEntry(k, v.toJson())),
      };

  factory DayRecord.fromJson(Map<String, dynamic> j) => DayRecord(
        date: j['date'] as String,
        versionId: j['versionId'] as String? ?? '',
        items: [for (final e in (j['items'] as List? ?? const [])) VItem.fromJson(Map<String, dynamic>.from(e as Map))],
        entries: {for (final e in (j['entries'] as Map? ?? const {}).entries) e.key as String: Entry.fromJson(Map<String, dynamic>.from(e.value as Map))},
        reviewed: j['reviewed'] == true,
        excusedDay: j['excusedDay'] == true,
        note: j['note'] as String? ?? '',
        score: (j['score'] as num?)?.toInt(),
        accounted: j['accounted'] == true,
        committed: j['committed'] == true,
      );
}
