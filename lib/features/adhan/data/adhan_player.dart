import 'package:azkar/features/reminders/presentation/reminders_view_model.dart';
import 'dart:async';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:azkar/features/adhan/data/muezzin_repository.dart';
import 'package:azkar/features/prayer_times/domain/prayer_prefs.dart';
import 'package:azkar/features/reminders/domain/silent_policy.dart';

/// مشغّل الأذان داخل التطبيق: just_audio + audio_session (تركيز الصوت).
/// الأذان الافتراضي يعمل دائمًا بدون إنترنت (assets/athans/default.m4a).
class AdhanPlayer extends ChangeNotifier {
  final RemindersViewModel _reminders;
  final MuezzinRepository _muezzins;
  final PrayerPrefs _prayerPrefs;
  static const defaultAsset = 'assets/athans/default.m4a';
  final AudioPlayer _p = AudioPlayer();
  bool playing = false;
  String? error;
  AudioSession? _session;
  bool _ducked = false;

  AdhanPlayer(this._reminders, this._muezzins, this._prayerPrefs) {
    _p.playerStateStream.listen((s) {
      final was = playing;
      playing = s.playing && s.processingState != ProcessingState.completed;
      if (s.processingState == ProcessingState.completed) _release();
      if (was != playing) notifyListeners();
    });
  }

  Future<void> _setup() async {
    if (_session != null) return;
    final s = await AudioSession.instance;
    await s.configure(const AudioSessionConfiguration(
      androidAudioAttributes: AndroidAudioAttributes(contentType: AndroidAudioContentType.music, usage: AndroidAudioUsage.media),
      androidAudioFocusGainType: AndroidAudioFocusGainType.gainTransientMayDuck,
      androidWillPauseWhenDucked: false,
    ));
    // مكالمات وتطبيقات أخرى: نخفض الصوت للتنبيهات القصيرة، ونوقف عند فقدان التركيز
    s.interruptionEventStream.listen((e) {
      if (e.begin) {
        if (e.type == AudioInterruptionType.duck) {
          _ducked = true;
          _p.setVolume(_prayerPrefs.volume / 100 * .3);
        } else {
          stop();
        }
      } else if (_ducked) {
        _ducked = false;
        _p.setVolume(_prayerPrefs.volume / 100);
      }
    });
    s.becomingNoisyEventStream.listen((_) => stop()); // فصل السماعة
    _session = s;
  }

  Future<void> _release() async {
    try {
      await _session?.setActive(false); // تحرير التركيز عند انتهاء التشغيل
    } catch (_) {}
  }

  /// [muezzinId]: 'default' أو معرّف مؤذن منزّل. [preview]: تجربة تتجاوز نافذة الصمت.
  Future<bool> play(String muezzinId, {bool preview = false}) async {
    error = null;
    if (!preview && SilentWindows.isMuted()) return false; // وضع الصمت داخل التطبيق
    try {
      await _setup();
      await _p.stop();
      final path = muezzinId == 'default' ? null : await _muezzins.pathOf(muezzinId);
      if (path != null) {
        await _p.setFilePath(path);
      } else {
        await _p.setAsset(defaultAsset); // يرمي استثناء واضح لو الملف غير موجود
      }
      await _p.setVolume(_prayerPrefs.volume / 100); // مستقل عن صوت الإشعارات
      if (await _session!.setActive(true)) {
        unawaited(_p.play());
        return true;
      }
      error = 'تعذّر الحصول على تركيز الصوت (مكالمة أو تطبيق آخر يستخدم الصوت).';
    } catch (e) {
      error = muezzinId == 'default'
          ? 'ملف الأذان الافتراضي غير موجود: ضع assets/athans/default.m4a ثم أعد البناء.'
          : 'تعذّر تشغيل هذا المؤذن. أعد التنزيل أو اختر الافتراضي.';
    }
    notifyListeners();
    return false;
  }

  Future<void> stop() async {
    await _p.stop();
    await _release();
    playing = false;
    notifyListeners();
  }

  void setVolume(int v) => _p.setVolume(v / 100);
}

