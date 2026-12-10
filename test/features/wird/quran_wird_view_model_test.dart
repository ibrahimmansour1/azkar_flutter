import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/core/storage/prefs_store.dart';
import 'package:azkar/features/activity/data/activity_log.dart';
import 'package:azkar/features/wird/presentation/quran_wird_view_model.dart';
import '../../helpers/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrefsStore prefs;
  Future<(QuranWirdViewModel, ActivityLog)> make([Map<String, Object> v = const {}]) async {
    prefs = await memPrefs(v);
    final log = ActivityLog(prefs)..load();
    return (QuranWirdViewModel(prefs, log)..load(), log);
  }

  test('wAdd below goal does not complete the quran habit; reaching goal does', () async {
    final (vm, log) = await make({'wGoal': 5});
    await vm.wAdd(3);
    expect(vm.wToday(), 3);
    expect(log.hDone('quran'), isFalse);
    await vm.wAdd(2);
    expect(log.hDone('quran'), isTrue);
  });

  test('wAdd negative cannot go below zero today and un-completes the habit', () async {
    final (vm, log) = await make({'wGoal': 2});
    await vm.wAdd(2);
    await vm.wAdd(-10);
    expect(vm.wToday(), 0);
    expect(log.hDone('quran'), isFalse);
    expect(vm.wPos, 1);
  });

  test('position wraps and counts a khatma', () async {
    final (vm, _) = await make({'wPos': 603, 'wGoal': 5});
    await vm.wAdd(5);
    expect(vm.wPos, 4);
    expect(vm.wKhatmas, 1);
  });

  test('wSetGoal re-evaluates today (lower goal completes the habit)', () async {
    final (vm, log) = await make({'wGoal': 10});
    await vm.wAdd(4);
    expect(log.hDone('quran'), isFalse);
    await vm.wSetGoal(4);
    expect(log.hDone('quran'), isTrue);
  });

  test('state survives a reload', () async {
    final (vm, log) = await make({'wGoal': 5});
    await vm.wAdd(7);
    final fresh = QuranWirdViewModel(prefs, log)..load();
    expect(fresh.wToday(), 7);
    expect(fresh.wPos, 8);
  });

  test('applyPending adds pages for a past date', () async {
    final (vm, _) = await make({'wGoal': 5});
    vm.applyPending('2026-01-01', 6);
    expect(vm.wDays['2026-01-01'], 6);
    expect(vm.wPos, 7);
  });
}
