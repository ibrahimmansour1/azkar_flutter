import 'package:flutter/foundation.dart';
import 'package:azkar/core/platform/platform_features.dart';
import 'package:azkar/core/storage/prefs_store.dart';
import 'package:azkar/core/theme/lock_backgrounds.dart';
import 'package:azkar/data/models/static_data.dart';

/// إعدادات التطبيق (السمة، شاشة الفتح، الفقاعة، التذكيرات اليومية) وتمريرها لطبقة المنصة.
class SettingsViewModel extends ChangeNotifier {
  final PrefsStore _p;
  final PlatformFeatures platform;
  /// إعدادات إضافية من شاشة الورد تُرسَل مع نفس الدفعة لـ Android.
  final Map<String, dynamic> Function() extraNative;
  SettingsViewModel(this._p, this.platform, {Map<String, dynamic> Function()? extraNative}) : extraNative = extraNative ?? (() => const {});

  int theme = 0, interval = 15;
  bool unlock = true, popup = true, strict = false;
  String lockBg = 'default', lockImage = '';
  int lockDim = 0;
  int bubbleSize = 64, bubbleAlpha = 95, bubbleColor = 0; // اللون 0 = لون السمة
  String bubbleShape = 'circle'; // circle | rounded | square
  List<bool> remEn = [true, true, true];
  List<int> remMin = Cat.values.map((c) => c.defaultMin).toList();
  bool duaPopup = false;
  int duaInterval = 30, duaGoal = 10;

  void load() {
    final r = _p.raw;
    theme = r.getInt('theme') ?? 0;
    interval = r.getInt('interval') ?? 15;
    unlock = r.getBool('unlock') ?? true;
    strict = r.getBool('strict') ?? false;
    lockBg = r.getString('lockBg') ?? 'default';
    lockImage = r.getString('lockImage') ?? '';
    lockDim = r.getInt('lockDim') ?? 0;
    bubbleSize = r.getInt('bubbleSize') ?? 64;
    bubbleAlpha = r.getInt('bubbleAlpha') ?? 95;
    bubbleColor = r.getInt('bubbleColor') ?? 0;
    bubbleShape = r.getString('bubbleShape') ?? 'circle';
    popup = r.getBool('popup') ?? true;
    duaPopup = r.getBool('duaPopup') ?? false;
    duaInterval = r.getInt('duaInterval') ?? 30;
    duaGoal = r.getInt('duaGoal') ?? 10;
    for (var i = 0; i < 3; i++) {
      remEn[i] = r.getBool('remEn$i') ?? true;
      remMin[i] = r.getInt('remMin$i') ?? Cat.values[i].defaultMin;
    }
  }

  Future<void> save() async {
    final r = _p.raw;
    await r.setInt('theme', theme);
    await r.setInt('interval', interval);
    await r.setBool('unlock', unlock);
    await r.setBool('strict', strict);
    await r.setString('lockBg', lockBg);
    await r.setString('lockImage', lockImage);
    await r.setInt('lockDim', lockDim);
    await r.setInt('bubbleSize', bubbleSize);
    await r.setInt('bubbleAlpha', bubbleAlpha);
    await r.setInt('bubbleColor', bubbleColor);
    await r.setString('bubbleShape', bubbleShape);
    await r.setBool('popup', popup);
    await r.setBool('duaPopup', duaPopup);
    await r.setInt('duaInterval', duaInterval);
    await r.setInt('duaGoal', duaGoal);
    for (var i = 0; i < 3; i++) {
      await r.setBool('remEn$i', remEn[i]);
      await r.setInt('remMin$i', remMin[i]);
    }
  }

  /// حفظ وإشعار فقط (لإعدادات لا تهم Android).
  Future<void> change() async {
    await save();
    notifyListeners();
  }

  /// حفظ وإشعار وإرسال الإعدادات لـ Android.
  Future<void> settingsChanged() async {
    await change();
    applyNative();
  }

  void applyNative() {
    platform.apply({
      'unlock': unlock,
      'strict': strict,
      'lockBgId': lockBg,
      'lockColors': [for (final c in lockPresetOf(lockBg).colors) c].join(','),
      'lockPattern': lockBg == 'theme_geo' ? 'geo' : lockPresetOf(lockBg).pattern,
      'lockImage': lockImage,
      'lockDim': lockDim,
      'bubbleSize': bubbleSize,
      'bubbleAlpha': bubbleAlpha,
      'bubbleColor': bubbleColor,
      'bubbleShape': bubbleShape,
      'popup': popup,
      'interval': interval,
      'duaPopup': duaPopup,
      'duaInterval': duaInterval,
      'remEn': remEn,
      'remMin': remMin,
      'cGd': Pal.of(theme).gd.value,
      'cGm': Pal.of(theme).gm.value,
      'cGold': Pal.of(theme).gold.value,
      ...extraNative(),
    });
  }
}
