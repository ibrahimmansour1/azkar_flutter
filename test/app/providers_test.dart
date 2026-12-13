import 'package:azkar/core/audio/audio_service.dart';
import 'package:azkar/core/l10n/l10n.dart';
import 'package:azkar/features/activity/data/activity_log.dart';
import 'package:azkar/features/adhan/data/adhan_player.dart';
import 'package:azkar/features/adhan/data/muezzin_repository.dart';
import 'package:azkar/features/athar/presentation/athar_view_model.dart';
import 'package:azkar/features/dhikr/presentation/items_view_model.dart';
import 'package:azkar/features/habit_breaker/data/habit_notifier.dart';
import 'package:azkar/features/habit_breaker/data/habit_store.dart';
import 'package:azkar/features/habits/presentation/habits_view_model.dart';
import 'package:azkar/features/prayer_times/domain/prayer_prefs.dart';
import 'package:azkar/features/prayer_times/presentation/prayer_view_model.dart';
import 'package:azkar/features/prayer_wird/data/prayer_levels_vm.dart';
import 'package:azkar/features/prayer_wird/data/prayer_wird_vm.dart';
import 'package:azkar/features/reading_wird/data/reading_content.dart';
import 'package:azkar/features/reading_wird/data/reading_vm.dart';
import 'package:azkar/features/reminders/data/prayer_alerts_scheduler.dart';
import 'package:azkar/features/settings/presentation/settings_view_model.dart';
import 'package:azkar/features/wird/presentation/dua_wird_view_model.dart';
import 'package:azkar/features/wird/presentation/quran_wird_view_model.dart';
import 'package:azkar/features/tasks/presentation/productivity_view_model.dart';
import 'package:azkar/features/reminders/presentation/reminders_view_model.dart';
import 'package:flutter/material.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:azkar/features/muhasaba/data/muhasaba_db.dart';
import 'package:azkar/features/muhasaba/presentation/muhasaba_view_model.dart';
import 'package:azkar/features/time/data/time_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:azkar/app/providers.dart';
import 'package:azkar/core/platform/ios_platform_features.dart';
import 'package:azkar/core/platform/platform_features.dart';
import 'package:azkar/core/storage/prefs_store.dart';

void main() {
  testWidgets('composition root exposes platform and prefs', (t) async {
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    final mdb = (await t.runAsync(() => MuhasabaDb.open(path: inMemoryDatabasePath, factory: databaseFactoryFfi)))!;
    final deps = AppDeps.build(PrefsStore(await SharedPreferences.getInstance()), IosPlatformFeatures(), mdb);
    late BuildContext ctx;
    await t.pumpWidget(MultiProvider(providers: buildProviders(deps), child: Builder(builder: (c) { ctx = c; return const SizedBox(); })));
    expect(ctx.read<PlatformFeatures>().supportsOverlay, isFalse);
    expect(identical(ctx.read<PrefsStore>(), deps.prefs), isTrue);
    // كل ViewModel يجب أن يكون متاحًا (يمنع أخطاء "provider not found" وقت التشغيل)
    for (final read in <Object Function()>[
      () => ctx.read<SettingsViewModel>(), () => ctx.read<ItemsViewModel>(), () => ctx.read<HabitsViewModel>(),
      () => ctx.read<QuranWirdViewModel>(), () => ctx.read<DuaWirdViewModel>(), () => ctx.read<AtharViewModel>(),
      () => ctx.read<ActivityLog>(), () => ctx.read<AudioService>(), () => ctx.read<Prod>(), () => ctx.read<RemindersViewModel>(),
      () => ctx.read<ReadingContent>(), () => ctx.read<ReadingVm>(), () => ctx.read<MuezzinRepository>(), () => ctx.read<PrayerPrefs>(),
      () => ctx.read<PrayerTimesViewModel>(), () => ctx.read<PrayerWirdVm>(), () => ctx.read<PrayerLevelsVm>(), () => ctx.read<AdhanPlayer>(),
      () => ctx.read<PrayerAlertsScheduler>(), () => ctx.read<HabitStore>(), () => ctx.read<HabitNotifier>(), () => ctx.read<L10n>(), () => ctx.read<MuhasabaViewModel>(), () => ctx.read<TimeService>(),
    ]) {
      expect(read, returnsNormally);
    }
  });
}
