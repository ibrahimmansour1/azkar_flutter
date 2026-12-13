/// الباقات الجاهزة (ملحق §5). الأوزان نسبية؛ التحويل لـ100 عبر [distributeWeights].
class Preset {
  final String key, name, forWhom;
  final String? warning;
  final List<(String id, num weight)> items;
  const Preset(this.key, this.name, this.forWhom, this.items, {this.warning});
}

const List<Preset> kPresets = [
  Preset('basic', 'أساسي', 'أول أسبوعين، أو حد عايز يبدأ بحاجة صغيرة يقدر عليها.', [
    ('prayers_5', 10), ('quran_wird', 7), ('adhkar_morning', 4), ('adhkar_evening', 4), ('sadaqa', 3), ('good_character', 4),
  ]),
  Preset('medium', 'متوسط', 'الافتراضي لأول تشغيل. متوازن بين العبادة والخلق والحياة.', [
    ('prayers_5', 30), ('quran_wird', 15), ('adhkar_morning', 8), ('adhkar_evening', 8), ('adhkar_sleep', 4), ('fast_sunnah', 8),
    ('sadaqa', 7), ('parents_birr', 6), ('good_character', 6), ('early_sleep', 4), ('less_phone', 4),
  ]),
  Preset('advanced', 'متقدّم', 'حد استقر على المتوسط شهرين وعايز يزوّد.', [
    ('prayers_5', 10), ('pray_mosque', 6), ('rawatib', 4), ('witr', 3), ('qiyam', 5), ('quran_wird', 7), ('hifz_review', 4),
    ('adhkar_morning', 3), ('adhkar_evening', 3), ('adhkar_sleep', 2), ('fast_sunnah', 3), ('sadaqa', 3), ('parents_birr', 3),
    ('good_character', 3), ('no_gheebah', 3), ('early_sleep', 2), ('less_phone', 2), ('exercise', 2), ('lecture_attend', 2),
  ], warning: '19 بند كتير. جرّبهم أسبوع، ولو حسّيت إنك بتجري ورا اليوم، ارجع للمتوسط.'),
  Preset('ramadan', 'رمضان', 'باقة موسمية: بتترشّح أول رمضان، وبترجع لبنودك السابقة بعد العيد.', [
    ('prayers_5', 10), ('ramadan_fast', 10), ('ramadan_qiyam', 8), ('quran_wird', 8), ('adhkar_morning', 3), ('adhkar_evening', 3),
    ('sadaqa', 4), ('feed_fasting', 3), ('feed_poor', 2), ('dua_iftar', 3), ('no_gheebah', 3), ('no_phone_iftar', 2),
  ]),
  Preset('student', 'طالب علم', 'طالب في امتحانات أو فترة تعلّم مكثّف.', [
    ('prayers_5', 10), ('quran_wird', 6), ('adhkar_morning', 3), ('adhkar_evening', 3), ('lecture_attend', 6), ('study_course', 8),
    ('hifz_review', 5), ('book_read', 4), ('hifz_new', 4), ('no_phone_study', 3), ('early_sleep', 2), ('exercise', 2),
  ]),
  Preset('busy', 'موظف مشغول', 'يومك زحمة. كل بند بيتسجل في أقل من 30 ثانية.', [
    ('prayers_5', 10), ('quran_wird', 6), ('adhkar_morning', 4), ('adhkar_evening', 4), ('dhikr_road', 3), ('sadaqa', 3),
    ('parents_call', 4), ('good_character', 5), ('main_task', 4), ('less_phone', 3),
  ]),
];

Preset? presetByKey(String k) {
  for (final p in kPresets) {
    if (p.key == k) return p;
  }
  return null;
}

const String kDefaultPreset = 'medium';
