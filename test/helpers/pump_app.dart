import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:azkar/app/app.dart';
import 'package:azkar/app/bootstrap.dart';
import 'package:azkar/app/providers.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:azkar/features/muhasaba/data/muhasaba_db.dart';

/// يشغّل التطبيق الحقيقي عبر جذر التركيب نفسه، بتخزين وهمي.
Future<void> pumpApp(WidgetTester t, {Map<String, Object> prefs = const {}}) async {
  SharedPreferences.setMockInitialValues(prefs);
  sqfliteFfiInit();
  final deps = (await t.runAsync(() async => bootstrap(muhasabaDb: await MuhasabaDb.open(path: inMemoryDatabasePath, factory: databaseFactoryFfi))))!;
  await t.pumpWidget(MultiProvider(providers: buildProviders(deps), child: const AzkarApp()));
  await t.pump(const Duration(seconds: 3)); // يترك مؤقت WidgetSync (2ث) ينتهي
}
