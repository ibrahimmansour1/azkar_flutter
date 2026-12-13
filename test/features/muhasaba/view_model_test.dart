import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:azkar/features/muhasaba/data/auto_signals.dart';
import 'package:azkar/features/muhasaba/data/muhasaba_db.dart';
import 'package:azkar/features/muhasaba/domain/draft.dart';
import 'package:azkar/features/muhasaba/domain/library.dart';
import 'package:azkar/features/muhasaba/domain/models.dart';
import 'package:azkar/features/muhasaba/domain/presets.dart';
import 'package:azkar/features/muhasaba/domain/rewards.dart';
import 'package:azkar/features/muhasaba/presentation/muhasaba_view_model.dart';

class FakeSignals implements AutoSignals {
  Map<String, double> v = {};
  @override
  Future<Map<String, double>> forDate(DateTime d) async => v;
}

void main() {
  sqfliteFfiInit();
  late MuhasabaDb db;
  late DateTime clock;
  late FakeSignals sig;
  late MuhasabaViewModel vm;

  setUp(() async {
    db = await MuhasabaDb.open(path: inMemoryDatabasePath, factory: databaseFactoryFfi);
    clock = DateTime(2026, 12, 14, 10); // Monday
    sig = FakeSignals();
    vm = MuhasabaViewModel(db, signals: sig, clock: () => clock);
    await vm.load();
  });
  tearDown(() => db.close());

  Future<void> onboard([String preset = 'medium', bool penalties = false]) =>
      vm.finishOnboarding(Draft.fromPreset(presetByKey(preset)!), penalties: penalties);

  test('before onboarding there is no day and no version', () {
    expect(vm.onboarded, isFalse);
    expect(vm.today, isNull);
    expect(vm.current, isNull);
  });

  test('onboarding starts today with the preset snapshot, total 100', () async {
    await onboard();
    expect(vm.onboarded, isTrue);
    expect(vm.today, isNotNull);
    expect(vm.today!.items.length, 11);
    expect(vm.current!.totalPoints, 100);
    expect(vm.liveScore, 0);
  });

  test('recording entries moves the live score', () async {
    await onboard();
    await vm.setEntry('prayers_5', const Entry(v: 5));
    expect(vm.liveScore, 30);
    await vm.setEntry('quran_wird', const Entry(v: 1));
    expect(vm.liveScore, 45);
  });

  test('entries survive a reload (persisted)', () async {
    await onboard();
    await vm.setEntry('prayers_5', const Entry(v: 3));
    final vm2 = MuhasabaViewModel(db, signals: sig, clock: () => clock);
    await vm2.load();
    expect(vm2.entryOf('prayers_5')!.v, 3);
    expect(vm2.liveScore, 18);
  });

  test('closing the day stores score/committed and awards points exactly once', () async {
    await onboard();
    for (final i in vm.today!.items) {
      await vm.setEntry(i.id, Entry(v: i.type == ItemType.count || i.type == ItemType.duration ? i.target.toDouble() : 1));
    }
    final msg = await vm.closeToday();
    expect(msg, isNotEmpty);
    expect(vm.today!.score, 100);
    expect(vm.today!.committed, isTrue);
    expect(vm.balance, 10);
    await vm.closeToday(); // مرة ثانية لا تمنح من جديد
    expect(vm.balance, 10);
  });

  test('customizing applies from tomorrow: today is untouched, tomorrow uses the new set', () async {
    await onboard();
    await vm.setEntry('prayers_5', const Entry(v: 5));
    final before = vm.liveScore;
    final snapshotToday = vm.today!.items.map((e) => e.points).toList();
    final d = vm.draftFromCurrent().setRel('prayers_5', 1).toggle(Library.of('witr')!);
    final v = await vm.saveDraft(d);
    expect(v.effectiveFrom, '2026-12-15');
    expect(vm.today!.items.map((e) => e.points).toList(), snapshotToday);
    expect(vm.liveScore, before);

    clock = DateTime(2026, 12, 15, 9);
    await vm.refresh();
    expect(vm.today!.versionId, v.id);
    expect(vm.today!.items.length, 12);
    // أمس يحتفظ ببصمته
    final yday = (await db.day('2026-12-14'))!;
    expect(yday.items.length, 11);
    expect(yday.items.first.points, snapshotToday.first);
  });

  test('if today has no entries the user can apply the change from today', () async {
    await onboard();
    expect(vm.canApplyToday, isTrue);
    final v = await vm.saveDraft(vm.draftFromCurrent().toggle(Library.of('witr')!), fromToday: true);
    expect(v.effectiveFrom, '2026-12-14');
    expect(vm.today!.items.length, 12);
    await vm.setEntry('prayers_5', const Entry(v: 1));
    expect(vm.canApplyToday, isFalse);
    final v2 = await vm.saveDraft(vm.draftFromCurrent().toggle(Library.of('duha')!), fromToday: true);
    expect(v2.effectiveFrom, '2026-12-15'); // رُفض «من النهارده» لأن فيه تسجيل
  });

  test('changing weights never rewrites a closed day (score and streak flag stay)', () async {
    await onboard();
    await vm.setEntry('prayers_5', const Entry(v: 5));
    await vm.setEntry('quran_wird', const Entry(v: 1));
    await vm.closeToday();
    final stored = vm.today!.score;
    final committedBefore = vm.today!.committed;
    await vm.saveDraft(vm.draftFromCurrent().setRel('prayers_5', 1).setRel('quran_wird', 10));
    final again = (await db.day('2026-12-14'))!;
    expect(again.score, stored);
    expect(again.committed, committedBefore);
  });

  test('streak counts closed committed days across days', () async {
    await onboard();
    for (var i = 0; i < 3; i++) {
      clock = DateTime(2026, 12, 14 + i, 20);
      await vm.refresh();
      for (final it in vm.today!.items) {
        await vm.setEntry(it.id, Entry(v: it.type == ItemType.count || it.type == ItemType.duration ? it.target.toDouble() : 1));
      }
      await vm.closeToday();
    }
    expect(vm.streak, 3);
    expect(vm.balance, greaterThanOrEqualTo(30 + 5)); // 3 أيام + مكافأة سلسلة 3
  });

  test('old unreviewed days are closed automatically without a penalty', () async {
    await onboard('medium', true);
    await vm.setEntry('prayers_5', const Entry(v: 1));
    clock = DateTime(2026, 12, 16, 9);
    await vm.refresh();
    final old = (await db.day('2026-12-14'))!;
    expect(old.accounted, isTrue);
    expect(old.score, isNotNull);
    expect(vm.pending, isEmpty);
  });

  test('penalty is only suggested after the user reviews, when enabled and score is low', () async {
    await onboard('medium', true);
    await vm.setEntry('prayers_5', const Entry(v: 1));
    await vm.closeToday();
    expect(vm.openPending.length, 1);
    final p = vm.openPending.first;
    await vm.resolvePending(p.id, PendingStatus.waived);
    expect(vm.openPending, isEmpty);
    expect(vm.pending.single.status, PendingStatus.waived);
  });

  test('no penalty when the user did not enable penalties', () async {
    await onboard('medium', false);
    await vm.setEntry('prayers_5', const Entry(v: 1));
    await vm.closeToday();
    expect(vm.pending, isEmpty);
  });

  test('sensitive slips never create a penalty', () async {
    await vm.finishOnboarding(Draft.empty().toggle(Library.of('no_gheebah')!).toggle(Library.of('prayers_5')!), penalties: true);
    await vm.setEntry('prayers_5', const Entry(v: 5));
    await vm.setEntry('no_gheebah', const Entry(v: 0.3));
    await vm.closeToday();
    expect(vm.pending, isEmpty);
  });

  test('reward claim deducts points, and refuses politely when short', () async {
    await onboard();
    expect(await vm.claimReward('r_hobby'), contains('محتاج'));
    await db.addPoints('t', 50, 'test');
    await vm.refresh();
    expect(await vm.claimReward('r_hobby'), isNull);
    expect(vm.balance, 30);
  });

  test('auto items follow the app signals; manual items are not overwritten', () async {
    sig.v = {'prayers_5': 4, 'adhkar_morning': 1};
    await onboard();
    expect(vm.entryOf('prayers_5')!.v, 4); // تلقائي + تأكيد: يُملأ مبدئيًا
    expect(vm.entryOf('adhkar_morning')!.v, 1);
    await vm.setEntry('prayers_5', const Entry(v: 5)); // المستخدم يؤكد/يعدّل
    await vm.refresh();
    expect(vm.entryOf('prayers_5')!.v, 5);
    sig.v = {'adhkar_morning': 0};
    await vm.refresh();
    expect(vm.entryOf('adhkar_morning')!.v, 0); // تلقائي بحت يتبع المصدر
    expect(vm.entryOf('sadaqa'), isNull);
  });

  test('restoring an old version creates a new version effective tomorrow', () async {
    await onboard();
    final first = vm.versions.first;
    await vm.saveDraft(vm.draftFromCurrent().toggle(Library.of('witr')!));
    await vm.restoreVersion(first.id);
    expect(vm.versions.length, 3);
    expect(vm.versions.last.items.length, 11);
    expect(vm.versions.last.effectiveFrom, '2026-12-15');
  });

  test('custom items persist and can be added to a draft', () async {
    await onboard();
    final c = await vm.addCustom(name: 'قراءة ورد من كتاب', type: ItemType.count, target: 10, weight: 4);
    final vm2 = MuhasabaViewModel(db, signals: sig, clock: () => clock);
    await vm2.load();
    expect(vm2.customs.single.name, 'قراءة ورد من كتاب');
    final d = vm.draftFromCurrent().toggle(c);
    expect(d.has(c.id), isTrue);
    expect(d.total, 100);
  });

  test('day excuse removes the day from scoring and from breaking the streak', () async {
    await onboard();
    await vm.setDayExcused(true);
    expect(vm.liveScore, isNull);
    await vm.closeToday();
    expect(vm.today!.committed, isFalse);
    expect(vm.today!.accounted, isTrue);
  });

  test('wipe removes everything and returns to first-run', () async {
    await onboard();
    await vm.setEntry('prayers_5', const Entry(v: 5));
    await vm.wipeEverything();
    expect(vm.onboarded, isFalse);
    final vm2 = MuhasabaViewModel(db, signals: sig, clock: () => clock);
    await vm2.load();
    expect(vm2.versions, isEmpty);
    expect(vm2.today, isNull);
  });

  test('three weeks under 40 suggests fewer items, not more effort', () async {
    await onboard();
    for (var i = 0; i < 21; i++) {
      final d = DateTime(2026, 12, 14).subtract(Duration(days: i));
      final r = DayRecord(date: '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}', versionId: 'x', items: const [], score: 20, accounted: true);
      vm.days[r.date] = r;
    }
    expect(vm.suggestFewerItems, isTrue);
  });
}
