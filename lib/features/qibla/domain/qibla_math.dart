import 'dart:math';

/// الكعبة المشرفة.
const double kaabaLat = 21.4225, kaabaLng = 39.8262;

/// اتجاه القبلة (درجات من الشمال الحقيقي، باتجاه عقارب الساعة) بصيغة الدائرة العظمى.
double qiblaBearing(double lat, double lng) {
  final p1 = lat * pi / 180, p2 = kaabaLat * pi / 180;
  final dl = (kaabaLng - lng) * pi / 180;
  final y = sin(dl) * cos(p2);
  final x = cos(p1) * sin(p2) - sin(p1) * cos(p2) * cos(dl);
  return (atan2(y, x) * 180 / pi + 360) % 360;
}

/// المسافة للكعبة بالكيلومتر (haversine).
double kaabaDistanceKm(double lat, double lng) {
  const r = 6371.0;
  final dLat = (kaabaLat - lat) * pi / 180, dLng = (kaabaLng - lng) * pi / 180;
  final a = pow(sin(dLat / 2), 2) + cos(lat * pi / 180) * cos(kaabaLat * pi / 180) * pow(sin(dLng / 2), 2);
  return 2 * r * asin(sqrt(a));
}
