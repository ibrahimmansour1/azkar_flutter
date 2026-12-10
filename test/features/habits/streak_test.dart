import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/features/habits/domain/streak.dart';

void main() {
  final today = DateTime(2026, 12, 9); // Wednesday
  bool all(DateTime d) => true;
  Set<String> keys(List<int> daysAgo) => {for (final n in daysAgo) '2026-12-${(9 - n).toString().padLeft(2, '0')}'};

  test('counts consecutive days ending today', () {
    expect(streakOf(applies: all, doneKeys: keys([0, 1, 2]), today: today), 3);
  });
  test('survives today not yet done (counts to yesterday)', () {
    expect(streakOf(applies: all, doneKeys: keys([1, 2]), today: today), 2);
  });
  test('breaks on a gap', () {
    expect(streakOf(applies: all, doneKeys: keys([0, 1, 3]), today: today), 2);
  });
  test('days the habit does not apply to are skipped', () {
    // applies only Mon(1)/Wed(3): done Wed 9 and Mon 7; Tue 8 skipped
    bool monWed(DateTime d) => d.weekday == 1 || d.weekday == 3;
    expect(streakOf(applies: monWed, doneKeys: keys([0, 2]), today: today), 2);
  });
  test('nothing done is zero', () {
    expect(streakOf(applies: all, doneKeys: {}, today: today), 0);
  });
}
