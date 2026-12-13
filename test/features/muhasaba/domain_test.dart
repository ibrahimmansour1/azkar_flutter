import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/features/muhasaba/domain/draft.dart';
import 'package:azkar/features/muhasaba/domain/library.dart';
import 'package:azkar/features/muhasaba/domain/library_data.dart';
import 'package:azkar/features/muhasaba/domain/models.dart';
import 'package:azkar/features/muhasaba/domain/presets.dart';
import 'package:azkar/features/muhasaba/domain/rewards.dart';
import 'package:azkar/features/muhasaba/domain/scoring.dart';
import 'package:azkar/features/muhasaba/domain/streak.dart';

DayRecord day(String date, Draft d, Map<String, Entry> e, {bool excused = false}) =>
    DayRecord(date: date, versionId: 'v', items: d.items, entries: e, excusedDay: excused);

void main() {
  group('library', () {
    test('79 items in 12 groups, each with a line description and weight 1..10', () {
      expect(kLibrary.length, 79);
      final groups = {for (final i in Library.all.take(79)) i.group};
      expect(groups.length, 12);
      for (final i in Library.all) {
        expect(i.desc.trim(), isNotEmpty, reason: i.id);
        expect(i.weight, inInclusiveRange(1, 10), reason: i.id);
      }
    });
    test('ids are unique and upgrades point at real parents', () {
      expect(Library.byId.length, Library.all.length);
      for (final i in Library.all.where((e) => e.parent != null)) {
        expect(Library.byId.containsKey(i.parent), isTrue, reason: i.id);
      }
    });
    test('avoid group is entirely sensitive; others are not', () {
      for (final i in Library.all) {
        expect(i.sensitive, i.group == Group.avoid, reason: i.id);
      }
    });
    test('upgrades are hidden from the top-level group list', () {
      final ids = Library.byGroup(Group.prayers).map((e) => e.id);
      expect(ids, isNot(contains('pray_mosque')));
      expect(Library.upgradesOf('prayers_5').map((e) => e.id), containsAll(['pray_mosque', 'pray_first_row', 'pray_takbeer', 'pray_early']));
    });
  });

  group('presets', () {
    test('six presets with the counts from the spec', () {
      expect({for (final p in kPresets) p.key: p.items.length}, {'basic': 6, 'medium': 11, 'advanced': 19, 'ramadan': 12, 'student': 12, 'busy': 10});
    });
    test('every preset item exists and every preset distributes to exactly 100', () {
      for (final p in kPresets) {
        final d = Draft.fromPreset(p);
        expect(d.total, 100, reason: p.key);
        expect(d.activeCount, p.items.length);
        for (final i in d.items) {
          expect(Library.of(i.id), isNotNull, reason: '${p.key}/${i.id}');
        }
      }
    });
    test('basic preset gives the spec points (31/22/13/13/9/12)', () {
      expect(Draft.fromPreset(presetByKey('basic')!).items.map((e) => e.points).toList(), [31, 22, 13, 13, 9, 12]);
    });
  });

  group('draft', () {
    test('50 random selections always total exactly 100', () {
      final r = Random(7);
      final pool = Library.all.where((e) => e.parent == null).toList();
      for (var t = 0; t < 50; t++) {
        var d = Draft.empty();
        final n = 1 + r.nextInt(20);
        for (final s in (List.of(pool)..shuffle(r)).take(n)) {
          d = d.toggle(s);
        }
        d = d.setRel(d.base.first.id, 1 + r.nextInt(10));
        expect(d.total, 100, reason: 'trial $t n=${d.activeCount}');
        for (final i in d.base) {
          expect(i.points, greaterThanOrEqualTo(1));
        }
      }
    });
    test('toggling a base off removes its folded upgrades', () {
      var d = Draft.empty().toggle(Library.of('prayers_5')!).toggle(Library.of('pray_mosque')!);
      expect(d.has('pray_mosque'), isTrue);
      expect(d.total, 100);
      expect(d.base.length, 1);
      d = d.toggle(Library.of('prayers_5')!);
      expect(d.items, isEmpty);
    });
    test('upgrade cannot be added without its base', () {
      expect(Draft.empty().toggle(Library.of('pray_mosque')!).items, isEmpty);
    });
    test('editing a preset turns it into custom', () {
      final d = Draft.fromPreset(presetByKey('medium')!);
      expect(d.presetKey, 'medium');
      expect(d.toggle(Library.of('witr')!).presetKey, 'custom');
    });
    test('makeStandalone turns an upgrade into a counted item', () {
      var d = Draft.empty().toggle(Library.of('prayers_5')!).toggle(Library.of('pray_mosque')!);
      d = d.makeStandalone('pray_mosque');
      expect(d.base.length, 2);
      expect(d.total, 100);
    });
    test('cap of 20 active items', () {
      var d = Draft.empty();
      for (final s in Library.all.where((e) => e.parent == null).take(25)) {
        d = d.toggle(s);
      }
      expect(d.activeCount, kMaxActive);
      expect(d.canAdd, isFalse);
    });
    test('manual points do not block saving: total != 100 is allowed and flagged', () {
      var d = Draft.fromPreset(presetByKey('basic')!).setPoints('sadaqa', 15);
      expect(d.absolute, isTrue);
      expect(d.total, 106);
      expect(d.balanced, isFalse);
      expect(d.diff, -6);
      d = d.redistribute();
      expect(d.total, 100);
    });
    test('an item above 40% of the day is reported (warning only)', () {
      final d = Draft.empty().toggle(Library.of('prayers_5')!).toggle(Library.of('sadaqa')!).setPoints('prayers_5', 70).setPoints('sadaqa', 30);
      expect(d.heavy.map((e) => e.id), ['prayers_5']);
    });
    test('version round-trips through json with the same points', () {
      final d = Draft.fromPreset(presetByKey('advanced')!);
      final v = d.toVersion(id: 'v1', effectiveFrom: '2026-12-14', createdAt: 5);
      final back = ItemSetVersion.fromJson(v.toJson());
      expect(back.totalPoints, 100);
      expect(back.items.map((e) => e.id), v.items.map((e) => e.id));
      expect(back.effectiveFrom, '2026-12-14');
    });
  });

  group('scoring', () {
    final med = Draft.fromPreset(presetByKey('medium')!);

    test('a full day is exactly 100 and an empty day is 0', () {
      final full = {for (final i in med.base) i.id: Entry(v: i.type == ItemType.count || i.type == ItemType.duration ? i.target.toDouble() : 1)};
      expect(scoreDay(day('2026-12-10', med, full)), 100);
      expect(scoreDay(day('2026-12-10', med, {})), 0);
    });
    test('fast_sunnah is a normal item on any day; excused items leave the denominator', () {
      final e = {'prayers_5': const Entry(v: 5), 'fast_sunnah': const Entry(excused: true)};
      final s = scoreDay(day('2026-12-10', med, e))!;
      // prayers = 30 of (100-8) = 32.6%
      expect(s, (30 / 92 * 100).round());
    });
    test('prayers partial: 3 of 5 on time is 60% of that item', () {
      final d = Draft.empty().toggle(Library.of('prayers_5')!);
      expect(scoreDay(day('2026-12-10', d, {'prayers_5': const Entry(v: 3)})), 60);
    });
    test('prayer upgrades are worth up to 20% inside the item (not extra)', () {
      var d = Draft.empty().toggle(Library.of('prayers_5')!).toggle(Library.of('pray_mosque')!);
      expect(scoreDay(day('2026-12-10', d, {'prayers_5': const Entry(v: 5)})), 80); // الأساس وحده 80٪
      expect(scoreDay(day('2026-12-10', d, {'prayers_5': const Entry(v: 5, up: {'pray_mosque': 5})})), 100);
      expect(scoreDay(day('2026-12-10', d, {'prayers_5': const Entry(v: 5, up: {'pray_mosque': 2})})), 88);
    });
    test('count items score by fraction of target', () {
      final d = Draft.empty().toggle(Library.of('istighfar_100')!);
      expect(scoreDay(day('2026-12-10', d, {'istighfar_100': const Entry(v: 40)})), 40);
      expect(scoreDay(day('2026-12-10', d, {'istighfar_100': const Entry(v: 400)})), 100);
    });
    test('amount items score by done, not by how much was paid', () {
      final d = Draft.empty().toggle(Library.of('sadaqa')!);
      expect(scoreDay(day('2026-12-10', d, {'sadaqa': const Entry(v: 1, amount: 1)})), 100);
      expect(scoreDay(day('2026-12-10', d, {'sadaqa': const Entry(v: 1, amount: 1000)})), 100);
    });
    test('sensitive items never shock to zero: a slip only costs part of the score', () {
      final d = Draft.empty().toggle(Library.of('no_gheebah')!);
      expect(scoreDay(day('2026-12-10', d, {'no_gheebah': const Entry(v: kRateLow)})), 30);
      expect(scoreDay(day('2026-12-10', d, {'no_gheebah': const Entry(v: kRateMid)})), 60);
    });
    test('weekday-only items (Mon/Thu fasting) leave the denominator on other days', () {
      var d = Draft.empty().toggle(Library.of('fast_sunnah')!).toggle(Library.of('fast_mon_thu')!).toggle(Library.of('sadaqa')!);
      d = d.makeStandalone('fast_mon_thu');
      // 2026-12-14 is a Monday, 2026-12-15 Tuesday
      expect(DateTime(2026, 12, 14).weekday, DateTime.monday);
      final tue = scoreDay(day('2026-12-15', d, {'sadaqa': const Entry(v: 1)}))!;
      final mon = scoreDay(day('2026-12-14', d, {'sadaqa': const Entry(v: 1)}))!;
      expect(tue, greaterThan(mon));
    });
    test('seasonal items only count in their season', () {
      final d = Draft.fromPreset(presetByKey('ramadan')!);
      // خارج رمضان: بنود رمضان تخرج من المقام، فصلاة كاملة وحدها 100 من بقية البنود المنطبقة
      final act = activeItems(day('2026-12-10', d, {}));
      expect(act.any((e) => e.id == 'ramadan_fast'), isFalse);
      expect(act.any((e) => e.id == 'prayers_5'), isTrue);
    });
    test('hijri conversion lands in Ramadan in March 2025 and Shawwal in April 2025', () {
      expect(hijriOf(DateTime(2025, 3, 10)).m, 9);
      expect(hijriOf(DateTime(2025, 4, 10)).m, 10);
    });
    test('excused whole day has no score; day with no applicable items has no score', () {
      expect(scoreDay(day('2026-12-10', med, {}, excused: true)), isNull);
      expect(scoreDay(day('2026-12-10', Draft.empty(), {})), isNull);
    });
    test('a saved day snapshot keeps its score after the live draft changes', () {
      final saved = closeDay(day('2026-12-10', med, {'prayers_5': const Entry(v: 5)}));
      final changed = med.setRel('prayers_5', 1); // تغيير وزن بعد الحفظ
      expect(changed.base.first.points, isNot(saved.items.first.points));
      expect(scoreDay(saved), saved.score);
    });
  });

  group('streak', () {
    DayRecord c(String d) => DayRecord(date: d, versionId: 'v', items: const [], committed: true, accounted: true, score: 80);
    Map<String, DayRecord> m(List<String> ds) => {for (final d in ds) d: c(d)};
    final today = DateTime(2026, 12, 14);

    test('counts consecutive committed days; today unfinished does not break', () {
      expect(muhasabaStreak(m(['2026-12-13', '2026-12-12', '2026-12-11']), today), 3);
    });
    test('today counts when committed', () {
      expect(muhasabaStreak(m(['2026-12-14', '2026-12-13']), today), 2);
    });
    test('one missed day per 7 is forgiven, two within a week break it', () {
      expect(muhasabaStreak(m(['2026-12-13', '2026-12-11', '2026-12-10']), today), 3); // 12 فائت (مسموح)
      expect(muhasabaStreak(m(['2026-12-13', '2026-12-10', '2026-12-09']), today), 1); // 12 و11 فائتان
    });
    test('an excused day neither counts nor breaks', () {
      final days = m(['2026-12-13', '2026-12-11']);
      days['2026-12-12'] = const DayRecord(date: '2026-12-12', versionId: 'v', items: [], excusedDay: true);
      expect(muhasabaStreak(days, today), 2);
    });
    test('reads the stored committed flag, so reweighting cannot change it', () {
      final stored = c('2026-12-13');
      expect(muhasabaStreak({'2026-12-13': stored}, today), 1);
    });
  });

  group('rewards', () {
    test('points only above the commitment threshold', () {
      expect(pointsForDay(59), 0);
      expect(pointsForDay(60), 6);
      expect(pointsForDay(100), 10);
      expect(pointsForDay(null), 0);
    });
    test('streak bonuses at milestones only', () {
      expect(streakBonus(7), 20);
      expect(streakBonus(8), 0);
    });
    test('penalty only when enabled, recorded, and below the threshold', () {
      expect(shouldPenalize(enabled: false, score: 10, hadEntries: true), isFalse);
      expect(shouldPenalize(enabled: true, score: 10, hadEntries: false), isFalse);
      expect(shouldPenalize(enabled: true, score: 39, hadEntries: true), isTrue);
      expect(shouldPenalize(enabled: true, score: 40, hadEntries: true), isFalse);
    });
    test('penalty rotates among enabled ones and is null when none', () {
      expect(pickPenalty([], 0), isNull);
      final a = pickPenalty(kDefaultConsequences, 0)!;
      final b = pickPenalty(kDefaultConsequences, 1)!;
      expect(a.id, isNot(b.id));
      expect(a.kind, ConsKind.penalty);
    });
    test('day messages never shame and never compare', () {
      for (final s in [0, 20, 45, 70, 95]) {
        final m = dayMessage(s);
        expect(m, isNot(contains('فشل')));
        expect(m, isNot(contains('إدمان')));
        expect(m, isNot(contains('أغلب')));
      }
    });
  });
}
