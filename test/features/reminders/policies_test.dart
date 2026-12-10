import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/features/reminders/domain/reminder_policy.dart';
import 'package:azkar/features/reminders/domain/silent_policy.dart';

void main() {
  group('ReminderPolicy', () {
    test('validate rejects below minimum and above maximum', () {
      expect(ReminderPolicy.validate(0, const Duration(hours: 5)), isNotNull);
      expect(ReminderPolicy.validate(181, const Duration(hours: 5)), isNotNull);
    });
    test('validate rejects an offset that reaches the neighbouring prayer', () {
      expect(ReminderPolicy.validate(30, const Duration(minutes: 30)), isNotNull);
      expect(ReminderPolicy.validate(29, const Duration(minutes: 30)), isNull);
    });
    test('effective clamps to gap minus one minute and never below 1', () {
      expect(ReminderPolicy.effective(100, const Duration(minutes: 40)), 39);
      expect(ReminderPolicy.effective(5, const Duration(minutes: 40)), 5);
      expect(ReminderPolicy.effective(5, const Duration(minutes: 1)), 1);
    });
    test('maxFor is capped at 180', () {
      expect(ReminderPolicy.maxFor(const Duration(hours: 10)), 180);
    });
  });

  group('SilentWindows', () {
    tearDown(() => SilentWindows.windows = []);
    test('isMuted is true inside a window (start inclusive, end exclusive)', () {
      final a = DateTime(2026, 12, 9, 12), b = DateTime(2026, 12, 9, 12, 15);
      SilentWindows.windows = [(a, b)];
      expect(SilentWindows.isMuted(a), isTrue);
      expect(SilentWindows.isMuted(DateTime(2026, 12, 9, 12, 14)), isTrue);
      expect(SilentWindows.isMuted(b), isFalse);
      expect(SilentWindows.isMuted(a.subtract(const Duration(seconds: 1))), isFalse);
    });
    test('no windows means never muted', () {
      expect(SilentWindows.isMuted(DateTime(2026, 12, 9)), isFalse);
    });
  });
}
