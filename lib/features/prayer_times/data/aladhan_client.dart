import 'dart:convert';
import 'dart:io';
import 'package:azkar/features/prayer_times/domain/prayer_models.dart';

/// عميل Aladhan (method=5: الهيئة المصرية العامة للمساحة).
/// الأساسي حسب المواصفات: /v1/timings (إحداثيات) و/v1/timingsByCity (مدينة).
/// ولجلب أوقات الغد يُضاف التاريخ للمسار (DD-MM-YYYY) كما في توثيق Aladhan.
class AladhanClient {
  static const _host = 'api.aladhan.com';

  Future<PrayerDay> byCoords(double lat, double lng, DateTime date, {required String place, required String placeKey, bool tomorrowForm = false}) {
    final q = {'latitude': '$lat', 'longitude': '$lng', 'method': '5'};
    return _get(tomorrowForm ? '/v1/timings/${_d(date)}' : '/v1/timings', q, date, place, placeKey);
  }

  Future<PrayerDay> byCity(EgyptCity c, DateTime date, {required String placeKey, bool tomorrowForm = false}) {
    final q = {'city': c.en, 'country': c.country, 'method': '5'};
    return _get(tomorrowForm ? '/v1/timingsByCity/${_d(date)}' : '/v1/timingsByCity', q, date, c.ar, placeKey);
  }

  static String _d(DateTime d) => '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';

  Future<PrayerDay> _get(String path, Map<String, String> q, DateTime date, String place, String placeKey) async {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await c.getUrl(Uri.https(_host, path, q));
      final res = await req.close().timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) throw HttpException('Aladhan ${res.statusCode}');
      final j = jsonDecode(await res.transform(utf8.decoder).join()) as Map<String, dynamic>;
      final t = (j['data'] as Map)['timings'] as Map;
      DateTime at(String k) {
        final m = RegExp(r'(\d{1,2}):(\d{2})').firstMatch('${t[k]}');
        if (m == null) throw const FormatException('وقت غير صالح من Aladhan');
        return DateTime(date.year, date.month, date.day, int.parse(m[1]!), int.parse(m[2]!));
      }

      return PrayerDay(
        date: DateTime(date.year, date.month, date.day),
        times: {Prayer.fajr: at('Fajr'), Prayer.sunrise: at('Sunrise'), Prayer.dhuhr: at('Dhuhr'), Prayer.asr: at('Asr'), Prayer.maghrib: at('Maghrib'), Prayer.isha: at('Isha')},
        source: TimesSource.aladhan, place: place, placeKey: placeKey,
      );
    } finally {
      c.close(force: true);
    }
  }
}
