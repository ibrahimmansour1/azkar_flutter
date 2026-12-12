import 'package:azkar/features/muhasaba/domain/weights.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('distributeWeights', () {
    test('standard preset: always sums to exactly 100', () {
      final r = distributeWeights([10, 5, 3, 3, 1, 3, 2, 2, 2, 1, 1]);
      expect(r.reduce((a, b) => a + b), 100);
    });

    test('equal weights split evenly with largest remainder', () {
      final r = distributeWeights([1, 1, 1]);
      expect(r.reduce((a, b) => a + b), 100);
      expect(r.toSet().length <= 2, isTrue);
      expect(r.every((p) => p == 33 || p == 34), isTrue);
    });

    test('proportional order is preserved', () {
      // السقف 40 قد يساوي بين الأكبرين، لكن الترتيب لا ينقلب أبدًا
      final r = distributeWeights([10, 5, 1]);
      expect(r[0] >= r[1] && r[1] > r[2], isTrue, reason: '$r');
      final f = distributeWeights([4, 3, 2, 1]);
      expect(f[0] > f[1] && f[1] > f[2] && f[2] > f[3], isTrue, reason: '$f');
    });

    test('no item exceeds 40 points (when at least 3 items)', () {
      final r = distributeWeights([100, 1, 1]);
      expect(r.reduce((a, b) => a + b), 100);
      expect(r.every((p) => p <= 40), isTrue);
    });

    test('no item gets below 1 point', () {
      final r = distributeWeights([1000, 1, 1, 1]);
      expect(r.reduce((a, b) => a + b), 100);
      expect(r.every((p) => p >= 1), isTrue);
    });

    test('one or two items: cap relaxes so 100 is still reachable', () {
      expect(distributeWeights([5]), [100]);
      final two = distributeWeights([1, 1]);
      expect(two.reduce((a, b) => a + b), 100);
    });

    test('empty list gives empty result', () {
      expect(distributeWeights([]), isEmpty);
    });

    test('sums to 100 for 60 random-ish combinations', () {
      var seed = 7;
      int next() { seed = (seed * 1103515245 + 12345) & 0x7fffffff; return seed; }
      for (var t = 0; t < 60; t++) {
        final n = 1 + next() % 20;
        final w = [for (var i = 0; i < n; i++) 1 + next() % 10];
        final r = distributeWeights(w);
        expect(r.reduce((a, b) => a + b), 100, reason: 'weights=$w -> $r');
        expect(r.every((p) => p >= 1), isTrue, reason: '$w -> $r');
      }
    });

    test('rejects non-positive weights', () {
      expect(() => distributeWeights([1, 0]), throwsArgumentError);
    });
  });

  group('dayScore', () {
    test('full day is 100 whatever the item count', () {
      final s = dayScore([
        ScoredItem(weight: 30, done: 1),
        ScoredItem(weight: 15, done: 1),
      ]);
      expect(s, 100);
    });

    test('partial credit is proportional', () {
      final s = dayScore([ScoredItem(weight: 50, done: 0.5), ScoredItem(weight: 50, done: 1)]);
      expect(s, 75);
    });

    test('excused items leave the denominator', () {
      final s = dayScore([
        ScoredItem(weight: 50, done: 1),
        ScoredItem(weight: 50, done: 0, excused: true),
      ]);
      expect(s, 100);
    });

    test('nothing active is zero, never NaN', () {
      expect(dayScore([]), 0);
      expect(dayScore([ScoredItem(weight: 10, done: 0, excused: true)]), 0);
    });

    test('score is clamped to 0..100', () {
      expect(dayScore([ScoredItem(weight: 10, done: 5)]), 100);
      expect(dayScore([ScoredItem(weight: 10, done: -1)]), 0);
    });
  });
}
