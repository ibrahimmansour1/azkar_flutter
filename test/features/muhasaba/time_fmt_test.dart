import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/features/muhasaba/presentation/time_fmt.dart';

void main() {
  test('12-hour Arabic time, midnight and noon are 12', () {
    expect(fmtTime(const TimeOfDay(hour: 21, minute: 0)), '9:00 م');
    expect(fmtTime(const TimeOfDay(hour: 0, minute: 5)), '12:05 ص');
    expect(fmtTime(const TimeOfDay(hour: 12, minute: 30)), '12:30 م');
    expect(fmtTime(const TimeOfDay(hour: 7, minute: 9)), '7:09 ص');
  });
}
