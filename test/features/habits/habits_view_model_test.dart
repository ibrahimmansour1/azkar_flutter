import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/core/storage/prefs_store.dart';
import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/features/activity/data/activity_log.dart';
import 'package:azkar/features/habits/presentation/habits_view_model.dart';
import '../../helpers/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrefsStore prefs;
  late ActivityLog log;
  Future<HabitsViewModel> make([Map<String, Object> v = const {}]) async {
    prefs = await memPrefs(v);
    log = ActivityLog(prefs)..load();
    return HabitsViewModel(prefs, log)..load();
  }

  test('setHabit for a past date persists and is read back by a fresh instance', () async {
    final vm = await make();
    final d = DateTime.now().subtract(const Duration(days: 5));
    await vm.setHabit('fajr', true, d);
    expect(vm.hDone('fajr', d), isTrue);
    final fresh = ActivityLog(prefs)..load();
    expect(fresh.hDone('fajr', d), isTrue);
  });

  test('toggleHabit flips the state', () async {
    final vm = await make();
    await vm.toggleHabit('x');
    expect(vm.hDone('x'), isTrue);
    await vm.toggleHabit('x');
    expect(vm.hDone('x'), isFalse);
  });

  test('custom habit add then remove clears its days too', () async {
    final vm = await make();
    await vm.addCustomHabit('قراءة', 'star', 'worship');
    final h = vm.custom.single;
    await vm.setHabit(h.id, true);
    await vm.removeCustomHabit(h.id);
    expect(vm.custom, isEmpty);
    expect(vm.hdays.containsKey(h.id), isFalse);
  });

  test('hidden habit disappears from habitsOf and returns when unhidden', () async {
    final vm = await make();
    final first = vm.habitsOf('worship').first;
    await vm.setHidden(first.id, true);
    expect(vm.habitsOf('worship').map((h) => h.id), isNot(contains(first.id)));
    await vm.setHidden(first.id, false);
    expect(vm.habitsOf('worship').map((h) => h.id), contains(first.id));
  });

  test('streak counts today and the previous consecutive days', () async {
    final vm = await make();
    final h = vm.habitsOf('worship').firstWhere((h) => h.days == null);
    final now = DateTime.now();
    for (var i = 0; i < 3; i++) { await vm.setHabit(h.id, true, now.subtract(Duration(days: i))); }
    expect(vm.streak(h), 3);
    expect(dayKey(now), isNotEmpty);
  });

  test('corrupt stored habits fall back to empty instead of throwing', () async {
    final vm = await make({'custom': '{bad', 'iconov': '[1', 'hdays': 'zzz'});
    expect(vm.custom, isEmpty);
    expect(vm.iconOv, isEmpty);
  });
}
