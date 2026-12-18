import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/core/storage/prefs_store.dart';
import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/data/models/app_models.dart';
import 'package:azkar/data/models/library_data.dart';
import 'package:azkar/data/models/static_data.dart';
import 'package:azkar/features/activity/data/activity_log.dart';
import 'package:azkar/features/dhikr/presentation/items_view_model.dart';
import '../../helpers/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(Library.load);

  late PrefsStore prefs;
  Future<(ItemsViewModel, ActivityLog)> make([Map<String, Object> v = const {}]) async {
    prefs = await memPrefs(v);
    final log = ActivityLog(prefs)..load();
    return (ItemsViewModel(prefs, log, rnd: Random(1))..load(), log);
  }

  test('empty storage loads the default dhikrs', () async {
    final (vm, _) = await make();
    expect(vm.items.length, defaultDhikrs.length);
  });

  test('defaults are persisted on first load so the native overlay can read them', () async {
    await make();
    await Future<void>.delayed(Duration.zero);
    expect(prefs.raw.getString('items'), isNotNull);
  });

  test('pick never repeats the previous item when more than one is on', () async {
    final (vm, _) = await make();
    var prev = vm.pick()!.id;
    for (var i = 0; i < 30; i++) {
      final n = vm.pick()!.id;
      expect(n, isNot(prev));
      prev = n;
    }
  });

  test('pick returns null when every item is off', () async {
    final (vm, _) = await make();
    for (final i in vm.items) { i.on = false; }
    expect(vm.pick(), isNull);
  });

  test('record appends to hist and persists', () async {
    final (vm, log) = await make();
    await vm.record('سبحان الله', 33, 'unlock');
    expect(log.hist.single.count, 33);
    final reloaded = ActivityLog(prefs)..load();
    expect(reloaded.hist.single.text, 'سبحان الله');
  });

  test('record with count 0 is ignored', () async {
    final (vm, log) = await make();
    await vm.record('x', 0, 'unlock');
    expect(log.hist, isEmpty);
  });

  test('bump caps at the routine target and finishing every item marks the day habit', () async {
    final (vm, log) = await make();
    const c = Cat.morning;
    final rs = routines[c]!;
    for (var i = 0; i < rs.length; i++) {
      for (var n = 0; n < rs[i].count + 2; n++) { await vm.bump(c, i); }
      expect(vm.done(c, i), rs[i].count);
    }
    expect(log.hdays[c.name], contains(dayKey()));
  });

  test('resetDay clears the progress of that category only', () async {
    final (vm, _) = await make();
    await vm.bump(Cat.morning, 0);
    await vm.bump(Cat.evening, 0);
    await vm.resetDay(Cat.morning);
    expect(vm.done(Cat.morning, 0), 0);
    expect(vm.done(Cat.evening, 0), 1);
  });
}
