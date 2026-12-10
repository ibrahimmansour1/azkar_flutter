/// إعدادات مركزية قابلة للتعديل: قيم نقاط الخبرة والمستويات وعتبات النمو. لا قيم موزعة في الشاشات.
class XpConfig {
  static const dailyLog = 5;
  static const cleanDay = 20;
  static const resistance = 15;
  static const replacement = 10;
  static const dailyMission = 15;
  static const weeklyMission = 40;
  static const weeklyReview = 25;
  static const safetyPlan = 20;
  static const resume = 10;
  static const stageDone = {1: 100, 2: 300, 3: 600};
}

class HbLevel {
  final int no, xp;
  final String name, desc;
  const HbLevel(this.no, this.name, this.xp, this.desc);
}

/// ثمانية مستويات تدريجية. لا حكم ديني: مقياس التزام بالبرنامج فقط.
const hbLevels = <HbLevel>[
  HbLevel(1, 'البداية', 0, 'أول خطوة في الطريق.'),
  HbLevel(2, 'الوعي', 100, 'بدأت تلاحظ ما يحدث.'),
  HbLevel(3, 'الإرادة', 300, 'قرارك صار أوضح.'),
  HbLevel(4, 'المقاومة', 600, 'تعلمت أن تعبر اللحظة.'),
  HbLevel(5, 'الاستمرار', 1000, 'العادة الجديدة تتشكل.'),
  HbLevel(6, 'الثبات', 1600, 'خطواتك أصبحت أثبت.'),
  HbLevel(7, 'التوازن', 2400, 'حياتك البديلة تستقر.'),
  HbLevel(8, 'الاستقلال', 3500, 'تحتاج التطبيق أقل فأقل.'),
];

HbLevel levelForXp(int xp) => hbLevels.lastWhere((l) => xp >= l.xp, orElse: () => hbLevels.first);
HbLevel? nextLevel(int xp) { for (final l in hbLevels) { if (xp < l.xp) return l; } return null; }

/// عتبات نقاط النمو لمراحل الشجرة الثمانية (النقاط لا تنقص أبدًا).
const treeThresholds = [0, 1, 4, 9, 16, 28, 45, 70];
const treeStageNames = ['بذرة', 'بداية الجذور', 'نبتة صغيرة', 'ظهور الأوراق', 'شجرة فتية', 'شجرة قوية', 'شجرة مكتملة النمو', 'شجرة مثمرة'];

const milestoneDays = [1, 3, 7, 14, 30, 60, 90];

class AchDef {
  final String id, group, title, desc;
  const AchDef(this.id, this.group, this.title, this.desc);
}

const achievementDefs = <AchDef>[
  AchDef('first_step', 'البداية', 'أول خطوة', 'بدأت رحلتك.'),
  AchDef('first_clean', 'البداية', 'أول يوم ناجح', 'سجلت أول يوم ناجح.'),
  AchDef('first_alt', 'البداية', 'أول بديل عملي', 'نفذت أول بديل.'),
  AchDef('first_resist', 'البداية', 'أول مقاومة', 'عبرت أول لحظة إلحاح.'),
  AchDef('d7', 'الاستمرار', 'سبعة أيام من التقدم', 'سبعة أيام ناجحة.'),
  AchDef('d14', 'الاستمرار', 'أربعة عشر يومًا', 'أربعة عشر يومًا ناجحًا.'),
  AchDef('d30', 'الاستمرار', 'ثلاثون يومًا', 'ثلاثون يومًا ناجحًا.'),
  AchDef('d60', 'الاستمرار', 'ستون يومًا', 'ستون يومًا ناجحًا.'),
  AchDef('d90', 'الاستمرار', 'تسعون يومًا', 'تسعون يومًا ناجحًا.'),
  AchDef('r5', 'المقاومة', 'خمس لحظات مقاومة', 'خمس لحظات مقاومة مؤكدة.'),
  AchDef('r10', 'المقاومة', 'عشر لحظات مقاومة', 'عشر لحظات مقاومة مؤكدة.'),
  AchDef('r25', 'المقاومة', 'خمس وعشرون لحظة', 'خمس وعشرون لحظة مقاومة.'),
  AchDef('r50', 'المقاومة', 'خمسون لحظة', 'خمسون لحظة مقاومة.'),
  AchDef('trigger_found', 'الوعي', 'اكتشاف محفز متكرر', 'ظهر لك نمط متكرر.'),
  AchDef('ifthen_plan', 'الوعي', 'خطة للمواقف الصعبة', 'جهزت خطة إذا حدث، فسأفعل.'),
  AchDef('alts5', 'الوعي', 'تجربة خمسة بدائل', 'جربت خمسة بدائل مختلفة.'),
  AchDef('weekly_review', 'الوعي', 'مراجعة أسبوعية', 'أتممت أول مراجعة أسبوعية.'),
  AchDef('fresh_start', 'العودة', 'بداية متجددة', 'عدت إلى الطريق بعد تعثر.'),
  AchDef('resume', 'العودة', 'استئناف الرحلة', 'استأنفت بعد انقطاع.'),
  AchDef('return_plan', 'العودة', 'تنفيذ خطة العودة', 'أتممت خطة العودة.'),
  AchDef('stage1', 'إكمال الرحلة', 'إتمام التأسيس', 'أتممت المرحلة الأولى.'),
  AchDef('stage2', 'إكمال الرحلة', 'إتمام الثبات', 'أتممت المرحلة الثانية.'),
  AchDef('stage3', 'إكمال الرحلة', 'إتمام التحرر', 'أتممت المرحلة الثالثة.'),
];
