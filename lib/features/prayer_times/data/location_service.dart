import 'package:geolocator/geolocator.dart';

enum LocStatus { ok, reduced, serviceOff, denied, deniedForever, error }

class LocResult {
  final LocStatus status;
  final double? lat, lng;
  const LocResult(this.status, [this.lat, this.lng]);
  bool get hasFix => lat != null && (status == LocStatus.ok || status == LocStatus.reduced);
}

/// يتعامل مع كل حالات الإذن والخدمة، ولا يوقف الواجهة (المستدعي ينتظر في الخلفية).
class LocationService {
  Future<LocResult> locate() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return const LocResult(LocStatus.serviceOff);
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied) return const LocResult(LocStatus.denied);
      if (perm == LocationPermission.deniedForever) return const LocResult(LocStatus.deniedForever);

      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 15)));
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }
      if (pos == null) return const LocResult(LocStatus.error);
      // الإذن "تقريبي" أو دقة ضعيفة: نستعمل الموقع مع تنبيه المستخدم
      var reduced = pos.accuracy > 3000;
      try {
        reduced = reduced || await Geolocator.getLocationAccuracy() == LocationAccuracyStatus.reduced;
      } catch (_) {}
      return LocResult(reduced ? LocStatus.reduced : LocStatus.ok, pos.latitude, pos.longitude);
    } catch (_) {
      return const LocResult(LocStatus.error);
    }
  }

  Future<void> openAppSettings() => Geolocator.openAppSettings();
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
}
