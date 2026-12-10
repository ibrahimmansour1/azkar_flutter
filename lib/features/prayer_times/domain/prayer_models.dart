

/// الصلوات الخمس + الشروق (للعرض فقط).
enum Prayer { fajr, sunrise, dhuhr, asr, maghrib, isha }

const List<Prayer> fivePrayers = [Prayer.fajr, Prayer.dhuhr, Prayer.asr, Prayer.maghrib, Prayer.isha];

extension PrayerX on Prayer {
  String get ar => const {'fajr': 'الفجر', 'sunrise': 'الشروق', 'dhuhr': 'الظهر', 'asr': 'العصر', 'maghrib': 'المغرب', 'isha': 'العشاء'}[name]!;
  String get key => name;
}

/// مصدر أوقات اليوم: واحد فقط لكل يوم (انظر بند 2.6).
enum TimesSource { device, aladhan }

class PrayerDay {
  final DateTime date; // اليوم (منتصف الليل محلي)
  final Map<Prayer, DateTime> times;
  final TimesSource source;
  final String place; // اسم المكان المعروض
  final String placeKey; // مفتاح التخزين (city:… أو loc:… أو dev:…)
  final bool stale; // غير محدّث (آخر يوم مخزّن بدل اليوم الحالي)
  PrayerDay({required this.date, required this.times, required this.source, required this.place, required this.placeKey, this.stale = false});

  String get sourceLabel => source == TimesSource.device ? 'محسوبة على الجهاز' : 'من Aladhan';

  PrayerDay copyWith({bool? stale}) => PrayerDay(date: date, times: times, source: source, place: place, placeKey: placeKey, stale: stale ?? this.stale);

  Map<String, dynamic> toJson() => {
        'date': date.millisecondsSinceEpoch,
        'times': {for (final e in times.entries) e.key.name: e.value.millisecondsSinceEpoch},
        'source': source.name, 'place': place, 'placeKey': placeKey, 'stale': stale,
      };

  factory PrayerDay.fromJson(Map j) => PrayerDay(
        date: DateTime.fromMillisecondsSinceEpoch((j['date'] as num).toInt()),
        times: {for (final e in (j['times'] as Map).entries) Prayer.values.byName(e.key as String): DateTime.fromMillisecondsSinceEpoch((e.value as num).toInt())},
        source: TimesSource.values.byName(j['source'] as String),
        place: (j['place'] ?? '') as String, placeKey: (j['placeKey'] ?? '') as String, stale: j['stale'] == true,
      );
}

/// مدينة أو محافظة مصرية للاختيار اليدوي. [en] و[country] يُرسلان لـ Aladhan.
class EgyptCity {
  final String id, ar, en;
  final double lat, lng;
  const EgyptCity(this.id, this.ar, this.en, this.lat, this.lng);
  String get country => 'Egypt';
}

String dayId(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
