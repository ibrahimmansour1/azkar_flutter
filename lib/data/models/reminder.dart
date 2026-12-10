

/// نغمة تنبيه: [spec] بالصيغة اللي يفهمها كود Android:
/// none | default | res:اسم_ملف | uri:content://…
class ReminderSound {
  final String spec, name;
  const ReminderSound(this.spec, this.name);
}

/// النغمات المدمجة (ملفات في res/raw) + خيارات النظام.
const List<ReminderSound> builtinSounds = [
  ReminderSound('res:chime_soft', 'جرس هادئ'),
  ReminderSound('res:bell', 'جرس'),
  ReminderSound('res:drops', 'قطرات'),
  ReminderSound('res:gentle_rise', 'صعود لطيف'),
  ReminderSound('res:tick_double', 'نقرتان'),
  ReminderSound('res:beep_alert', 'تنبيه قوي'),
  ReminderSound('default', 'صوت الإشعار الافتراضي'),
  ReminderSound('none', 'بدون صوت (إشعار فقط)'),
];

String soundLabel(String spec, [String custom = '']) {
  for (final s in builtinSounds) {
    if (s.spec == spec) return s.name;
  }
  return custom.isNotEmpty ? custom : 'صوت من الجهاز';
}

/// تنبيه بوقت محدد وصوت اختياري.
/// [days]: أيام الأسبوع 0=الأحد…6=السبت (فارغة = كل يوم)، و[date] لتنبيه لمرة واحدة بصيغة yyyy-MM-dd.
class Reminder {
  int id, h, m, vol;
  String title, body, sound, soundName, date;
  List<int> days;
  bool on, loud, vibrate, dhikr;

  Reminder({
    int? id, this.title = '', this.body = '', this.h = 8, this.m = 0, this.vol = 100, this.sound = 'res:chime_soft', this.soundName = '',
    this.date = '', List<int>? days, this.on = true, this.loud = false, this.vibrate = true, this.dhikr = false,
  })  : id = id ?? (DateTime.now().millisecondsSinceEpoch % 1000000000),
        days = days ?? [];

  Reminder copy() => Reminder.fromJson(toJson());

  String get timeLabel => '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() => {
        'id': id, 'title': title, 'body': body, 'h': h, 'm': m, 'vol': vol, 'sound': sound, 'soundName': soundName,
        'date': date, 'days': days, 'on': on, 'loud': loud, 'vibrate': vibrate, 'dhikr': dhikr,
      };

  factory Reminder.fromJson(Map j) => Reminder(
        id: (j['id'] as num).toInt(), title: (j['title'] ?? '') as String, body: (j['body'] ?? '') as String,
        h: ((j['h'] ?? 8) as num).toInt(), m: ((j['m'] ?? 0) as num).toInt(), vol: ((j['vol'] ?? 100) as num).toInt(),
        sound: (j['sound'] ?? 'default') as String, soundName: (j['soundName'] ?? '') as String, date: (j['date'] ?? '') as String,
        days: [for (final e in (j['days'] ?? []) as List) (e as num).toInt()],
        on: j['on'] != false, loud: j['loud'] == true, vibrate: j['vibrate'] != false, dhikr: j['dhikr'] == true,
      );
}

/// قوالب جاهزة تُملأ منها بيانات التنبيه بضغطة.
class ReminderTemplate {
  final String name, title, body;
  final int h, m;
  final List<int> days;
  final bool dhikr;
  const ReminderTemplate(this.name, this.title, this.body, this.h, this.m, {this.days = const [], this.dhikr = false});
  Reminder build() => Reminder(title: title, body: body, h: h, m: m, days: [...days], dhikr: dhikr);
}

const List<ReminderTemplate> reminderTemplates = [
  ReminderTemplate('أذكار الصباح', 'أذكار الصباح', 'حان وقت أذكار الصباح', 6, 0),
  ReminderTemplate('أذكار المساء', 'أذكار المساء', 'حان وقت أذكار المساء', 17, 30),
  ReminderTemplate('أذكار النوم', 'أذكار النوم', 'لا تنم قبل أذكار النوم', 22, 30),
  ReminderTemplate('صلاة الضحى', 'صلاة الضحى', 'ركعتان على الأقل', 9, 0),
  ReminderTemplate('الوتر', 'صلاة الوتر', 'اختم يومك بالوتر', 22, 0),
  ReminderTemplate('سورة الكهف', 'سورة الكهف', 'يوم الجمعة: اقرأ سورة الكهف', 8, 0, days: [5]),
  ReminderTemplate('صيام الاثنين والخميس', 'صيام غدًا', 'غدًا صيام سنة', 20, 0, days: [0, 3]),
  ReminderTemplate('ذكر عشوائي', 'ذكر الله', '', 12, 0, dhikr: true),
  ReminderTemplate('ورد القرآن', 'ورد القرآن', 'حان وقت وردك', 5, 0),
];
