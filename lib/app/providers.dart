import 'package:azkar/features/habit_breaker/data/habit_notifier.dart';
import 'package:azkar/features/habit_breaker/data/habit_store.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:azkar/core/audio/audio_service.dart';
import 'package:azkar/features/adhan/data/adhan_player.dart';
import 'package:azkar/features/adhan/data/muezzin_repository.dart';
import 'package:azkar/features/prayer_times/domain/prayer_prefs.dart';
import 'package:azkar/features/reading_wird/data/reading_content.dart';
import 'package:azkar/features/reminders/data/prayer_alerts_scheduler.dart';
import 'dart:async';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:azkar/core/l10n/l10n.dart';
import 'package:azkar/core/platform/platform_features.dart';
import 'package:azkar/core/storage/prefs_store.dart';
import 'package:azkar/features/activity/data/activity_log.dart';
import 'package:azkar/features/activity/data/pending_sync.dart';
import 'package:azkar/features/athar/presentation/athar_view_model.dart';
import 'package:azkar/features/dhikr/presentation/items_view_model.dart';
import 'package:azkar/features/habits/presentation/habits_view_model.dart';
import 'package:azkar/features/prayer_times/presentation/prayer_view_model.dart';
import 'package:azkar/features/prayer_wird/data/prayer_levels_vm.dart';
import 'package:azkar/features/prayer_wird/data/prayer_wird_vm.dart';
import 'package:azkar/features/reading_wird/data/reading_vm.dart';
import 'package:azkar/features/settings/presentation/settings_view_model.dart';
import 'package:azkar/features/wird/presentation/dua_wird_view_model.dart';
import 'package:azkar/features/wird/presentation/quran_wird_view_model.dart';
import 'package:azkar/features/tasks/presentation/productivity_view_model.dart';
import 'package:azkar/features/reminders/presentation/reminders_view_model.dart';
import 'package:azkar/features/muhasaba/data/auto_signals.dart';
import 'package:azkar/features/muhasaba/data/muhasaba_db.dart';
import 'package:azkar/features/muhasaba/presentation/muhasaba_view_model.dart';
import 'package:azkar/features/time/data/time_service.dart';

/// ما يُبنى مرة واحدة عند الإقلاع ويُمرَّر لباقي الشجرة.
class AppDeps {
  final PrefsStore prefs;
  final PlatformFeatures platform;
  final L10n l10n;
  final ActivityLog log;
  final SettingsViewModel settings;
  final ItemsViewModel items;
  final HabitsViewModel habits;
  final QuranWirdViewModel quran;
  final DuaWirdViewModel duaWird;
  final AtharViewModel athar;
  final PendingSync pending;
  final AudioService audio;
  final RemindersViewModel reminders;
  final Prod prod;
  final ReadingContent readingContent;
  final ReadingVm readingVm;
  final MuezzinRepository muezzins;
  final PrayerPrefs prayerPrefs;
  final PrayerTimesViewModel prayerVm;
  final PrayerWirdVm prayerWird;
  final PrayerLevelsVm prayerLv;
  final AdhanPlayer adhanPlayer;
  final PrayerAlertsScheduler prayerScheduler;
  final HabitStore habitStore;
  final HabitNotifier habitNotifier;
  final MuhasabaDb muhasabaDb;
  final TimeService time;
  final MuhasabaViewModel muhasaba;
  const AppDeps({
    required this.prefs,
    required this.platform,
    required this.l10n,
    required this.log,
    required this.settings,
    required this.items,
    required this.habits,
    required this.quran,
    required this.duaWird,
    required this.athar,
    required this.pending,
    required this.audio,
    required this.reminders,
    required this.prod,
    required this.readingContent,
    required this.readingVm,
    required this.muezzins,
    required this.prayerPrefs,
    required this.prayerVm,
    required this.prayerWird,
    required this.prayerLv,
    required this.adhanPlayer,
    required this.prayerScheduler,
    required this.habitStore,
    required this.habitNotifier,
    required this.muhasabaDb,
    required this.time,
    required this.muhasaba,
  });

  /// يبني كل الاعتماديات من التخزين والمنصة (بدون تحميل بيانات).
  factory AppDeps.build(PrefsStore prefs, PlatformFeatures platform, MuhasabaDb muhasabaDb) {
    final log = ActivityLog(prefs);
    final quran = QuranWirdViewModel(prefs, log);
    final dua = DuaWirdViewModel(prefs, log);
    final settings = SettingsViewModel(prefs, platform, extraNative: () => {
          'wLock': quran.wLock,
          'wStart': quran.wStart,
          'wDur': quran.wDur,
          'wUntil': quran.wUntil,
          'wSkip': quran.wSkip,
        });
    final items = ItemsViewModel(prefs, log);
    final habits = HabitsViewModel(prefs, log);
    final audio = AudioService();
    final reminders = RemindersViewModel(platform);
    final prod = Prod(items, quran, platform);
    final readingVm = ReadingVm(habits);
    final muezzins = MuezzinRepository();
    final prayerPrefs = PrayerPrefs();
    final prayerVm = PrayerTimesViewModel(prayerPrefs);
    final prayerWird = PrayerWirdVm(habits, quran, prod, readingVm);
    final habitStore = HabitStore();
    final time = TimeService(muhasabaDb, platform);
    final muhasaba = MuhasabaViewModel(muhasabaDb, signals: AppAutoSignals(log, quran, time), time: time);
    return AppDeps(
      prefs: prefs,
      platform: platform,
      l10n: L10n(),
      log: log,
      settings: settings,
      items: items,
      habits: habits,
      quran: quran,
      duaWird: dua,
      athar: AtharViewModel(prefs),
      pending: PendingSync(prefs, log, quran, dua),
      audio: audio,
      reminders: reminders,
      prod: prod,
      readingContent: ReadingContent(),
      readingVm: readingVm,
      muezzins: muezzins,
      prayerPrefs: prayerPrefs,
      prayerVm: prayerVm,
      prayerWird: prayerWird,
      prayerLv: PrayerLevelsVm(habits, prayerWird),
      adhanPlayer: AdhanPlayer(reminders, muezzins, prayerPrefs),
      prayerScheduler: PrayerAlertsScheduler(reminders, prayerVm, prayerWird, muezzins, prayerPrefs, platform),
      habitStore: habitStore,
      habitNotifier: HabitNotifier(habitStore, platform),
      muhasabaDb: muhasabaDb,
      time: time,
      muhasaba: muhasaba,
    );
  }

  /// يحمّل كل الـ ViewModels من التخزين (آمن مع البيانات التالفة).
  Future<void> load() async {
    await l10n.load();
    log.load();
    settings.load();
    items.load();
    habits.load();
    quran.load();
    duaWird.load();
    athar.load();
    await pending.drain();
    settings.applyNative();
    await prod.load();
    await reminders.load();
    await prayerWird.load();
    await prayerLv.load();
    await readingVm.load();
    prayerWird.onReschedule = prayerScheduler.reschedule;
    // الصلاة: الرسم الأول من المخزّن، والتحديث/الجدولة بالخلفية بدون حجب الواجهة
    prayerVm.onResolved = prayerScheduler.reschedule;
    await prayerVm.init();
    await time.init();
    await muhasaba.load();
    muhasaba.onReminderChanged = _syncMuhasabaReminder;
    unawaited(() async {
      try {
        await prayerScheduler.init();
        // أول تشغيل: نطلب إذن الإشعارات مرة واحدة (Android 13+/iOS)، وإلا تُسقَط كل التنبيهات بصمت.
        if (prefs.raw.getBool('asked_notif_permission') != true) {
          await prefs.raw.setBool('asked_notif_permission', true);
          await prayerScheduler.requestNotificationsOnly();
        }
        await prayerScheduler.reschedule();
        await _syncMuhasabaReminder();
      } catch (e) {
        debugPrint('prayerScheduler: $e');
      }
    }());
  }

  /// تذكير المراجعة المسائية اليومي (يُلغى لو المستخدم لم يكمل أول تشغيل أو أوقفه).
  Future<void> _syncMuhasabaReminder() async {
    try {
      await prayerScheduler.setDaily(id: PrayerAlertsScheduler.muhasabaNotifId, on: muhasaba.onboarded && muhasaba.reminderOn, minutes: muhasaba.reminderMin, title: 'محاسبتي', body: 'دقيقة تراجع فيها يومك؟ من غير لوم، بس نشوف حالنا.');
    } catch (e) {
      debugPrint('muhasaba reminder: $e');
    }
  }
}

/// جذر التركيب: كل الحالة تُقدَّم عبر Provider. الـ ViewModels القديمة تُمرَّر بـ `.value`
/// حتى تُنقل كل ميزة لبنائها الخاص (مهام 10–14).
List<SingleChildWidget> buildProviders(AppDeps d) => [
      Provider<PrefsStore>.value(value: d.prefs),
      Provider<PlatformFeatures>.value(value: d.platform),
      Provider<PendingSync>.value(value: d.pending),
      ChangeNotifierProvider<ActivityLog>.value(value: d.log),
      ChangeNotifierProvider<SettingsViewModel>.value(value: d.settings),
      ChangeNotifierProvider<ItemsViewModel>.value(value: d.items),
      ChangeNotifierProvider<HabitsViewModel>.value(value: d.habits),
      ChangeNotifierProvider<QuranWirdViewModel>.value(value: d.quran),
      ChangeNotifierProvider<DuaWirdViewModel>.value(value: d.duaWird),
      ChangeNotifierProvider<AtharViewModel>.value(value: d.athar),
      ChangeNotifierProvider<L10n>.value(value: d.l10n),
      ChangeNotifierProvider<AudioService>.value(value: d.audio),
      ChangeNotifierProvider<Prod>.value(value: d.prod),
      ChangeNotifierProvider<RemindersViewModel>.value(value: d.reminders),
      Provider<ReadingContent>.value(value: d.readingContent),
      ChangeNotifierProvider<ReadingVm>.value(value: d.readingVm),
      ChangeNotifierProvider<MuezzinRepository>.value(value: d.muezzins),
      ChangeNotifierProvider<PrayerPrefs>.value(value: d.prayerPrefs),
      ChangeNotifierProvider<PrayerTimesViewModel>.value(value: d.prayerVm),
      ChangeNotifierProvider<PrayerWirdVm>.value(value: d.prayerWird),
      ChangeNotifierProvider<PrayerLevelsVm>.value(value: d.prayerLv),
      ChangeNotifierProvider<AdhanPlayer>.value(value: d.adhanPlayer),
      Provider<PrayerAlertsScheduler>.value(value: d.prayerScheduler),
      ChangeNotifierProvider<HabitStore>.value(value: d.habitStore),
      Provider<HabitNotifier>.value(value: d.habitNotifier),
      ChangeNotifierProvider<TimeService>.value(value: d.time),
      ChangeNotifierProvider<MuhasabaViewModel>.value(value: d.muhasaba),
    ];
