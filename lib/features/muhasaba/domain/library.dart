import 'library_data.dart';

/// مجموعات المكتبة الاثنتا عشرة + «مخصص».
enum Group { prayers, quran, dhikr, fasting, charity, kinship, character, time, health, knowledge, dua, avoid, custom }

extension GroupX on Group {
  String get title => const [
        'الصلوات', 'القرآن والورد', 'الذكر', 'الصيام', 'الصدقة والمال', 'بِر وصلة رحم',
        'حُسن الخُلق', 'الوقت والانضباط', 'الصحة والرياضة', 'طلب العلم', 'الدعاء والخلوة', 'تجنّب المحرمات', 'مخصص',
      ][index];
}

enum ItemType { count, yesNo, duration, amount, selfRating }
enum Verify { auto, autoConfirm, manual }

extension ItemTypeX on ItemType {
  String get title => const ['عدّاد', 'نعم / لا', 'مدة', 'مبلغ', 'تقييم ذاتي'][index];
}

/// بند في المكتبة (ثابت أو مخصص). الوزن 1–10 نسبي، لا نقاط.
class ItemSpec {
  final String id;
  final Group group;
  final String name, desc;
  final int weight;
  final Verify verify;
  final ItemType type;
  final int target; // الهدف للعدّاد/المدة (دقائق)
  final String? parent; // لو ترقية: معرّف البند الأساسي
  final bool sensitive, isCore;
  final String? seasonal; // ramadan | occasions
  final List<int>? weekdays; // 1=الاثنين … 7=الأحد (DateTime.weekday)
  final bool whiteDays; // 13–15 هجري
  final bool custom;
  const ItemSpec({
    required this.id,
    required this.group,
    required this.name,
    required this.desc,
    required this.weight,
    required this.verify,
    required this.type,
    this.target = 1,
    this.parent,
    this.sensitive = false,
    this.isCore = false,
    this.seasonal,
    this.weekdays,
    this.whiteDays = false,
    this.custom = false,
  });

  bool get isUpgrade => parent != null;

  /// يظهر في هذا التاريخ؟ (الأيام المحددة/البيض/الموسمي). غير المنطبق يخرج من مقام اليوم.
  bool appliesOn(DateTime d) => specApplies(weekdays: weekdays, whiteDays: whiteDays, seasonal: seasonal, d: d);
}

bool specApplies({List<int>? weekdays, bool whiteDays = false, String? seasonal, required DateTime d}) {
  if (weekdays != null && weekdays.isNotEmpty && !weekdays.contains(d.weekday)) return false;
  if (whiteDays || seasonal != null) {
    final h = hijriOf(d);
    if (whiteDays && !(h.d >= 13 && h.d <= 15)) return false;
    if (seasonal == 'ramadan' && h.m != 9) return false;
    if (seasonal == 'occasions' && !((h.m == 12 && h.d <= 9) || (h.m == 1 && (h.d == 9 || h.d == 10)))) return false;
  }
  return true;
}

class Hijri {
  final int y, m, d;
  const Hijri(this.y, this.m, this.d);
  @override
  String toString() => '$y-$m-$d';
}

/// تحويل ميلادي ← هجري (خوارزمية الجدولي «الكويتي»؛ قد يفرق يومًا عن الرؤية).
Hijri hijriOf(DateTime g) {
  final y = g.year, m = g.month, dd = g.day;
  int a = ((14 - m) / 12).floor();
  int yy = y + 4800 - a;
  int mm = m + 12 * a - 3;
  int jd = dd + ((153 * mm + 2) / 5).floor() + 365 * yy + (yy / 4).floor() - (yy / 100).floor() + (yy / 400).floor() - 32045;
  int l = jd - 1948440 + 10632;
  int n = ((l - 1) / 10631).floor();
  l = l - 10631 * n + 354;
  int j = ((10985 - l) / 5316).floor() * ((50 * l) / 17719).floor() + (l / 5670).floor() * ((43 * l) / 15238).floor();
  l = l - ((30 - j) / 15).floor() * ((17719 * j) / 50).floor() - (j / 16).floor() * ((15238 * j) / 43).floor() + 29;
  int hm = ((24 * l) / 709).floor();
  int hd = l - ((709 * hm) / 24).floor();
  int hy = 30 * n + j - 30;
  return Hijri(hy, hm, hd);
}

/// بنود يضيفها التطبيق (تظهر في الباقات ولا تُعدّ من الـ79).
const List<ItemSpec> kExtras = [
  ItemSpec(id: 'ramadan_fast', group: Group.fasting, name: 'صيام رمضان', desc: 'يتحول لمعذور تلقائيًا في أيام العذر (يخرج من المقام ولا ينزل صفر)', weight: 10, verify: Verify.manual, type: ItemType.yesNo, seasonal: 'ramadan'),
  ItemSpec(id: 'ramadan_qiyam', group: Group.prayers, name: 'قيام الليل / التراويح', desc: 'تُقاس بالليالي لا بعدد الركعات', weight: 8, verify: Verify.manual, type: ItemType.yesNo, seasonal: 'ramadan'),
  ItemSpec(id: 'dua_iftar', group: Group.dua, name: 'الدعاء قبل الفطر', desc: 'دقيقتان دعاء قبل الأذان', weight: 3, verify: Verify.manual, type: ItemType.yesNo, seasonal: 'ramadan'),
  ItemSpec(id: 'no_phone_iftar', group: Group.time, name: 'ترك الموبايل بعد الفطار', desc: 'ساعة بعد الفطار بلا موبايل', weight: 2, verify: Verify.manual, type: ItemType.yesNo, seasonal: 'ramadan'),
  ItemSpec(id: 'no_phone_study', group: Group.time, name: 'ترك الموبايل أثناء المذاكرة', desc: 'ساعة المذاكرة من غير موبايل', weight: 3, verify: Verify.manual, type: ItemType.yesNo, parent: 'study_course'),
  ItemSpec(id: 'dhikr_road', group: Group.dhikr, name: 'ذكر أثناء الطريق', desc: 'أذكار تمشي بيها من غير ما تقف — عدّاد بيشتغل وانت ماشي', weight: 3, verify: Verify.manual, type: ItemType.count, target: 100),
];

class Library {
  static final List<ItemSpec> all = [...kLibrary, ...kExtras];
  static final Map<String, ItemSpec> byId = {for (final i in all) i.id: i};
  static ItemSpec? of(String id) => byId[id];

  /// الترقيات التابعة لبند أساسي.
  static List<ItemSpec> upgradesOf(String parentId) => [for (final i in all) if (i.parent == parentId) i];

  /// بنود المكتبة المستقلة (الترقيات تظهر مطوية تحت أساسها).
  static List<ItemSpec> byGroup(Group g, {bool includeUpgrades = false}) =>
      [for (final i in all) if (i.group == g && (includeUpgrades || !i.isUpgrade)) i];

  static int get count => kLibrary.length;
}
