import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/features/prayer_times/data/prayer_calculator.dart';
import 'package:azkar/features/prayer_times/domain/prayer_models.dart';

PrayerDay cairo(DateTime d, {String method = 'egyptian', String madhab = 'shafi'}) =>
    computeOnDevice(lat: 30.0444, lng: 31.2357, date: d, method: method, madhab: madhab, place: 'القاهرة', placeKey: 'dev:cairo');

void main() {
  test('times are in chronological order for the day', () {
    final t = cairo(DateTime(2026, 12, 9)).times;
    final order = [Prayer.fajr, Prayer.sunrise, Prayer.dhuhr, Prayer.asr, Prayer.maghrib, Prayer.isha];
    for (var i = 1; i < order.length; i++) {
      expect(t[order[i]]!.isAfter(t[order[i - 1]]!), isTrue, reason: '${order[i]} after ${order[i - 1]}');
    }
  });
  test('source is device and place is carried through', () {
    final d = cairo(DateTime(2026, 12, 9));
    expect(d.source, TimesSource.device);
    expect(d.placeKey, 'dev:cairo');
  });
  test('hanafi asr is later than shafi asr', () {
    final s = cairo(DateTime(2026, 6, 1)).times[Prayer.asr]!;
    final h = cairo(DateTime(2026, 6, 1), madhab: 'hanafi').times[Prayer.asr]!;
    expect(h.isAfter(s), isTrue);
  });
  test('unknown method falls back to egyptian instead of throwing', () {
    final a = cairo(DateTime(2026, 12, 9), method: 'nonsense').times[Prayer.fajr]!;
    final b = cairo(DateTime(2026, 12, 9)).times[Prayer.fajr]!;
    expect(a, b);
  });
  test('Cairo noon prayer is about midday local solar time', () {
    final dh = cairo(DateTime(2026, 12, 9)).times[Prayer.dhuhr]!.toUtc();
    expect(dh.hour, inInclusiveRange(9, 10)); // ~11:55 EET = ~09:55 UTC
  });
}
