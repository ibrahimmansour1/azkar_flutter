import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:azkar/features/prayer_times/data/aladhan_client.dart';
import 'package:azkar/features/prayer_times/data/egypt_cities.dart';
import 'package:azkar/features/prayer_times/data/location_service.dart';
import 'package:azkar/features/prayer_times/data/prayer_cache_db.dart';
import 'package:azkar/features/prayer_times/data/prayer_calculator.dart';
import 'package:azkar/features/prayer_times/domain/prayer_models.dart';
import 'package:azkar/features/prayer_times/domain/prayer_prefs.dart';

/// المكان الحالي الذي تُحسب له الأوقات.
class PlaceCtx {
  final String key, label;
  final double lat, lng;
  final EgyptCity? city; // لو اختار المستخدم مدينة (Aladhan بالمدينة)
  final bool lastKnown; // آخر موقع معروف وليس تحديدًا جديدًا
  const PlaceCtx(this.key, this.label, this.lat, this.lng, {this.city, this.lastKnown = false});
}

class NextPrayer {
  final Prayer prayer;
  final DateTime at;
  final bool approx; // فجر الغد بتقدير (لم تتوفر أوقات الغد)
  const NextPrayer(this.prayer, this.at, {this.approx = false});
}

/// ViewModel الأوقات. السلطة (بند 2.6):
///  - المدينة المختارة يدويًا ⇒ Aladhan فقط (والموقع غير مستعمل).
///  - GPS ⇒ حساب الجهاز (adhan) إلا لو فُرض Aladhan.
///  - لا حساب على الجهاز لمكان مختلف أبدًا؛ تعذّر Aladhan ⇒ آخر يوم مخزّن "غير محدث".
class PrayerTimesViewModel extends ChangeNotifier {
  final PrayerPrefs _prayerPrefs;
  PrayerTimesViewModel(this._prayerPrefs);
  final _cache = PrayerCacheDb();
  final _api = AladhanClient();
  final _loc = LocationService();

  PrayerDay? today, tomorrow;
  PlaceCtx? place;
  LocStatus? locStatus;
  bool loading = false, needsPlace = false;
  String? error;
  /// يُستدعى بعد كل تحديث ناجح للأوقات (لإعادة جدولة الإشعارات).
  Future<void> Function()? onResolved;

  LocationService get location => _loc;

  Future<void> init() async {
    await _prayerPrefs.load();
    final p = await SharedPreferences.getInstance();
    final s = p.getString('prayer_last_day');
    if (s != null) {
      try {
        final d = PrayerDay.fromJson(jsonDecode(s) as Map);
        today = dayId(d.date) == dayId(DateTime.now()) ? d : d.copyWith(stale: true); // أول إطار يُرسم من المخزّن
      } catch (_) {}
    }
    notifyListeners();
    unawaited(refresh());
  }

  PlaceCtx? _cityPlace() {
    final c = cityById(_prayerPrefs.cityId);
    return c == null ? null : PlaceCtx('city:${c.id}', c.ar, c.lat, c.lng, city: c);
  }

  PlaceCtx _coordPlace(double lat, double lng, {bool last = false}) =>
      PlaceCtx(_prayerPrefs.forceAladhan ? 'loc:${lat.toStringAsFixed(2)},${lng.toStringAsFixed(2)}' : 'dev:${lat.toStringAsFixed(2)},${lng.toStringAsFixed(2)}', last ? 'آخر موقع معروف' : 'موقعك الحالي', lat, lng, lastKnown: last);

  Future<void> refresh() async {
    if (loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      PlaceCtx? pl;
      if (_prayerPrefs.placeMode == 'city') {
        locStatus = null;
        pl = _cityPlace();
      } else {
        final lastLat = _prayerPrefs.lastLat, lastLng = _prayerPrefs.lastLng;
        if (lastLat != null && lastLng != null && today == null && !_prayerPrefs.forceAladhan) {
          // لا ننتظر الـGPS: نعرض حسابًا مبدئيًا لآخر موقع ثم نصحّحه
          place = _coordPlace(lastLat, lastLng, last: true);
          today = _device(place!, DateTime.now());
          notifyListeners();
        }
        final r = await _loc.locate();
        locStatus = r.status;
        if (r.hasFix) {
          _prayerPrefs.lastLat = r.lat;
          _prayerPrefs.lastLng = r.lng;
          await _prayerPrefs.save();
          pl = _coordPlace(r.lat!, r.lng!);
        } else if (lastLat != null && lastLng != null) {
          pl = _coordPlace(lastLat, lastLng, last: true);
        }
      }
      if (pl == null) {
        needsPlace = true;
        return;
      }
      needsPlace = false;
      place = pl;
      final now = DateTime.now();
      final d = await _dayFor(now, pl);
      if (d == null) {
        error = 'تعذّر الحصول على أوقات الصلاة. تحقق من الاتصال ثم أعد المحاولة.';
        return;
      }
      today = d;
      final p = await SharedPreferences.getInstance();
      await p.setString('prayer_last_day', jsonEncode(d.toJson()));
      notifyListeners();
      tomorrow = await _dayFor(now.add(const Duration(days: 1)), pl, allowStale: false);
      notifyListeners();
      await onResolved?.call();
    } catch (e) {
      error = 'حدث خطأ أثناء تحديث الأوقات.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  PrayerDay _device(PlaceCtx pl, DateTime date) => computeOnDevice(
      lat: pl.lat, lng: pl.lng, date: date, method: _prayerPrefs.method, madhab: _prayerPrefs.madhab, place: pl.label, placeKey: pl.key);

  bool _byAladhan(PlaceCtx pl) => pl.city != null || _prayerPrefs.forceAladhan;

  /// يوم واحد من مصدر واحد فقط حسب السلطة. لا يرجع أبدًا حسابًا جهازيًا لمكان غير [pl].
  Future<PrayerDay?> _dayFor(DateTime date, PlaceCtx pl, {bool allowStale = true}) async {
    if (!_byAladhan(pl)) return _device(pl, date);
    final id = dayId(date);
    final hit = await _cache.get(pl.key, id);
    if (hit != null) return hit;
    try {
      final later = id != dayId(DateTime.now());
      final d = pl.city != null
          ? await _api.byCity(pl.city!, date, placeKey: pl.key, tomorrowForm: later)
          : await _api.byCoords(pl.lat, pl.lng, date, place: pl.label, placeKey: pl.key, tomorrowForm: later);
      await _cache.put(d);
      return d;
    } catch (_) {
      if (!allowStale) return null;
      final l = await _cache.latest(pl.key);
      return l?.copyWith(stale: dayId(l.date) != id);
    }
  }

  /// أوقات يوم ما (للجدولة). null لو غير متاحة.
  Future<PrayerDay?> dayFor(DateTime date) async {
    final pl = place;
    if (pl == null) return null;
    final id = dayId(date);
    if (today != null && dayId(today!.date) == id && !today!.stale) return today;
    if (tomorrow != null && dayId(tomorrow!.date) == id) return tomorrow;
    return _dayFor(date, pl, allowStale: false);
  }

  /// الصلاة القادمة الآن.
  NextPrayer? next(DateTime now) {
    final t = today;
    if (t == null) return null;
    for (final p in fivePrayers) {
      final at = t.times[p]!;
      if (at.isAfter(now)) return NextPrayer(p, at);
    }
    final tm = tomorrow;
    if (tm != null && dayId(tm.date) != dayId(t.date)) return NextPrayer(Prayer.fajr, tm.times[Prayer.fajr]!);
    return NextPrayer(Prayer.fajr, t.times[Prayer.fajr]!.add(const Duration(days: 1)), approx: true);
  }

  Future<void> setCity(String id) async {
    _prayerPrefs.placeMode = 'city';
    _prayerPrefs.cityId = id;
    await _prayerPrefs.save();
    today = null;
    tomorrow = null;
    needsPlace = false;
    await refresh();
  }

  Future<void> useGps() async {
    _prayerPrefs.placeMode = 'gps';
    await _prayerPrefs.save();
    today = null;
    tomorrow = null;
    await refresh();
  }

  Future<void> applySettings() async {
    await _prayerPrefs.save();
    today = null;
    tomorrow = null;
    await refresh();
  }
}

