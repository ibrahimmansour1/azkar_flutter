import 'package:adhan/adhan.dart' hide Prayer;
import 'package:azkar/features/prayer_times/domain/prayer_models.dart';

/// كل ما يخص حزمة adhan محصور هنا (لو اختلف إصدار الحزمة يُعدَّل هذا الملف وحده).
const Map<String, String> calcMethodNames = {
  'egyptian': 'الهيئة المصرية العامة للمساحة (فجر 19.5° / عشاء 17.5°)',
  'muslim_world_league': 'رابطة العالم الإسلامي',
  'umm_al_qura': 'أم القرى (مكة)',
  'karachi': 'جامعة العلوم الإسلامية - كراتشي',
  'dubai': 'دبي',
  'kuwait': 'الكويت',
  'qatar': 'قطر',
  'singapore': 'سنغافورة',
  'turkey': 'ديانت - تركيا',
  'north_america': 'أمريكا الشمالية (ISNA)',
};

CalculationParameters _params(String method, String madhab) {
  final p = switch (method) {
    'muslim_world_league' => CalculationMethod.muslim_world_league.getParameters(),
    'umm_al_qura' => CalculationMethod.umm_al_qura.getParameters(),
    'karachi' => CalculationMethod.karachi.getParameters(),
    'dubai' => CalculationMethod.dubai.getParameters(),
    'kuwait' => CalculationMethod.kuwait.getParameters(),
    'qatar' => CalculationMethod.qatar.getParameters(),
    'singapore' => CalculationMethod.singapore.getParameters(),
    'turkey' => CalculationMethod.turkey.getParameters(),
    'north_america' => CalculationMethod.north_america.getParameters(),
    _ => CalculationMethod.egyptian.getParameters(), // الافتراضي: المصرية، العصر شافعي
  };
  p.madhab = madhab == 'hanafi' ? Madhab.hanafi : Madhab.shafi;
  return p;
}

/// يحسب أوقات يوم على الجهاز (بدون إنترنت).
PrayerDay computeOnDevice({required double lat, required double lng, required DateTime date, required String method, required String madhab, required String place, required String placeKey}) {
  final t = PrayerTimes(Coordinates(lat, lng), DateComponents(date.year, date.month, date.day), _params(method, madhab));
  return PrayerDay(
    date: DateTime(date.year, date.month, date.day),
    times: {
      Prayer.fajr: t.fajr.toLocal(), Prayer.sunrise: t.sunrise.toLocal(), Prayer.dhuhr: t.dhuhr.toLocal(),
      Prayer.asr: t.asr.toLocal(), Prayer.maghrib: t.maghrib.toLocal(), Prayer.isha: t.isha.toLocal(),
    },
    source: TimesSource.device, place: place, placeKey: placeKey,
  );
}
