import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/features/settings/presentation/settings_view_model.dart';
import '../../helpers/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('empty storage gives the documented defaults', () async {
    final vm = SettingsViewModel(await memPrefs(), RecordingPlatform())..load();
    expect((vm.theme, vm.interval, vm.unlock, vm.popup, vm.bubbleSize), (0, 15, true, true, 64));
  });

  test('settingsChanged persists and calls platform.apply once with merged extras', () async {
    final prefs = await memPrefs();
    final plat = RecordingPlatform();
    final vm = SettingsViewModel(prefs, plat, extraNative: () => {'wGoal': 9})..load();
    vm.theme = 3;
    vm.interval = 30;
    await vm.settingsChanged();
    expect(plat.applied.length, 1);
    expect(plat.applied.single['interval'], 30);
    expect(plat.applied.single['wGoal'], 9);
    final fresh = SettingsViewModel(prefs, plat)..load();
    expect((fresh.theme, fresh.interval), (3, 30));
  });

  test('change() saves and notifies but does not call platform.apply', () async {
    final plat = RecordingPlatform();
    final vm = SettingsViewModel(await memPrefs(), plat)..load();
    var n = 0;
    vm.addListener(() => n++);
    await vm.change();
    expect(n, 1);
    expect(plat.applied, isEmpty);
  });
}
