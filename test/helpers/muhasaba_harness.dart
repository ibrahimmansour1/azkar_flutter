import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show EnginePhase;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:azkar/core/l10n/l10n.dart';
import 'package:azkar/core/platform/ios_platform_features.dart';
import 'package:azkar/core/platform/platform_features.dart';
import 'package:azkar/features/muhasaba/data/muhasaba_db.dart';
import 'package:azkar/features/muhasaba/domain/draft.dart';
import 'package:azkar/features/muhasaba/domain/presets.dart';
import 'package:azkar/features/muhasaba/presentation/muhasaba_view_model.dart';
import 'package:azkar/features/time/data/time_service.dart';

class FakeGuardPlatform extends IosPlatformFeatures {
  bool usage = false, overlay = false, snoozeUsed = false;
  final opened = <String>[];
  final pushes = <String>[];
  String todayJson = '[]';
  @override
  Future<Map<String, dynamic>> guardInfo() async => {'a11yAvailable': false, 'a11yEnabled': false, 'overlay': overlay, 'usage': usage, 'battery': false, 'snoozeUsed': snoozeUsed};
  @override
  Future<bool> usageGranted() async => usage;
  @override
  Future<void> usageOpenSettings() async => opened.add('usage');
  @override
  Future<void> request(String perm) async => opened.add(perm);
  @override
  Future<String> usageToday() async => todayJson;
  @override
  Future<void> pushGuard(String json) async => pushes.add(json);
  @override
  Future<String> launchableApps() async => '[{"pkg":"com.test.app","label":"تطبيق تجريبي","cat":"social","exempt":false}]';
}

class Harness {
  final WidgetTester t;
  late MuhasabaDb db;
  late MuhasabaViewModel vm;
  late TimeService time;
  final FakeGuardPlatform plat = FakeGuardPlatform();
  Harness(this.t);

  Future<void> start(Widget home, {bool onboarded = false, DateTime? clock}) async {
    sqfliteFfiInit();
    t.view.physicalSize = const Size(900, 2200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      db = await MuhasabaDb.open(path: inMemoryDatabasePath, factory: databaseFactoryFfi);
      time = TimeService(db, plat);
      await time.init();
      final c = clock ?? DateTime(2026, 12, 14, 10);
      vm = MuhasabaViewModel(db, time: time, clock: () => c);
      await vm.load();
      if (onboarded) await vm.finishOnboarding(Draft.fromPreset(presetByKey('medium')!), penalties: false);
    });
    await t.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<MuhasabaViewModel>.value(value: vm),
        ChangeNotifierProvider<TimeService>.value(value: time),
        Provider<PlatformFeatures>.value(value: plat),
        ChangeNotifierProvider<L10n>(create: (_) => L10n()),
      ],
      child: MaterialApp(home: home),
    ));
    await settle();
  }

  /// يسمح لعمليات قاعدة البيانات الحقيقية (خارج FakeAsync) أن تنتهي ثم يرسم.
  Future<void> settle() async {
    for (var i = 0; i < 3; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 120)));
      await t.pump(const Duration(milliseconds: 150));
    }
    try {
      await t.pumpAndSettle(const Duration(milliseconds: 50), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 3));
    } catch (_) {}
  }

  /// ينتظر (بحد أقصى ~3 ثوانٍ) حتى يظهر [f]؛ يحمي الاختبارات من بطء الجهاز عند تشغيل الحزمة كاملة.
  Future<void> until(Finder f) async {
    for (var i = 0; i < 40 && f.evaluate().isEmpty; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> tap(Finder f) async {
    await t.ensureVisible(f);
    await t.tap(f);
    await settle();
  }

  /// يرجع أول القائمة (القوائم الكسولة لا تبني ما خرج من الشاشة).
  Future<void> toTop() async {
    for (var i = 0; i < 12 && find.byKey(const Key('count_badge')).evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).first, const Offset(0, 1800));
      await t.pump();
    }
    await settle();
  }

  Future<void> dispose() async {
    await settle();
    await t.runAsync(() => db.close());
  }
}
