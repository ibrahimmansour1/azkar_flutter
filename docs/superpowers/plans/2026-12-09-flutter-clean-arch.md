# Azkar Flutter Conversion Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn the folder into a compiling Flutter app for iOS and Android, structured as feature-first clean architecture with Provider, with all flows verified on the iPhone simulator.

**Architecture:** Scaffold platforms, get a green baseline, add a `PlatformFeatures` abstraction, then migrate each feature from global singletons into `features/<name>/{data,domain,presentation}` with `ChangeNotifier` view models supplied by one `MultiProvider` in `main.dart`. After each migration: analyze, unit/widget tests, simulator run.

**Tech Stack:** Flutter 3.44 / Dart >=3.8, provider, shared_preferences, sqflite, just_audio, adhan, geolocator, flutter_local_notifications, local_auth, flutter_test, integration_test.

**Spec:** `docs/superpowers/specs/2026-12-09-flutter-clean-arch-design.md`

## Global Constraints
- No new features, UI redesign or content changes; Arabic strings, `assets/*` unchanged.
- Provider only for state/DI; no top-level mutable singletons left at the end (`store`, `prod`, `reminders`, `prayerVm`, `prayerWird`, `prayerLv`, `readingVm`, `l10n`, `audio`, `habitNotifier`, `habitStore`, `adhanPlayer`, `muezzins`, `readingContent`, `prayerPrefs`, `prayerScheduler`).
- Domain files import no `package:flutter` and no I/O.
- Android: minSdk 26, Kotlin from `native/` unchanged in behavior. iOS: simulator only (iPhone 17 Pro, id `1A93A0C4-7980-4BC9-BA1B-39AC3191FBEA`).
- `flutter analyze` has zero errors after every task (warnings/info allowed per `analysis_options.yaml`).
- Not a git repo and no commits unless the user asks. Checkpoint instead: copy `lib/` to `<scratchpad>/lib_checkpoint_<task>/` after each passing task.
- Existing app-wide `Text` override (`l10n_text.dart`, `hide Text`) and `tr()` translation stay.

## Review Focus
1. First launch with empty storage: app boots, home shows defaults (`defaultDhikrs`), no crash.
2. Corrupt/partial SharedPreferences JSON: load falls back to defaults instead of throwing.
3. Location denied/offline: prayer screen shows last cached day marked "not updated", no crash.
4. Day rollover at midnight and timezone change: habits/streaks/wird count against the new day key.
5. Platform call unsupported on iOS: returns a safe value, Settings hides the option, nothing throws.

---

### Task 1: Scaffold platforms and get a compiling baseline
**Files:** Create `android/`, `ios/` (via flutter create); Modify `pubspec.yaml`, `ios/Runner/Info.plist`, `README.md` (structure section only).
**Interfaces:** Produces: `provider: ^6.1.2` in dependencies; `integration_test` in dev_dependencies; app id `com.azkar.azkar`.
- [ ] **Step 1:** Run `flutter create --org com.azkar --project-name azkar --platforms android,ios .`, then apply the Android part of `setup.sh` by hand (copy `native/kotlin/*.kt` to `android/app/src/main/kotlin/com/azkar/azkar/`, `native/AndroidManifest.xml`, `native/res/.` into `android/app/src/main/res/`, minSdk 26, `dart run tools/patch_gradle.dart`). Do not run `setup.sh` (it re-creates android only).
- [ ] **Step 2:** Add `provider` and `integration_test` to `pubspec.yaml`; `flutter pub get`.
- [ ] **Step 3:** Add Info.plist keys: `NSLocationWhenInUseUsageDescription`, `NSFaceIDUsageDescription`, `UIBackgroundModes: [audio]`; Arabic text for descriptions.
- [ ] **Step 4:** Run `flutter analyze`. Fix every error (e.g. `cancel(id:)`, `AuthenticationOptions` per `BUILD_AR.md`) with the smallest change.
- [ ] **Step 5:** Run `flutter run -d 1A93A0C4-7980-4BC9-BA1B-39AC3191FBEA`. Expected: app launches to the home screen. Screenshot with `xcrun simctl io booted screenshot`. Also run `flutter build apk --debug`; expected: builds.
- [ ] **Step 6:** Replace the stale "البنية" list in `README.md` with the target structure (updated again in Task 14).

### Task 2: Test harness and baseline
**Files:** Create `test/smoke_test.dart`, `test/helpers/pump_app.dart`, `integration_test/app_flow_test.dart`.
**Interfaces:** Produces: `Future<void> pumpApp(WidgetTester t, {Map<String,Object> prefs = const {}})` that sets `SharedPreferences.setMockInitialValues(prefs)` and pumps the real app root. (Rewritten in Task 4 to use the composition root.)
- [ ] **Step 1:** Write `smoke_test.dart`: `boots with empty storage` (pump, expect home visible, no exception) and `boots with corrupt prefs` (`{'items': '{bad', 'hist': 'x'}`; expect no exception). These pin Review Focus 1 and 2.
- [ ] **Step 2:** Run `flutter test test/smoke_test.dart`. If the corrupt-prefs test fails, fix `Store.load` with try/catch per key falling back to defaults.
- [ ] **Step 3:** Write `integration_test/app_flow_test.dart` with one test per tab that opens it and asserts it renders (extended in later tasks). Run `flutter test integration_test -d <sim id>`. Expected: PASS.

### Task 3: Platform layer
**Files:** Create `lib/core/platform/platform_features.dart`, `android_platform_features.dart`, `ios_platform_features.dart`, `lib/core/platform/platform_provider.dart`; Modify `lib/core/native/native_bridge.dart` (kept as the Android channel only); Test `test/core/platform_features_test.dart`.
**Interfaces:** Produces:
```dart
abstract class PlatformFeatures {
  bool get supportsOverlay;   // lock overlay, bubble, widgets, DND, exact alarms
  Future<bool> has(String perm);
  Future<void> request(String perm);
  Future<void> openAppSettings();
  Future<void> apply(Map<String, dynamic> settings);
  Future<bool> testLock(); Future<bool> testPopup(); Future<bool> testWird();
  Future<void> secure(bool on);
  Future<void> moveToBack();
  Future<void> scheduleReminders(String json);
  Future<void> schedulePrayer(String json);
  Future<void> pushWidgets(String json);
  Future<Map<String, dynamic>> dndStatus();
  Future<void> dndOpenSettings();
  Future<String?> timezoneName();
  // plus the remaining Native methods: dial, initialMode, previewSound, stopSound,
  // pickSound, pickImage, pomoAlarm, tzChanged, testReminder, dndRestore
  void Function()? onUnlock; void Function(String tab)? onOpenTab;
}
PlatformFeatures createPlatformFeatures(); // Platform.isAndroid ? Android : Ios
```
- [ ] **Step 1:** Write tests: `ios: supportsOverlay is false`, `ios: testLock returns false and does not throw`, `ios: has(any) returns false`, `ios: dndStatus returns granted=false`, `android: forwards apply() to channel 'azkar/native' with the same map` (mock MethodChannel).
- [ ] **Step 2:** Run; expect FAIL (undefined).
- [ ] **Step 3:** Implement the interface and both classes. Android wraps the existing `Native` methods 1:1. iOS: safe defaults (false/empty/no-op); `scheduleReminders` and `schedulePrayer` on iOS go through `flutter_local_notifications` (reuse `prayer_alerts_scheduler.dart` logic, do not duplicate); `secure`, `previewSound`, `pickSound`, `pickImage` have no-op or Dart fallbacks (sound preview via `just_audio`).
- [ ] **Step 4:** Replace every `Native.x` call site with the injected `PlatformFeatures` (grep `Native\.`). Settings UI hides sections when `!supportsOverlay` (lock style, bubble, widgets, DND, overlay permission).
- [ ] **Step 5:** Run tests + analyze + simulator: Settings opens without the Android-only sections. Expected: PASS.

### Task 4: Composition root and core services
**Files:** Create `lib/app/providers.dart`, `lib/core/storage/prefs_store.dart`; Modify `lib/main.dart`, `lib/app/app.dart`, `lib/core/l10n/l10n.dart`, `lib/core/audio/audio_service.dart`, `test/helpers/pump_app.dart`.
**Interfaces:** Produces:
```dart
class PrefsStore { PrefsStore(SharedPreferences p); T? getJson<T>(String k, T Function(Object?) parse); Future<void> setJson(String k, Object v); String? getString(String k); ... } // parse errors return null
List<SingleChildWidget> buildProviders(AppDeps d);
class AppDeps { final PrefsStore prefs; final PlatformFeatures platform; ... }
```
`L10n` and `AudioService` become `ChangeNotifier`s read via `context.watch<L10n>()`; the global `l10n`/`audio`/`tr()` keep working through a single `L10n.current` accessor until Task 14.
- [ ] **Step 1:** Test `prefs_store_test.dart`: `getJson returns null on corrupt json`, `setJson then getJson round-trips`, `getJson of missing key is null`.
- [ ] **Step 2:** Implement; run tests.
- [ ] **Step 3:** `main.dart`: create deps, run existing loads inside providers (keep order), `runApp(MultiProvider(providers: buildProviders(deps), child: AzkarApp()))`. `AzkarApp` uses `context.watch` for theme/lang instead of `ListenableBuilder` on globals; `ValueKey(lang)` rebuild stays.
- [ ] **Step 4:** Update `pumpApp` to use the same composition root. Run all tests + simulator language switch AR to EN and back (RTL/LTR flips).

### Task 5: Settings, theme, lock/bubble settings
**Files:** Create `lib/features/settings/{data/settings_repository.dart, domain/app_settings.dart, presentation/settings_view_model.dart}`; Move `views/settings/*` to `features/settings/presentation/`; carve out of `viewmodels/app_view_model.dart`: theme, interval, unlock, popup, strict, lockBg/lockImage/lockDim, bubble*, remEn/remMin, duaPopup/duaInterval/duaGoal, `applyNative`.
**Interfaces:** Produces: `class SettingsViewModel extends ChangeNotifier { SettingsViewModel(SettingsRepository, PlatformFeatures); Future<void> load(); AppSettings get s; Future<void> update(AppSettings Function(AppSettings) f); }` (`update` saves, calls `platform.apply`, notifies). `AppSettings` immutable with `copyWith`, `toJson`, `fromJson` (defaults on bad data).
- [ ] **Step 1:** Tests: `AppSettings.fromJson with missing keys gives defaults`, `copyWith changes only given field`, `update persists and calls platform.apply once` (fake repo, fake platform).
- [ ] **Step 2:** Implement, wire into providers, switch Settings pages and `app.dart` theme to it.
- [ ] **Step 3:** Run tests + analyze + simulator: change theme (all 30), interval, toggles; restart app; values persist.

### Task 6: Dhikr items, home, lock screen
**Files:** Create `lib/features/dhikr/{domain/dhikr_picker.dart, data/dhikr_repository.dart, presentation/dhikr_view_model.dart}`; Move `views/items`, `views/home`, `views/root/lock_screen.dart`; carve out: items, `pick`, `record`, `bump`, `resetDay`, `hist`, `prog`, `drainPending`.
**Interfaces:** Produces: `class DhikrViewModel extends ChangeNotifier { List<Item> items; Item? pick(); Future<void> record(String text,int count,String src); Future<void> bump(Cat c,int i); Future<void> resetDay(Cat c); Future<void> drainPending(); }`; `String dayKey([DateTime? d])` moved to `core/utils/dates.dart`.
- [ ] **Step 1:** Tests: `dayKey formats yyyy-MM-dd and rolls at local midnight` (Review Focus 4), `pick never returns null when items non-empty`, `record appends hist and persists`, `bump caps at category target`.
- [ ] **Step 2:** Implement, wire, run tests.
- [ ] **Step 3:** Simulator: add/edit/delete a dhikr, complete a counter, open the lock screen preview (Settings), skip it; stats unaffected by crash.

### Task 7: Habits tracker and stats
**Files:** Create `lib/features/habits/{domain/streak.dart, data/habits_repository.dart, presentation/habits_view_model.dart}`, `lib/features/stats/presentation/stats_view_model.dart`; Move `views/habits`, `views/stats`; carve out: hdays, custom, hidden, iconOv, `habitsOf`, `setHabit`, `toggleHabit`, `streak`, `addCustomHabit`, `addHisnHabit`, `removeCustomHabit`, `setHidden`, `setIcon`.
**Interfaces:** Produces: `int streak(Set<String> doneDays, DateTime today)` pure; `HabitsViewModel` with the methods above (same names/signatures).
- [ ] **Step 1:** Tests: `streak counts consecutive days ending today`, `streak survives today not yet done (counts to yesterday)`, `streak breaks on a gap`, `Friday-only habit (Kahf) ignores other days`, `Mon/Thu fasting habit counts only its days`, `setHabit for a past date within 30 days persists`.
- [ ] **Step 2:** Implement, wire, run tests.
- [ ] **Step 3:** Simulator: tick a habit (turns green), long-press toggle, add custom habit, hide habit, back-date, see streak and stats ring update; restart; persists.

### Task 8: Library, Athar, Quran and ayah info
**Files:** Create `lib/features/library/…`, `lib/features/athar/…` (domain `Reflection`, repo, VM); Move `views/library`, `views/athar`, `data/models/{library_data,quran_data,quran_extra,pages}.dart` to the owning feature's `data/`; carve out `refl`.
**Interfaces:** Produces: `String stripTashkeel(String)` and `List<HisnSection> searchHisn(List<HisnSection>, String q)` (pure, domain); `AtharViewModel { List<Reflection> items; add/update/remove }`.
- [ ] **Step 1:** Tests: `stripTashkeel removes harakat but keeps letters`, `search matches without diacritics`, `search with empty query returns all 120 sections`, `athar add then remove persists`, `quran has 114 surahs and 6236 ayahs` (asset load).
- [ ] **Step 2:** Implement, wire, run tests.
- [ ] **Step 3:** Simulator: search library with and without tashkeel, open a section, mark done; add an athar for an ayah (surah+number), see the info panel, edit and delete.

### Task 9: Quran wird and dua wird
**Files:** Create `lib/features/wird/{domain/wird_math.dart, data/wird_repository.dart, presentation/wird_view_model.dart, presentation/dua_wird_view_model.dart}`; Move `views/wird/*`; carve out: wGoal, wPos, wKhatmas, wStart, wDur, wLock, wUntil, wSkip, wDays, `wAdd`, `wSetGoal`, `wSetPos`, dw*, `dwRead`, `dwSkip`, `dwEnsureDeck`, `duasOn`, `recordDua`.
**Interfaces:** Produces: `({int pos, int khatmas}) advance(int pos, int pages, int khatmas)` pure (604 pages; wraps and increments khatmas); `DuaWirdViewModel { Future<void> read(DuaItem); skip(); setGoal(int) }`.
- [ ] **Step 1:** Tests: `advance wraps past last page and adds a khatma`, `advance with 0 pages is a no-op`, `dua deck is a permutation of all duas and shrinks on read`, `dua deck rebuilds when empty and increments dwKhatmas`.
- [ ] **Step 2:** Implement, wire, run tests.
- [ ] **Step 3:** Simulator: add pages, change goal, reach goal, set position; read/skip duas, see daily goal.

### Task 10: Prayer times, adhan, prayer wird and levels, scheduler
**Files:** Modify `lib/features/prayer_times/*`, `features/adhan/*`, `features/prayer_wird/*`, `features/reminders/data/prayer_alerts_scheduler.dart`; Create `features/prayer_times/domain/prayer_repository.dart` (interface) with the existing data classes implementing it; Test `test/features/prayer_times/*`.
**Interfaces:** Produces: `PrayerTimesViewModel(PrayerRepository, PrayerPrefs, LocationService)` constructed in providers (no `prayerVm` global); `PrayerAlertsScheduler(PlatformFeatures)`; same for `AdhanPlayer`, `MuezzinRepository`, `PrayerWirdVm`, `PrayerLevelsVm`.
- [ ] **Step 1:** Tests: `manual city uses Aladhan only`, `gps uses device calculation unless Aladhan forced`, `Aladhan failure falls back to last cached day flagged not updated` (Review Focus 3), `location denied gives locStatus denied and keeps cache`, `next prayer after isha is tomorrow fajr approx`, `prayer wird task completion persists per day`.
- [ ] **Step 2:** Implement constructor injection, remove globals, run tests.
- [ ] **Step 3:** Simulator: set a simulated location (`xcrun simctl location booted set 30.04,31.23`), see times and next-prayer countdown; deny location then pick an Egyptian city; open adhan settings and play a preview; qibla page opens.

### Task 11: Reading wird
**Files:** Modify `lib/features/reading_wird/*`; Test `test/features/reading_wird/reading_vm_test.dart`.
**Interfaces:** Produces: `ReadingVm(ReadingContent, PrefsStore)` provided in providers.
- [ ] **Step 1:** Tests: `progress persists across reload`, `finishing last unit marks the plan complete`, `riyad units asset loads non-empty`.
- [ ] **Step 2:** Implement, run tests, simulator: open reader, progress, restart.

### Task 12: Reminders
**Files:** Modify `lib/viewmodels/reminders_view_model.dart` to `lib/features/reminders/presentation/reminders_view_model.dart`; Modify `features/reminders/domain/*`, `data/reminder_repository.dart`; Move `views/reminders`.
**Interfaces:** Produces: `RemindersViewModel(ReminderRepository, PlatformFeatures)`; `reschedule()` serializes with `platform.scheduleReminders`.
- [ ] **Step 1:** Tests: `silent policy suppresses reminders inside quiet hours`, `reminder policy next fire time skips disabled days`, `add/edit/delete persists`, `reschedule sends json of enabled reminders only` (fake platform).
- [ ] **Step 2:** Implement, run tests, simulator: add a reminder for 1 minute ahead, grant notification permission, observe notification; edit, disable, delete.

### Task 13: Tasks (productivity) and widgets sync
**Files:** Create `lib/features/tasks/{domain,data,presentation}/…` from `viewmodels/productivity_view_model.dart`, `data/models/productivity_models.dart`, `views/tasks/tasks_tab.dart`; Modify `viewmodels/widget_sync.dart` to `features/tasks/data/widget_sync.dart` using `platform.pushWidgets`.
**Interfaces:** Produces: `TasksViewModel(TasksRepository, PlatformFeatures)`; the pomodoro uses an injectable `Clock`/ticker.
- [ ] **Step 1:** Tests: `add/complete/delete task persists`, `pomodoro finish at end time triggers alarm cancel`, `pomodoro background alarm scheduled via platform.pomoAlarm`, `widget sync is a no-op on iOS`.
- [ ] **Step 2:** Implement, run tests, simulator: create tasks, complete, run a short pomodoro.

### Task 14: Habit breaker
**Files:** Modify `lib/features/habit_breaker/*` (remove `habitStore`/`habitNotifier` globals); Test `test/features/habit_breaker/*`.
**Interfaces:** Produces: `HabitStore(HabitDb, PlatformFeatures, LocalAuth)` and `HabitNotifier` provided via providers; `platform.secure(true)` is called on entering the section and `false` on leaving.
- [ ] **Step 1:** Tests (existing `habit_engine` and config): `PIN set then verify ok`, `wrong PIN rejected and attempts counted`, `engine computes clean days from last relapse`, `secure(true) on entry and secure(false) on exit` (fake platform), `biometrics unavailable falls back to PIN`.
- [ ] **Step 2:** Implement, run tests, simulator: create PIN, add a habit, log relapse, check streak, lock and re-enter.

### Task 15: Remove globals, full verification, docs
**Files:** Modify any file still referencing a global from Global Constraints; `README.md`, `BUILD_AR.md`; Modify `integration_test/app_flow_test.dart`.
- [ ] **Step 1:** Run `grep -rnE "^final \w+ = \w+\(\);" lib`. Expected: no stateful singletons left (`pal` theme palette may remain if documented). Fix any remaining.
- [ ] **Step 2:** Run `flutter analyze` (0 errors) and `flutter test` (all pass).
- [ ] **Step 3:** Extend `integration_test/app_flow_test.dart` to cover every flow in the spec's "Flows to verify" list (one `testWidgets` per flow, including restart persistence by re-pumping with the same mocked prefs). Run `flutter test integration_test -d <sim id>`. Expected: all pass.
- [ ] **Step 4:** Manual walkthrough on the simulator of each flow with screenshots saved to the scratchpad; list anything that differs from before the migration.
- [ ] **Step 5:** Run `flutter build apk --debug` and `flutter build ios --simulator`. Expected: both build.
- [ ] **Step 6:** Update `README.md` structure and run instructions (`flutter run`, no `setup.sh` needed) and note which features are Android-only.
