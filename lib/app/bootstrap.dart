import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:azkar/app/providers.dart';
import 'package:azkar/core/l10n/l10n.dart';
import 'package:azkar/core/platform/platform_features.dart';
import 'package:azkar/core/storage/prefs_store.dart';
import 'package:azkar/data/models/library_data.dart';
import 'package:azkar/data/models/pages.dart';
import 'package:azkar/data/models/quran_data.dart';
import 'package:azkar/features/muhasaba/data/muhasaba_db.dart';

/// تحميل كل الحالة قبل أول رسم وإرجاع الاعتماديات لجذر التركيب.
Future<AppDeps> bootstrap({MuhasabaDb? muhasabaDb}) async {
  WidgetsFlutterBinding.ensureInitialized();
  final platform = createPlatformFeatures();
  platform.init();
  final prefs = PrefsStore(await SharedPreferences.getInstance());
  await Library.load();
  await Quran.load();
  await Pages.load();
  final deps = AppDeps.build(prefs, platform, muhasabaDb ?? await MuhasabaDb.open());
  await deps.load();
  return deps;
}
