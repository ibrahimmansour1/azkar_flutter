/// نقاط المكافآت وعقوبات النفس. كلها اختيارية ومن اختيار المستخدم، ولا تُطبَّق على البنود الحسّاسة.
enum ConsKind { reward, penalty }

/// ما يفعله التطبيق عند قبول البند (غير التذكير): حجب فئة لمدة، أو فكّ الحجب ليوم.
enum ConsAction { none, blockCats, unblockDay }

class Consequence {
  final String id;
  final ConsKind kind;
  final String title;
  final int cost; // للمكافآت: نقاط الاسترداد
  final ConsAction action;
  final List<String> cats; // لـ blockCats
  final int minutes;
  final bool enabled;
  const Consequence({
    required this.id,
    required this.kind,
    required this.title,
    this.cost = 0,
    this.action = ConsAction.none,
    this.cats = const [],
    this.minutes = 60,
    this.enabled = true,
  });

  Consequence copyWith({String? title, int? cost, bool? enabled, int? minutes}) => Consequence(
        id: id, kind: kind, title: title ?? this.title, cost: cost ?? this.cost, action: action, cats: cats,
        minutes: minutes ?? this.minutes, enabled: enabled ?? this.enabled,
      );

  Map<String, dynamic> toJson() => {
        'id': id, 'kind': kind.name, 'title': title, 'cost': cost, 'action': action.name, 'cats': cats, 'minutes': minutes, 'on': enabled,
      };
  factory Consequence.fromJson(Map<String, dynamic> j) => Consequence(
        id: j['id'] as String,
        kind: ConsKind.values.firstWhere((e) => e.name == j['kind'], orElse: () => ConsKind.reward),
        title: j['title'] as String? ?? '',
        cost: (j['cost'] as num?)?.toInt() ?? 0,
        action: ConsAction.values.firstWhere((e) => e.name == j['action'], orElse: () => ConsAction.none),
        cats: [for (final c in (j['cats'] as List? ?? const [])) '$c'],
        minutes: (j['minutes'] as num?)?.toInt() ?? 60,
        enabled: j['on'] != false,
      );
}

const List<Consequence> kDefaultConsequences = [
  Consequence(id: 'r_hobby', kind: ConsKind.reward, title: 'نص ساعة لهواية تحبها', cost: 20),
  Consequence(id: 'r_treat', kind: ConsKind.reward, title: 'حاجة حلوة أو قهوة تحبها', cost: 15),
  Consequence(id: 'r_book', kind: ConsKind.reward, title: 'ساعة قراءة في كتاب بتحبه', cost: 15),
  Consequence(id: 'r_unblock', kind: ConsKind.reward, title: 'يوم راحة من الحجب', cost: 40, action: ConsAction.unblockDay),
  Consequence(id: 'r_outing', kind: ConsKind.reward, title: 'خروجة مع حد بتحبه', cost: 60),
  Consequence(id: 'p_sadaqa', kind: ConsKind.penalty, title: 'صدقة صغيرة بنيّة التوبة'),
  Consequence(id: 'p_istighfar', kind: ConsKind.penalty, title: 'ركعتان واستغفار 33 مرة'),
  Consequence(id: 'p_pages', kind: ConsKind.penalty, title: 'صفحتان قرآن زيادة على وردك'),
  Consequence(id: 'p_block', kind: ConsKind.penalty, title: 'ساعة بدون تطبيقات الترفيه', action: ConsAction.blockCats, cats: ['social', 'video', 'games']),
];

enum PendingStatus { pending, done, waived }

/// عقوبة اختارها المستخدم لنفسه وتنتظر منه. «مش قادر النهارده» تُسقِطها بلا لوم ولا خصم.
class PendingConsequence {
  final String id; // = date
  final String date, consId, title;
  final PendingStatus status;
  const PendingConsequence({required this.id, required this.date, required this.consId, required this.title, this.status = PendingStatus.pending});

  PendingConsequence withStatus(PendingStatus s) => PendingConsequence(id: id, date: date, consId: consId, title: title, status: s);
  Map<String, dynamic> toJson() => {'id': id, 'date': date, 'cons': consId, 'title': title, 'status': status.name};
  factory PendingConsequence.fromJson(Map<String, dynamic> j) => PendingConsequence(
        id: j['id'] as String,
        date: j['date'] as String,
        consId: j['cons'] as String,
        title: j['title'] as String? ?? '',
        status: PendingStatus.values.firstWhere((e) => e.name == j['status'], orElse: () => PendingStatus.pending),
      );
}

/// نقاط المكافآت لدرجة اليوم: لا شيء تحت العتبة.
int pointsForDay(int? score, {int threshold = 60}) => (score == null || score < threshold) ? 0 : (score / 10).round();

const Map<int, int> kStreakBonus = {3: 5, 7: 20, 14: 40, 30: 100, 100: 300};

/// مكافأة بلوغ السلسلة رقمًا محددًا (مرة لكل رقم).
int streakBonus(int streak) => kStreakBonus[streak] ?? 0;

/// هل تُفعَّل عقوبة؟ فقط لو المستخدم فعّلها، واليوم له تسجيل، والدرجة تحت عتبة العقوبة.
bool shouldPenalize({required bool enabled, required int? score, required bool hadEntries, int below = 40}) =>
    enabled && hadEntries && score != null && score < below;

/// اختيار عقوبة بالتناوب (حتى لا تتكرر نفسها كل مرة).
Consequence? pickPenalty(List<Consequence> all, int rotation) {
  final p = [for (final c in all) if (c.kind == ConsKind.penalty && c.enabled) c];
  if (p.isEmpty) return null;
  return p[rotation.abs() % p.length];
}

/// جملة نهاية اليوم بنبرة هادئة (بدون لوم ولا مقارنة).
String dayMessage(int? score, {bool excused = false}) {
  if (excused) return 'يوم عذر. الراحة مقبولة، وبكرة نبدأ من جديد.';
  if (score == null) return 'مفيش بنود النهارده.';
  if (score >= 85) return 'ما شاء الله. يوم طيّب، الله يتقبّل.';
  if (score >= 60) return 'يوم كويس. خطوة بخطوة.';
  if (score >= 40) return 'يوم عادي. بكرة فرصة جديدة.';
  return 'يوم تقيل، ولا يهمك. الباب مفتوح. تحب نخفّف البنود شوية؟';
}
