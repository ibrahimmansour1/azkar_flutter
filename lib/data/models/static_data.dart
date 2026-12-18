import 'package:flutter/material.dart';
import 'package:azkar/data/models/library_data.dart';

class RItem {
  final String text;
  final int count;
  final String note;
  const RItem(this.text, this.count, [this.note = '']);
}

enum Cat { morning, evening, sleep }

extension CatX on Cat {
  String get title => const ['أذكار الصباح', 'أذكار المساء', 'أذكار النوم'][index];
  String get short => const ['الصباح', 'المساء', 'النوم'][index];
  int get defaultMin => const [360, 1050, 1320][index];
}

/// أقسام حصن المسلم (assets/hisn.json) لكل روتين.
const int hisnMorningId = 27, hisnSleepId = 28;

/// صيغة المساء كما في حصن المسلم («وإذا أمسى قال…») لأذكار الصباح المختلفة لفظًا.
const Map<String, String> _eveningWording = {
  'اللَّهُمَّ بِكَ أَصْبَحْنَا، وَبِكَ أَمْسَيْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ، وَإِلَيْكَ النُّشُورُ':
      'اللَّهُمَّ بِكَ أَمْسَيْنَا، وَبِكَ أَصْبَحْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ، وَإِلَيْكَ الْمَصِيرُ',
  'أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ رَبِّ الْعَالَمِينَ، اللَّهُمَّ إِنِّي أَسْأَلُكَ خَيْرَ هَذَا الْيَوْمِ فَتْحَهُ وَنَصْرَهُ وَنُورَهُ وَبَرَكَتَهُ وَهُدَاهُ، وَأَعُوذُ بِكَ مِنْ شَرِّ مَا فِيهِ وَشَرِّ مَا بَعْدَهُ':
      'أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ رَبِّ الْعَالَمِينَ، اللَّهُمَّ إِنِّي أَسْأَلُكَ خَيْرَ هَذِهِ اللَّيْلَةِ فَتْحَهَا وَنَصْرَهَا وَنُورَهَا وَبَرَكَتَهَا وَهُدَاهَا، وَأَعُوذُ بِكَ مِنْ شَرِّ مَا فِيهَا وَشَرِّ مَا بَعْدَهَا',
};
const Map<String, String> _eveningWords = {
  'ِنِّي أَصْبَحْتُ': 'ِنِّي أَمْسَيْتُ',
  'مَا أَصْبَحَ بِي': 'مَا أَمْسَى بِي',
  'أَصْبَحْنَا عَلَى': 'أَمْسَيْنَا عَلَى',
};

/// أذكار خاصة بالصباح في حصن المسلم («إذا أصبح») فلا تُكرَّر في المساء.
bool _morningOnly(HisnItem z) =>
    z.text.contains('عَدَدَ خَلْقِهِ') || (z.repeat == 100 && z.text.startsWith('لَا إِلَهَ إِلَّا اللَّهُ'));

String _toEvening(String t) {
  final full = _eveningWording[t];
  if (full != null) return full;
  for (final e in _eveningWords.entries) { t = t.replaceAll(e.key, e.value); }
  return t;
}

List<RItem> _fromHisn(int id, {bool evening = false}) => [
      for (final z in Library.hisnById[id]?.items ?? const <HisnItem>[])
        if (!evening || !_morningOnly(z)) RItem(evening ? _toEvening(z.text) : z.text, z.repeat),
    ];

List<HisnCat>? _builtFrom;
Map<Cat, List<RItem>> _routines = const {};

/// أذكار الصباح والمساء والنوم من ملف حصن المسلم المدمج (يُحمَّل في Library.load).
Map<Cat, List<RItem>> get routines {
  if (!identical(_builtFrom, Library.hisn)) {
    _builtFrom = Library.hisn;
    _routines = {
      Cat.morning: _fromHisn(hisnMorningId),
      Cat.evening: _fromHisn(hisnMorningId, evening: true),
      Cat.sleep: _fromHisn(hisnSleepId),
    };
  }
  return _routines;
}

/// [text, target, virtue]
const List<List<Object>> defaultDhikrs = [
  ['سُبْحَانَ اللَّهِ', 33, ''],
  ['الْحَمْدُ لِلَّهِ', 33, ''],
  ['اللَّهُ أَكْبَرُ', 34, ''],
  ['أَسْتَغْفِرُ اللَّهَ وَأَتُوبُ إِلَيْهِ', 100, ''],
  ['لَا إِلَهَ إِلَّا اللَّهُ', 100, ''],
  ['لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ', 50, 'كنز من كنوز الجنة'],
  ['اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ', 10, 'من صلى عليّ صلاة صلى الله عليه بها عشرًا'],
  ['سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ', 50, 'كلمتان خفيفتان على اللسان، ثقيلتان في الميزان، حبيبتان إلى الرحمن'],
  ['حَسْبُنَا اللَّهُ وَنِعْمَ الْوَكِيلُ', 30, ''],
  ['لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ', 10, ''],
];

/// [الاسم, الأساسي, الهيدر الداكن, الخلفية, البطاقة, النص, الخافت, الذهبي, الحدود]
const List<List<String>> themes = [
  ['هادئ (افتراضي)', '#0f6b4f', '#0a4a37', '#f5f7f4', '#ffffff', '#17231d', '#6c7b73', '#c9a227', '#e4eae6'],
  ['ليل ملكي ذهبي', '#d4af37', '#0d0d12', '#14141b', '#1e1e28', '#f3efe0', '#9a9784', '#f0d77a', '#2e2e3b'],
  ['منتصف الليل', '#4c8dff', '#0a1230', '#0e1630', '#162044', '#e8eefc', '#8fa0cc', '#ffd166', '#26346a'],
  ['زمرد داكن', '#2fbf8f', '#04251b', '#08140f', '#0f2219', '#e4f5ee', '#86a898', '#e6c35c', '#1c3a2d'],
  ['بنفسجي ملكي', '#9b6dff', '#1b0f3a', '#120a28', '#1c1240', '#efe8ff', '#a597cf', '#ffcf5a', '#2f2266'],
  ['عنبر الصحراء', '#e08a2e', '#2a1606', '#1a0f06', '#26180b', '#fbeedd', '#b79a7c', '#ffd27a', '#3d2810'],
  ['فحم وفيروز', '#19c3c3', '#081a1c', '#0c1214', '#141e21', '#e3f4f4', '#84a3a5', '#f2d27a', '#213236'],
  ['ياقوت داكن', '#d6455d', '#2b0a12', '#190a0e', '#26121a', '#fbe8ec', '#b38c95', '#f5c76b', '#43202a'],
  ['رمادي فحمي', '#7c9cff', '#101216', '#0b0c0f', '#16181d', '#eceef3', '#8d93a1', '#ffd479', '#272a33'],
  ['أسود OLED ذهبي', '#e0b84a', '#000000', '#000000', '#0f0f0f', '#f5f1e6', '#8c887a', '#ffe08a', '#222222'],
  ['بحر عميق', '#2aa7d8', '#04202e', '#07161f', '#0e2531', '#e2f3fb', '#82a6b8', '#ffd37a', '#1b3a4b'],
  ['غابة ليلية', '#7bbf4a', '#0d1f0a', '#0a150a', '#132112', '#e8f3df', '#8fa882', '#e8d27a', '#223a1f'],
  ['نعناع لؤلؤي', '#1a8f6a', '#0f5b44', '#f1f9f6', '#ffffff', '#12261f', '#6a8379', '#d4af37', '#d6ebe3'],
  ['سماء هادئة', '#1f7bc2', '#123f66', '#f1f7fc', '#ffffff', '#10243a', '#6a7f95', '#e0a526', '#d5e4f2'],
  ['وردي ملكي', '#c2457a', '#6b1a3f', '#fdf3f7', '#ffffff', '#2a1220', '#8d6a7b', '#d4a02a', '#f0d7e2'],
  ['لافندر', '#7a5bd1', '#3d2a7a', '#f6f3fd', '#ffffff', '#1d1533', '#7c7396', '#d9a62e', '#e2daf5'],
  ['رمل الصحراء', '#b0793a', '#5c3b17', '#fbf5ea', '#fffdf8', '#2b1d0c', '#8f7857', '#c9971f', '#eadbbd'],
  ['عنابي', '#8c1c3a', '#4a0d1f', '#fbf3f4', '#ffffff', '#2a0f16', '#8a6870', '#c9a227', '#efd9dd'],
  ['زيتوني', '#6b7d2c', '#343f10', '#f7f8ee', '#fffff9', '#20260c', '#7b8460', '#c3a12a', '#e1e5c8'],
  ['تركواز مراكشي', '#0f8b8d', '#07494a', '#f0f9f9', '#ffffff', '#0e2829', '#648586', '#e0a526', '#d3ebec'],
  ['غروب برتقالي', '#d9632b', '#7a2c0b', '#fff5ee', '#ffffff', '#2e170a', '#96705a', '#e9b030', '#f5dccb'],
  ['ذهب ملكي', '#a67c00', '#4a3600', '#fbf7e9', '#fffef8', '#281f05', '#8c7c4c', '#d9b12b', '#ebe0b4'],
  ['كحلي ملكي', '#1f3f8f', '#0c1d4a', '#f2f5fc', '#ffffff', '#101a33', '#67738f', '#d4a72c', '#d9e1f3'],
  ['ياسمين', '#5a9e7c', '#2a5a43', '#f6faf7', '#ffffff', '#17261e', '#71867b', '#cfae4a', '#dcebe2'],
  ['رمادي أنيق', '#4a5568', '#1f2430', '#f4f5f7', '#ffffff', '#1a1d24', '#747c8c', '#c9a227', '#e0e3e9'],
  ['قرمزي', '#c0392b', '#5e150e', '#fdf4f2', '#ffffff', '#2c110d', '#946a64', '#d9a227', '#f2d9d5'],
  ['قهوة', '#7a4e2d', '#3a2212', '#f8f2ec', '#fffcf9', '#2a1a0e', '#8c7360', '#c79a3d', '#e8d9c9'],
  ['أخضر الجنة', '#12a150', '#0a5c2e', '#effaf3', '#ffffff', '#0e2918', '#668a74', '#e0b83a', '#cfeedb'],
  ['أزرق ثلجي', '#3a86c8', '#1c4a75', '#f3f9fe', '#ffffff', '#11263a', '#6b8399', '#e0b13a', '#d8e8f5'],
  ['رماد وردي', '#a8566f', '#4d2433', '#f8f1f3', '#ffffff', '#261519', '#8c7078', '#c9a64a', '#ebdadf'],
  ['إسلامي فخم', '#e3c566', '#072e24', '#072e24', '#0c3e31', '#f5ecca', '#9db8ac', '#e3c566', '#1b5645'],
];

Color hex(String h) => Color(int.parse('FF${h.substring(1)}', radix: 16));

/// أبيض أو شبه أسود، أيهما أعلى تباينًا على [bg].
/// رقم سمة «إسلامي فخم» (آخر سمة) وسمة «هادئ» (الأولى).
int get royalThemeIndex => themes.length - 1;
const int calmThemeIndex = 0;

Color onColor(Color bg) {
  final l = bg.computeLuminance();
  return (1.05 / (l + 0.05)) >= ((l + 0.05) / 0.05) ? Colors.white : const Color(0xFF10130F);
}

class Pal {
  final Color g, gd, gm, bg, card, tx, mu, gold, bd, on;
  Pal._(this.g, this.gd, this.gm, this.bg, this.card, this.tx, this.mu, this.gold, this.bd, this.on);
  @override
  bool operator ==(Object o) => o is Pal && o.g == g && o.gd == gd && o.bg == bg && o.card == card && o.tx == tx && o.mu == mu && o.gold == gold && o.bd == bd;
  @override
  int get hashCode => Object.hash(g, gd, bg, card, tx, mu, gold, bd);
  factory Pal.of(int i) {
    final t = themes[i.clamp(0, themes.length - 1).toInt()];
    final g = hex(t[1]), gd = hex(t[2]);
    return Pal._(g, gd, Color.lerp(gd, g, 0.55)!, hex(t[3]), hex(t[4]), hex(t[5]), hex(t[6]), hex(t[7]), hex(t[8]), onColor(g));
  }
}

class Habit {
  final String id, name, icon, group; // group: azkar | worship
  final int? hisn; // رقم قسم حصن المسلم
  final Cat? routine; // صباح/مساء/نوم: تفتح صفحة العدّ
  final List<int>? days; // أيام الأسبوع (1=الإثنين .. 7=الأحد) لو العادة مش يومية
  final bool custom;
  const Habit(this.id, this.name, this.icon, this.group, {this.hisn, this.routine, this.days, this.custom = false});

  bool appliesOn(DateTime d) => days == null || days!.contains(d.weekday);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'icon': icon, 'group': group, if (hisn != null) 'hisn': hisn};
  factory Habit.fromJson(Map<String, dynamic> j) =>
      Habit(j['id'] as String, j['name'] as String, (j['icon'] ?? 'star') as String, (j['group'] ?? 'worship') as String, hisn: (j['hisn'] as num?)?.toInt(), custom: true);
}

/// عادات الأذكار اليومية (مربوطة بأقسام حصن المسلم)
const List<Habit> azkarHabits = [
  Habit('wake', 'أذكار الاستيقاظ من النوم', 'sunrise', 'azkar', hisn: 1),
  Habit('toilet_in', 'دعاء دخول الخلاء', 'wc', 'azkar', hisn: 6),
  Habit('toilet_out', 'دعاء الخروج من الخلاء', 'wc', 'azkar', hisn: 7),
  Habit('wudu_before', 'الذكر قبل الوضوء', 'water', 'azkar', hisn: 8),
  Habit('wudu_after', 'الذكر بعد الفراغ من الوضوء', 'water', 'azkar', hisn: 9),
  Habit('wear', 'دعاء لبس الثوب', 'clothes', 'azkar', hisn: 2),
  Habit('morning', 'أذكار الصباح', 'sun', 'azkar', routine: Cat.morning),
  Habit('leave_home', 'الذكر عند الخروج من المنزل', 'door', 'azkar', hisn: 10),
  Habit('ride', 'دعاء الركوب', 'car', 'azkar', hisn: 96),
  Habit('to_mosque', 'دعاء الذهاب إلى المسجد', 'mosque', 'azkar', hisn: 12),
  Habit('enter_mosque', 'دعاء دخول المسجد', 'mosque', 'azkar', hisn: 13),
  Habit('adhan', 'أذكار الأذان', 'call', 'azkar', hisn: 15),
  Habit('post_prayer', 'الأذكار بعد السلام من الصلاة', 'pray', 'azkar', hisn: 25),
  Habit('leave_mosque', 'دعاء الخروج من المسجد', 'mosque', 'azkar', hisn: 14),
  Habit('eat_before', 'الدعاء قبل الطعام', 'eat', 'azkar', hisn: 70),
  Habit('eat_after', 'الدعاء عند الفراغ من الطعام', 'eat2', 'azkar', hisn: 71),
  Habit('enter_home', 'الذكر عند دخول المنزل', 'home', 'azkar', hisn: 11),
  Habit('majlis', 'كفارة المجلس', 'group', 'azkar', hisn: 86),
  Habit('evening', 'أذكار المساء', 'sunset', 'azkar', routine: Cat.evening),
  Habit('undress', 'ما يقول إذا وضع الثوب', 'undress', 'azkar', hisn: 5),
  Habit('sleep', 'أذكار النوم', 'bed', 'azkar', routine: Cat.sleep),
  Habit('salawat', 'فضل الصلاة على النبي صلى الله عليه وسلم', 'heart', 'azkar', hisn: 108),
  Habit('istighfar', 'الاستغفار والتوبة', 'spa', 'azkar', hisn: 131),
];

/// عادات العبادات
const List<Habit> worshipHabits = [
  Habit('fajr', 'الفجر', 'sunrise', 'worship'),
  Habit('dhuhr', 'الظهر', 'sun', 'worship'),
  Habit('asr', 'العصر', 'clock', 'worship'),
  Habit('maghrib', 'المغرب', 'sunset', 'worship'),
  Habit('isha', 'العشاء', 'moon', 'worship'),
  Habit('jamaa', 'الصلاة في جماعة', 'group', 'worship'),
  Habit('rawatib', 'السنن الرواتب', 'repeat', 'worship'),
  Habit('duha', 'صلاة الضحى', 'sun', 'worship'),
  Habit('witr', 'الوتر', 'moon', 'worship'),
  Habit('qiyam', 'قيام الليل', 'bed', 'worship'),
  Habit('quran', 'ورد القرآن', 'book', 'worship'),
  Habit('prayerwird', 'ورد الصلوات (مرتبط بالصلوات)', 'mosque', 'worship'),
  Habit('tafsirwird', 'ورد التفسير', 'book', 'worship'),
  Habit('riyadwird', 'ورد رياض الصالحين', 'stories', 'worship'),
  Habit('duawird', 'ورد الأدعية', 'pray', 'worship'),
  Habit('kahf', 'سورة الكهف', 'stories', 'worship', days: [5]),
  Habit('fast', 'صيام الاثنين والخميس', 'fasting', 'worship', days: [1, 4]),
  Habit('sadaqa', 'صدقة', 'charity', 'worship'),
  Habit('parents', 'بر الوالدين', 'family', 'worship'),
  Habit('lastthird', 'دعاء في الثلث الأخير', 'star', 'worship'),
];

const List<String> surahNames = [
  'الفاتحة', 'البقرة', 'آل عمران', 'النساء', 'المائدة', 'الأنعام', 'الأعراف', 'الأنفال', 'التوبة', 'يونس',
  'هود', 'يوسف', 'الرعد', 'إبراهيم', 'الحجر', 'النحل', 'الإسراء', 'الكهف', 'مريم', 'طه',
  'الأنبياء', 'الحج', 'المؤمنون', 'النور', 'الفرقان', 'الشعراء', 'النمل', 'القصص', 'العنكبوت', 'الروم',
  'لقمان', 'السجدة', 'الأحزاب', 'سبأ', 'فاطر', 'يس', 'الصافات', 'ص', 'الزمر', 'غافر',
  'فصلت', 'الشورى', 'الزخرف', 'الدخان', 'الجاثية', 'الأحقاف', 'محمد', 'الفتح', 'الحجرات', 'ق',
  'الذاريات', 'الطور', 'النجم', 'القمر', 'الرحمن', 'الواقعة', 'الحديد', 'المجادلة', 'الحشر', 'الممتحنة',
  'الصف', 'الجمعة', 'المنافقون', 'التغابن', 'الطلاق', 'التحريم', 'الملك', 'القلم', 'الحاقة', 'المعارج',
  'نوح', 'الجن', 'المزمل', 'المدثر', 'القيامة', 'الإنسان', 'المرسلات', 'النبأ', 'النازعات', 'عبس',
  'التكوير', 'الانفطار', 'المطففين', 'الانشقاق', 'البروج', 'الطارق', 'الأعلى', 'الغاشية', 'الفجر', 'البلد',
  'الشمس', 'الليل', 'الضحى', 'الشرح', 'التين', 'العلق', 'القدر', 'البينة', 'الزلزلة', 'العاديات',
  'القارعة', 'التكاثر', 'العصر', 'الهمزة', 'الفيل', 'قريش', 'الماعون', 'الكوثر', 'الكافرون', 'النصر',
  'المسد', 'الإخلاص', 'الفلق', 'الناس',
];

const List<int> surahAyahs = [
  7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135,
  112, 78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83, 182, 88, 75, 85,
  54, 53, 89, 59, 37, 35, 38, 29, 18, 45, 60, 49, 62, 55, 78, 96, 29, 22, 24, 13,
  14, 11, 11, 18, 12, 12, 30, 52, 52, 44, 28, 28, 20, 56, 40, 31, 50, 40, 46, 42,
  29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11,
  11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6,
];


/// أفكار عادات جاهزة تُضاف بضغطة (الاسم، الإيموجي، المجموعة).
const List<(String, String, String)> habitIdeas = [
  ('الصلاة في أول الوقت', '⏱️', 'worship'),
  ('ركعتا الفجر', '🌅', 'worship'),
  ('آية الكرسي بعد كل صلاة', '📿', 'worship'),
  ('ركعتان بعد الوضوء', '💧', 'worship'),
  ('تحية المسجد', '🕌', 'worship'),
  ('التبكير للمسجد قبل الإقامة', '🚶', 'worship'),
  ('صلاة الأوابين (بين المغرب والعشاء)', '🌇', 'worship'),
  ('صدقة خفية', '💰', 'worship'),
  ('الاستغفار 100 مرة', '✨', 'azkar'),
  ('الصلاة على النبي 100 مرة', '💚', 'azkar'),
  ('دعاء لأخ بظهر الغيب', '🫶', 'azkar'),
  ('صلة رحم (اتصال أو زيارة)', '👨‍👩‍👧', 'worship'),
  ('حفظ آية جديدة', '📝', 'worship'),
  ('تدبّر آية وتأمّل معناها', '🧠', 'worship'),
  ('إطعام أو سقي صائم/محتاج', '🍽️', 'worship'),
  ('كظم الغيظ وحفظ اللسان من الغيبة', '🕊️', 'worship'),
  ('إماطة الأذى / مساعدة أحد', '🤝', 'worship'),
  ('قراءة 10 دقائق في سيرة أو كتاب نافع', '📚', 'worship'),
  ('ركعتان قيام ولو خفيفتين', '🌙', 'worship'),
  ('سنن الظهر الراتبة', '☀️', 'worship'),
  ('شكر الله على ثلاث نعم', '🌹', 'azkar'),
  ('ختام اليوم بمحاسبة النفس', '⭐', 'worship'),
];
