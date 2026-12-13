import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/features/time/domain/time_models.dart';

void main() {
  group('lessPhoneFraction (spec 14.2)', () {
    const lim = 180;
    int ms(int min) => min * 60000;
    test('under the limit is a full score, no bonus for tiny use', () {
      expect(lessPhoneFraction(usedMs: ms(30), limitMin: lim), 1);
      expect(lessPhoneFraction(usedMs: ms(180), limitMin: lim), 1);
    });
    test('20% over gives 80%, double gives zero', () {
      expect(lessPhoneFraction(usedMs: ms(216), limitMin: lim), closeTo(0.8, 1e-9));
      expect(lessPhoneFraction(usedMs: ms(360), limitMin: lim), 0);
      expect(lessPhoneFraction(usedMs: ms(900), limitMin: lim), 0);
    });
    test('using phone in quiet hours halves it', () {
      expect(lessPhoneFraction(usedMs: ms(60), limitMin: lim, quietUseMs: ms(10), quietOn: true), 0.5);
      expect(lessPhoneFraction(usedMs: ms(60), limitMin: lim, quietUseMs: ms(2), quietOn: true), 1);
      expect(lessPhoneFraction(usedMs: ms(60), limitMin: lim, quietUseMs: ms(10), quietOn: false), 1);
    });
  });

  group('humanDuration uses respectful units', () {
    test('examples from the spec', () {
      expect(humanDuration(180 * 60000), '3 ساعات');
      expect(humanDuration(100 * 60000), 'ساعة و40 دقيقة');
      expect(humanDuration(160 * 60000), 'ساعتين و40 دقيقة');
      expect(humanDuration(45 * 60000), '45 دقيقة');
      expect(humanDuration(60 * 60000), 'ساعة');
      expect(humanDuration(0), 'أقل من دقيقة');
    });
  });

  group('week summary describes, never judges', () {
    test('lower than last week', () {
      final w = WeekSummary(List.filled(7, 120 * 60000), 160 * 60000);
      expect(w.diff, -40 * 60000);
      expect(w.sentence, contains('أقل من الأسبوع اللي فات بـ40 دقيقة'));
    });
    test('forbidden words never appear', () {
      for (final w in [WeekSummary(List.filled(7, 600 * 60000), 60 * 60000), WeekSummary(const [], 0)]) {
        expect(w.sentence, isNot(contains('إدمان')));
        expect(w.sentence, isNot(contains('بتضيع')));
      }
    });
  });

  test('top apps are sorted and capped at five', () {
    final l = [for (var i = 1; i <= 8; i++) AppUsage('p$i', 'a$i', 'other', i * 1000, 1)];
    final t = topApps(l);
    expect(t.length, 5);
    expect(t.first.pkg, 'p8');
  });

  test('guard json carries rules, limits, exemptions and the master switch', () {
    final j = jsonDecode(guardJson(
      const TimeSettings(exempt: ['com.x'], graceDow: 6),
      [const BlockRule(id: 'r1', name: 'إنستجرام', target: 'pkg:com.instagram.android', kind: RuleKind.timeLimit, limitMin: 45)],
      [const LimitRule('l1', 'الكل', 'all', 180)],
    )) as Map;
    expect(j['enabled'], true);
    expect(j['graceDow'], 6);
    expect(j['exempt'], ['com.x']);
    expect((j['rules'] as List).single['kind'], 'time_limit');
    expect((j['limits'] as List).single['limitMin'], 180);
  });

  test('rule json round trip keeps every kind', () {
    for (final k in RuleKind.values) {
      final r = BlockRule(id: 'a', name: 'n', target: 'all', kind: k, limitMin: 5, from: 60, to: 120, days: const [1, 2]);
      expect(BlockRule.fromJson(r.toJson()).kind, k);
    }
  });
}
