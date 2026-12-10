import 'package:flutter/material.dart' show Icons, IconData;
/// حالات الصلاة (اختيار واحد): (قيمة, نص). 1 وحدي، 2 لم أصلِّ، 3 قضاء بدون عذر، 4 جماعة، 5 جماعة في المسجد.
const List<(int, String, IconData)> prayerStatuses = [
  (2, 'لم أصلِّ', Icons.close_rounded),
  (3, 'قضاء بدون عذر', Icons.history_rounded),
  (1, 'صليت وحدي', Icons.person_rounded),
  (4, 'صليت في جماعة', Icons.groups_rounded),
  (5, 'جماعة في المسجد', Icons.mosque_rounded),
];

/// إضافات الفضل: (معرّف, نص).
const List<(String, String)> prayerExtras = [('row1', 'الصف الأول'), ('takbeer', 'أدركت تكبيرة الإحرام')];

/// درجات الخشوع (١–٥).
const List<String> khushooLabels = ['مشتّت', 'ضعيف', 'متوسط', 'جيد', 'حاضر القلب'];

/// السنن الرواتب: (معرّف, نص, الصلاة, عدد الركعات, مؤكدة؟)
const List<(String, String, String, int, bool)> rawatib = [
  ('fajr_b', 'ركعتا الفجر (قبل)', 'fajr', 2, true),
  ('dhuhr_b', '٤ ركعات قبل الظهر', 'dhuhr', 4, true),
  ('dhuhr_a', 'ركعتان بعد الظهر', 'dhuhr', 2, true),
  ('asr_b', '٤ ركعات قبل العصر (مستحبة)', 'asr', 4, false),
  ('mag_b', 'ركعتان قبل المغرب (مستحبة)', 'maghrib', 2, false),
  ('mag_a', 'ركعتان بعد المغرب', 'maghrib', 2, true),
  ('isha_b', 'ركعتان قبل العشاء (مستحبة)', 'isha', 2, false),
  ('isha_a', 'ركعتان بعد العشاء', 'isha', 2, true),
];

const List<int> duhaOptions = [2, 4, 8, 12];
const List<int> witrOptions = [1, 3, 5, 7, 9, 11];

/// خطط قيام الليل (الثالثة «قوي» هي الافتراضية).
class QiyamTier {
  final String name, desc;
  final int rak, pages, offset; // ركعات، صفحات، التذكير قبل الفجر بالدقائق
  final List<(String, String)> items;
  const QiyamTier(this.name, this.desc, this.rak, this.pages, this.offset, this.items);
}

const List<QiyamTier> qiyamTiers = [
  QiyamTier('خفيف', 'ركعتان بخشوع آخر الليل', 2, 0, 30, [('dua', 'دعاء بعد السجود')]),
  QiyamTier('متوسط', '٤ ركعات و٥ صفحات', 4, 5, 45, [('niyya', 'نويتُ القيام قبل النوم'), ('dua', 'دعاء بعد السجود')]),
  QiyamTier('قوي', '٨ ركعات و١٠ صفحات (نصف جزء) مع الثلث الأخير', 8, 10, 75, [
    ('niyya', 'نويتُ القيام قبل النوم (وضوء وسواك)'),
    ('open', 'افتتحتُ بركعتين خفيفتين ودعاء الاستفتاح'),
    ('sujud', 'سجدة طويلة بدعاء'),
    ('last3', 'دعاء في الثلث الأخير'),
    ('istighfar', 'استغفار بالأسحار (٧٠ مرة)'),
    ('witr', 'ختمتُ بالوتر'),
  ]),
  QiyamTier('احترافي', '١٢ ركعة وجزء كامل (٢٠ صفحة) وطول سجود', 12, 20, 120, [
    ('niyya', 'نويتُ القيام قبل النوم (وضوء وسواك)'),
    ('open', 'افتتحتُ بركعتين خفيفتين ودعاء الاستفتاح'),
    ('sujud', 'سجدة طويلة بدعاء'),
    ('last3', 'دعاء في الثلث الأخير'),
    ('istighfar', 'استغفار بالأسحار (٧٠ مرة)'),
    ('tadabbur', 'تدبّرتُ آيات الرحمة والعذاب'),
    ('sadaqa', 'صدقة سرّ'),
    ('witr', 'ختمتُ بالوتر'),
  ]),
];
