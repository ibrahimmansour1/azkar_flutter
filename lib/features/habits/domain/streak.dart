import 'package:azkar/core/utils/dates.dart';

/// عدد الأيام المتتالية المنجزة (الأيام التي لا تنطبق فيها العادة تُتخطى،
/// واليوم الحالي لا يلزم أن يكون منجزًا).
int streakOf({required bool Function(DateTime) applies, required Set<String> doneKeys, required DateTime today}) {
  var d = today;
  var n = 0;
  for (var i = 0; i < 400; i++) {
    if (applies(d)) {
      if (doneKeys.contains(dkey(d))) {
        n++;
      } else if (i != 0) {
        break;
      }
    }
    d = d.subtract(const Duration(days: 1));
  }
  return n;
}
