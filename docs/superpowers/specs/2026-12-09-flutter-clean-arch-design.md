# Azkar: convert to a runnable Flutter project (clean architecture + Provider)

Date: 2026-12-09. Status: awaiting approval.

## Intent
The folder holds ~7,100 lines of Dart and ~2,300 lines of Android Kotlin, but is not a Flutter project (no `android/`, `ios/`, tests) and has never been compiled. Goal: a working app on Android and iOS, structured with clean architecture and Provider, with every flow tested.

## Goals
- Runs on iOS (tested on the iPhone 17 Pro simulator) and Android (built, kept working, not emulator-tested unless asked).
- Feature-first clean architecture: `features/<name>/{data,domain,presentation}` plus `core/`.
- Provider only for state/DI. No global singletons (`store`, `prod`, `reminders`, `prayerVm`, etc.).
- Every user flow verified on the simulator; domain logic covered by unit tests; main screens by widget tests.
- `flutter analyze` clean.

## Non-goals
- No new features, no UI redesign, no content changes (Arabic text, Quran data, assets stay as is).
- No Android emulator testing (Mac is 8GB; user chose simulator only).
- No store release setup (signing, listings).

## Anti-goals
- Behavior regressions: moving code must not change what users see.
- Android-only features crashing or failing silently on iOS.

## Constraints
- Flutter 3.44 (installed), Dart >= 3.8, min Android API 26.
- Android-only today: lock overlay, floating bubble, home widgets, DND, exact alarms, via MethodChannel `azkar/native`.
- iOS needs permission strings (location, notifications, Face ID) and background-audio config for adhan.

## Approaches considered
- **A. Incremental, feature by feature (chosen):** scaffold, compile, platform layer, then migrate and test one feature at a time. Slower, but always working, so regressions are traceable.
- B. Big-bang restructure: faster to write, but mixes compile errors from never-built code with refactor bugs.
- C. Scaffold and wrap in Provider only: does not deliver clean architecture.

## Design
1. **Scaffold:** `flutter create` for android + ios in place (keep `lib/`, `assets/`); apply `native/` Kotlin, manifest and resources to Android (as `setup.sh` does); add iOS Info.plist keys. Add `provider` to pubspec. Fix compile errors. Replace the outdated README structure section.
2. **Platform layer (`core/platform`):** abstract `PlatformFeatures` (overlay/lock screen, bubble, widgets, DND, exact alarms, permissions). `AndroidPlatformFeatures` wraps the existing channel; `IosPlatformFeatures` degrades to local notifications or reports "unsupported" so Settings hides those options. Chosen by `Platform.isAndroid`.
3. **Feature layout:** home, habits, library (hisn, duas), athar, quran/ayah info, wird (quran, duas, reading, prayer), prayer_times, adhan, reminders, habit_breaker, tasks (productivity), stats, settings. Existing `features/*` stay; `viewmodels/` and `views/` are migrated into features.
   - domain: entities and pure rules (no Flutter, no I/O).
   - data: repositories over SharedPreferences, sqflite, assets, network (aladhan), platform.
   - presentation: `ChangeNotifier` view models and pages.
4. **Composition root:** `main.dart` builds repositories, then `MultiProvider` of view models. Pages use `context.watch/read`, with `Selector` where rebuilds matter.
5. **Testing:** per migrated feature, unit tests for domain (habit engine, reminder/silent policies, prayer calculation, streaks, dates), then widget tests, then a simulator run of the real flow with screenshots. Final pass over all flows listed below.

## Flows to verify on the simulator
Start-up and home, daily azkar tracker, worship habits and streaks, library and search, athar (add/edit), Quran and ayah info, wird (quran, duas, reading, prayer), prayer times (location, city picker, settings), adhan, reminders, tasks, stats, settings (theme, language, permissions), habit breaker (PIN/biometrics), persistence across restarts.

## Left to the builder
Exact feature boundaries where code is shared, naming, choice of which iOS fallbacks use notifications vs hiding the option, test details.
