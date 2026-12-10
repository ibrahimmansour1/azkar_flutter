import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// إعدادات الأذان ومواقيت الصلاة كلها (مفتاح واحد 'prayer_prefs' في SharedPreferences).
class AlertCfg {
  bool notify, sound; // إشعار / صوت الأذان (مستقلان)
  String muezzin; // 'default' = الأذان المضمّن، أو معرّف مؤذن منزّل
  AlertCfg({this.notify = true, this.sound = true, this.muezzin = 'default'});
  Map<String, dynamic> toJson() => {'n': notify, 's': sound, 'm': muezzin};
  factory AlertCfg.fromJson(Map j) => AlertCfg(notify: j['n'] != false, sound: j['s'] != false, muezzin: (j['m'] ?? 'default') as String);
}

class PrayerPrefs extends ChangeNotifier {
  // الموقع والحساب
  String method = 'egyptian', madhab = 'shafi';
  String placeMode = 'gps'; // gps | city
  String cityId = 'cairo';
  bool forceAladhan = false;
  double? lastLat, lastLng;

  // الأذان (الفجر منفصل عن الأربع الأخرى)
  final Map<String, AlertCfg> alerts = {for (final k in ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']) k: AlertCfg()};
  int volume = 100; // مستوى صوت الأذان (مستقل عن صوت الإشعارات)

  // التذكيرات
  bool preOn = true, postOn = false;
  int preMin = 15, postMin = 10;
  final Map<String, int> preOver = {}, postOver = {}; // تخصيص لكل صلاة

  // الصمت بعد الأذان
  bool silentOn = false;
  String silentKind = 'app'; // app (داخل التطبيق فقط، بدون إذن) | dnd (الهاتف كله، يحتاج إذن)
  int silentDelay = 0, silentDur = 15; // دقائق

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString('prayer_prefs');
    if (s == null) return;
    try {
      final j = jsonDecode(s) as Map<String, dynamic>;
      method = (j['method'] ?? method) as String;
      madhab = (j['madhab'] ?? madhab) as String;
      placeMode = (j['placeMode'] ?? placeMode) as String;
      cityId = (j['cityId'] ?? cityId) as String;
      forceAladhan = j['forceAladhan'] == true;
      lastLat = (j['lastLat'] as num?)?.toDouble();
      lastLng = (j['lastLng'] as num?)?.toDouble();
      volume = ((j['volume'] ?? 100) as num).toInt();
      for (final e in ((j['alerts'] ?? {}) as Map).entries) {
        alerts[e.key as String] = AlertCfg.fromJson(e.value as Map);
      }
      preOn = j['preOn'] != false;
      postOn = j['postOn'] == true;
      preMin = ((j['preMin'] ?? 15) as num).toInt();
      postMin = ((j['postMin'] ?? 10) as num).toInt();
      preOver..clear()..addAll({for (final e in ((j['preOver'] ?? {}) as Map).entries) e.key as String: (e.value as num).toInt()});
      postOver..clear()..addAll({for (final e in ((j['postOver'] ?? {}) as Map).entries) e.key as String: (e.value as num).toInt()});
      silentOn = j['silentOn'] == true;
      silentKind = (j['silentKind'] ?? 'app') as String;
      silentDelay = ((j['silentDelay'] ?? 0) as num).toInt();
      silentDur = ((j['silentDur'] ?? 15) as num).toInt();
    } catch (_) {}
  }

  Map<String, dynamic> toJson() => {
        'method': method, 'madhab': madhab, 'placeMode': placeMode, 'cityId': cityId, 'forceAladhan': forceAladhan,
        'lastLat': lastLat, 'lastLng': lastLng, 'volume': volume,
        'alerts': {for (final e in alerts.entries) e.key: e.value.toJson()},
        'preOn': preOn, 'postOn': postOn, 'preMin': preMin, 'postMin': postMin, 'preOver': preOver, 'postOver': postOver,
        'silentOn': silentOn, 'silentKind': silentKind, 'silentDelay': silentDelay, 'silentDur': silentDur,
      };

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('prayer_prefs', jsonEncode(toJson()));
    notifyListeners();
  }

  void touch() => notifyListeners();

  int preFor(String prayer) => preOver[prayer] ?? preMin;
  int postFor(String prayer) => postOver[prayer] ?? postMin;
}

