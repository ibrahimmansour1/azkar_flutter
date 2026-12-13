import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:azkar/core/platform/ios_platform_features.dart';
import 'package:azkar/features/muhasaba/data/muhasaba_db.dart';
import 'package:azkar/features/time/data/time_service.dart';
import 'package:azkar/features/time/domain/time_models.dart';

class FakeAndroid extends IosPlatformFeatures {
  bool granted = true;
  String todayJson = '[]';
  final Map<int, String> byStart = {};
  String eventsJson = '[]';
  final pushes = <String>[];
  @override
  Future<Map<String, dynamic>> guardInfo() async => {'a11yAvailable': false, 'a11yEnabled': false, 'overlay': true, 'usage': granted, 'battery': false};
  @override
  Future<bool> usageGranted() async => granted;
  @override
  Future<String> usageToday() async => todayJson;
  @override
  Future<String> usageRange(int a, int b) async => byStart[a] ?? '[]';
  @override
  Future<void> pushGuard(String json) async => pushes.add(json);
  @override
  Future<String> guardEvents() async {
    final r = eventsJson;
    eventsJson = '[]';
    return r;
  }
}

String u(String pkg, String cat, int min) => jsonEncode({'pkg': pkg, 'label': pkg, 'cat': cat, 'ms': min * 60000, 'opens': 3});

void main() {
  sqfliteFfiInit();
  late MuhasabaDb db;
  late FakeAndroid p;
  late TimeService t;

  setUp(() async {
    db = await MuhasabaDb.open(path: inMemoryDatabasePath, factory: databaseFactoryFfi);
    p = FakeAndroid();
    t = TimeService(db, p);
    await t.init();
  });
  tearDown(() => db.close());

  test('tracking is off by default: no usage is read and the phone item stays manual', () async {
    p.todayJson = '[${u('a', 'social', 30)}]';
    await t.refresh();
    expect(t.today, isEmpty);
    expect(await t.lessPhoneValue(DateTime.now()), isNull);
  });

  test('with tracking on, today usage is read from the platform and top apps sorted', () async {
    p.todayJson = '[${u('a', 'social', 30)},${u('b', 'video', 70)}]';
    await t.setTracking(true);
    expect(t.today.length, 2);
    expect(t.todayTotalMs, 100 * 60000);
    expect(topApps(t.today).first.pkg, 'b');
  });

  test('permission missing keeps tracking from reading anything', () async {
    p.granted = false;
    p.todayJson = '[${u('a', 'social', 30)}]';
    await t.setTracking(true);
    expect(t.today, isEmpty);
    expect(await t.lessPhoneValue(DateTime.now()), isNull);
  });

  test('less-phone value follows the spec: under limit 1, 20% over 0.8, double 0', () async {
    await t.updateSettings(const TimeSettings(tracking: true, quietOn: false, dailyLimitMin: 100, socialLimitMin: 1000));
    p.todayJson = '[${u('a', 'other', 60)}]';
    await t.refresh();
    expect(await t.lessPhoneValue(DateTime.now()), 1);
    p.todayJson = '[${u('a', 'other', 120)}]';
    await t.refresh();
    expect((await t.lessPhoneValue(DateTime.now()))!, closeTo(0.8, 1e-9));
    p.todayJson = '[${u('a', 'other', 250)}]';
    await t.refresh();
    expect(await t.lessPhoneValue(DateTime.now()), 0);
  });

  test('social limit also counts (the stricter of the two wins)', () async {
    await t.updateSettings(const TimeSettings(tracking: true, quietOn: false, dailyLimitMin: 1000, socialLimitMin: 30));
    p.todayJson = '[${u('ig', 'social', 60)}]';
    await t.refresh();
    expect(await t.lessPhoneValue(DateTime.now()), 0);
  });

  test('past days are recorded once and never rewritten', () async {
    final now = DateTime(2026, 12, 14, 12);
    await t.setTracking(true);
    final (a, _) = TimeService.dayRange(DateTime(2026, 12, 13));
    p.byStart[a] = '[${u('a', 'social', 40)}]';
    final n1 = await t.recordPastDays(now: now);
    expect(n1, greaterThan(0));
    p.byStart[a] = '[${u('a', 'social', 999)}]'; // لو أُعيد التسجيل لتغيّر الرقم
    await t.recordPastDays(now: now);
    final rows = await db.usageRange('2026-12-13', '2026-12-13');
    expect(rows.single.ms, 40 * 60000);
  });

  test('week summary compares with the previous week', () async {
    final now = DateTime(2026, 12, 14, 12);
    await t.setTracking(true);
    for (var i = 1; i <= 13; i++) {
      final d = DateTime(2026, 12, 14 - i);
      await db.putUsage('2026-12-${(14 - i).toString().padLeft(2, '0')}', [UsageRow('2026-12-${(14 - i).toString().padLeft(2, '0')}', 'a', 'a', 'other', (i <= 6 ? 120 : 160) * 60000, 1)]);
      expect(d.day, 14 - i);
    }
    p.todayJson = '[${u('a', 'other', 120)}]';
    await t.refresh();
    final w = await t.weekSummary(now: now);
    expect(w.days.length, 7);
    expect(w.avg, 120 * 60000);
    expect(w.prevAvg, 160 * 60000);
    expect(w.sentence, contains('أقل'));
  });

  test('block rules are pushed to the platform with the master switch and are removable any time', () async {
    await t.upsertRule(const BlockRule(id: 'r1', name: 'إنستجرام', target: 'pkg:com.instagram.android', kind: RuleKind.timeLimit, limitMin: 45));
    var j = jsonDecode(p.pushes.last) as Map;
    expect((j['rules'] as List).length, 1);
    expect(j['enabled'], true);
    await t.setBlocking(false);
    j = jsonDecode(p.pushes.last) as Map;
    expect(j['enabled'], false);
    await t.removeRule('r1');
    j = jsonDecode(p.pushes.last) as Map;
    expect(j['rules'], isEmpty);
  });

  test('"disabled" event from the block screen turns the master switch off here too', () async {
    await t.upsertRule(const BlockRule(id: 'r1', name: 'x', target: 'all', kind: RuleKind.category, from: -1, to: -1));
    p.eventsJson = jsonEncode([
      {'ts': 1, 'event': 'blocked', 'pkg': 'a', 'rule': 'r1'},
      {'ts': 2, 'event': 'disabled', 'pkg': 'a', 'rule': 'user'},
    ]);
    await t.refresh();
    expect(t.settings.blocking, isFalse);
    expect((await db.events()).length, 2);
  });

  test('timed block creates one rule per category that ends by itself; pause lasts until midnight', () async {
    await t.startTimedBlock(['social', 'video'], 60);
    expect(t.rules.length, 2);
    expect(t.rules.every((r) => r.kind == RuleKind.timed && r.until > DateTime.now().millisecondsSinceEpoch), isTrue);
    await t.pauseForToday();
    expect(t.settings.pauseUntil, greaterThan(DateTime.now().millisecondsSinceEpoch));
    final j = jsonDecode(p.pushes.last) as Map;
    expect(j['pauseUntil'], t.settings.pauseUntil);
  });

  test('calm days earn +2, a full calm week +20, each only once', () async {
    final now = DateTime(2026, 12, 14, 12);
    await t.updateSettings(const TimeSettings(tracking: true, dailyLimitMin: 180));
    for (var i = 1; i <= 8; i++) {
      final k = '2026-12-${(14 - i).toString().padLeft(2, '0')}';
      await db.putUsage(k, [UsageRow(k, 'a', 'a', 'other', 100 * 60000, 1)]);
    }
    final g1 = await t.awardCalm(now: now);
    expect(g1, greaterThan(0));
    expect(await db.balance(), g1);
    expect(await t.awardCalm(now: now), 0);
    expect(g1 >= 20 + 2 * 7, isTrue);
  });

  test('guard config keeps limits for alerts even without block rules', () async {
    await t.updateSettings(const TimeSettings(tracking: true, dailyLimitMin: 120));
    final j = jsonDecode(p.pushes.last) as Map;
    expect((j['limits'] as List).map((e) => e['id']), containsAll(['lim_total', 'lim_social']));
  });
}
