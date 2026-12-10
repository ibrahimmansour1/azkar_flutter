import 'package:azkar/features/prayer_times/domain/prayer_models.dart';

/// محافظات مصر وأهم المدن (إحداثيات المدينة الرئيسية). تعمل بدون إذن ولا GPS.
const List<EgyptCity> egyptCities = [
  EgyptCity('cairo', 'القاهرة', 'Cairo', 30.0444, 31.2357),
  EgyptCity('giza', 'الجيزة', 'Giza', 30.0131, 31.2089),
  EgyptCity('alexandria', 'الإسكندرية', 'Alexandria', 31.2001, 29.9187),
  EgyptCity('qalyubia', 'القليوبية (بنها)', 'Banha', 30.4660, 31.1848),
  EgyptCity('port_said', 'بورسعيد', 'Port Said', 31.2653, 32.3019),
  EgyptCity('suez', 'السويس', 'Suez', 29.9668, 32.5498),
  EgyptCity('ismailia', 'الإسماعيلية', 'Ismailia', 30.5965, 32.2715),
  EgyptCity('damietta', 'دمياط', 'Damietta', 31.4165, 31.8133),
  EgyptCity('dakahlia', 'الدقهلية (المنصورة)', 'Mansoura', 31.0409, 31.3785),
  EgyptCity('sharqia', 'الشرقية (الزقازيق)', 'Zagazig', 30.5877, 31.5020),
  EgyptCity('gharbia', 'الغربية (طنطا)', 'Tanta', 30.7865, 31.0004),
  EgyptCity('kafr_el_sheikh', 'كفر الشيخ', 'Kafr El Sheikh', 31.1107, 30.9388),
  EgyptCity('monufia', 'المنوفية (شبين الكوم)', 'Shibin El Kom', 30.5972, 30.9876),
  EgyptCity('beheira', 'البحيرة (دمنهور)', 'Damanhur', 31.0341, 30.4682),
  EgyptCity('fayoum', 'الفيوم', 'Faiyum', 29.3084, 30.8428),
  EgyptCity('beni_suef', 'بني سويف', 'Beni Suef', 29.0661, 31.0994),
  EgyptCity('minya', 'المنيا', 'Minya', 28.1099, 30.7503),
  EgyptCity('asyut', 'أسيوط', 'Asyut', 27.1809, 31.1837),
  EgyptCity('sohag', 'سوهاج', 'Sohag', 26.5591, 31.6957),
  EgyptCity('qena', 'قنا', 'Qena', 26.1551, 32.7160),
  EgyptCity('luxor', 'الأقصر', 'Luxor', 25.6872, 32.6396),
  EgyptCity('aswan', 'أسوان', 'Aswan', 24.0889, 32.8998),
  EgyptCity('red_sea', 'البحر الأحمر (الغردقة)', 'Hurghada', 27.2579, 33.8116),
  EgyptCity('new_valley', 'الوادي الجديد (الخارجة)', 'Kharga', 25.4390, 30.5586),
  EgyptCity('matrouh', 'مطروح', 'Marsa Matruh', 31.3543, 27.2373),
  EgyptCity('north_sinai', 'شمال سيناء (العريش)', 'Arish', 31.1316, 33.7984),
  EgyptCity('south_sinai', 'جنوب سيناء (الطور)', 'El Tor', 28.2410, 33.6222),
  // مدن رئيسية
  EgyptCity('sharm', 'شرم الشيخ', 'Sharm El Sheikh', 27.9158, 34.3300),
  EgyptCity('dahab', 'دهب', 'Dahab', 28.5091, 34.5136),
  EgyptCity('marsa_alam', 'مرسى علم', 'Marsa Alam', 25.0676, 34.8789),
  EgyptCity('siwa', 'سيوة', 'Siwa', 29.2032, 25.5195),
  EgyptCity('new_cairo', 'القاهرة الجديدة', 'New Cairo', 30.0074, 31.4913),
  EgyptCity('october', '6 أكتوبر', '6th of October City', 29.9285, 30.9188),
  EgyptCity('tenth', 'العاشر من رمضان', '10th of Ramadan City', 30.2970, 31.7430),
  EgyptCity('shubra', 'شبرا الخيمة', 'Shubra El Kheima', 30.1286, 31.2422),
  EgyptCity('mahalla', 'المحلة الكبرى', 'El Mahalla El Kubra', 30.9700, 31.1669),
  EgyptCity('edfu', 'إدفو', 'Edfu', 24.9780, 32.8760),
  EgyptCity('el_alamein', 'العلمين', 'El Alamein', 30.8300, 28.9540),
  EgyptCity('abu_simbel', 'أبو سمبل', 'Abu Simbel', 22.3372, 31.6258),
];

EgyptCity? cityById(String id) {
  for (final c in egyptCities) {
    if (c.id == id) return c;
  }
  return null;
}
