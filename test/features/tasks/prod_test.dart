import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/features/activity/data/activity_log.dart';
import 'package:azkar/features/dhikr/presentation/items_view_model.dart';
import 'package:azkar/features/wird/presentation/quran_wird_view_model.dart';
import 'package:azkar/features/tasks/presentation/productivity_view_model.dart';
import '../../helpers/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Prod> make([Map<String, Object> v = const {}]) async {
    final p = await memPrefs(v);
    final log = ActivityLog(p)..load();
    final prod = Prod(ItemsViewModel(p, log)..load(), QuranWirdViewModel(p, log)..load(), RecordingPlatform());
    await prod.load();
    return prod;
  }

  test('quickAdd creates a task that survives a reload', () async {
    final prod = await make();
    await prod.quickAdd('مراجعة الحفظ');
    expect(prod.tasks.map((t) => t.title), contains('مراجعة الحفظ'));
    final again = Prod(prod.dhikr, prod.wirdVm, RecordingPlatform());
    await again.load();
    expect(again.tasks.map((t) => t.title), contains('مراجعة الحفظ'));
  });

  test('toggle completes then re-opens a task', () async {
    final prod = await make();
    await prod.quickAdd('مهمة');
    final t = prod.tasks.firstWhere((e) => e.title == 'مهمة');
    await prod.toggle(t);
    expect(t.done, isTrue);
    await prod.toggle(t);
    expect(t.done, isFalse);
  });

  test('deleteTask removes it', () async {
    final prod = await make();
    await prod.quickAdd('للحذف');
    final t = prod.tasks.firstWhere((e) => e.title == 'للحذف');
    await prod.deleteTask(t);
    expect(prod.tasks.where((e) => e.title == 'للحذف'), isEmpty);
  });

  test('corrupt stored tasks do not crash load', () async {
    final prod = await make({'tasks': '{{bad', 'tlog': 'x'});
    expect(prod.tasks, isA<List>());
  });
}
