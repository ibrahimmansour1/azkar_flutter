

/// نوع مهمة الورد المرتبطة بصلاة.
const Map<String, String> wirdKinds = {
  'wird': 'ورد القرآن (صفحات)',
  'review': 'مراجعة محفوظ (من خطة)',
  'hifz': 'حفظ جديد (من خطة)',
  'ayat': 'مراجعة آيات محددة',
  'surah': 'قراءة سورة',
  'tafsir': 'ورد التفسير',
  'riyad': 'ورد رياض الصالحين',
  'dhikr': 'أذكار ودعاء',
  'custom': 'عادة أو مهمة أخرى',
};

/// مهمة ورد مرتبطة بوقت صلاة: قبلها أو بعدها بعدد دقائق.
class PrayerTask {
  final int id;
  String prayer; // fajr | dhuhr | asr | maghrib | isha
  bool after; // true = بعد الصلاة، false = قبلها
  int offset; // دقائق
  String kind, title;
  double pages;
  int? trackId, surah;
  bool on;
  PrayerTask({
    required this.id, required this.prayer, this.after = true, this.offset = 5, required this.kind, this.title = '',
    this.pages = 1, this.trackId, this.surah, this.on = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id, 'prayer': prayer, 'after': after, 'offset': offset, 'kind': kind, 'title': title,
        'pages': pages, 'trackId': trackId, 'surah': surah, 'on': on,
      };

  factory PrayerTask.fromJson(Map j) => PrayerTask(
        id: (j['id'] as num).toInt(), prayer: j['prayer'] as String, after: j['after'] != false, offset: ((j['offset'] ?? 5) as num).toInt(),
        kind: j['kind'] as String, title: (j['title'] ?? '') as String, pages: ((j['pages'] ?? 1) as num).toDouble(),
        trackId: (j['trackId'] as num?)?.toInt(), surah: (j['surah'] as num?)?.toInt(), on: j['on'] != false,
      );
}
