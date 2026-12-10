import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/data/models/app_models.dart';
import 'package:azkar/features/athar/presentation/athar_view_model.dart';
import '../../helpers/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('athar add then remove persists', () async {
    final prefs = await memPrefs();
    final vm = AtharViewModel(prefs)..load();
    vm.refl.add(Reflection(id: 1, surah: 2, ayah: 255, ts: 1));
    await vm.change();
    expect((AtharViewModel(prefs)..load()).refl.single.ayah, 255);
    vm.refl.clear();
    await vm.change();
    expect((AtharViewModel(prefs)..load()).refl, isEmpty);
  });
  test('corrupt athar json loads as empty', () async {
    final vm = AtharViewModel(await memPrefs({'refl': '{{'}))..load();
    expect(vm.refl, isEmpty);
  });
}
