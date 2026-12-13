import 'package:flutter/material.dart';

/// وقت بصيغة 12 ساعة بالعربي («9:00 م») — `TimeOfDay.format` يقلب «AM/PM» في الاتجاه من اليمين لليسار.
String fmtTime(TimeOfDay t) {
  final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
  return '$h:${t.minute.toString().padLeft(2, '0')} ${t.period == DayPeriod.am ? 'ص' : 'م'}';
}
