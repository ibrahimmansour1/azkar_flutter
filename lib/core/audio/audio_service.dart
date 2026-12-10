import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

/// مشغّل صوت الأذكار (حصن المسلم): بث مباشر أول مرة، ثم تخزين محلي ليعمل بدون إنترنت.
class AudioService extends ChangeNotifier {
  final AudioPlayer _p = AudioPlayer();
  String? current; // الرابط الجاري
  bool playing = false, loading = false;
  String? error;

  AudioService() {
    _p.playerStateStream.listen((s) {
      loading = s.processingState == ProcessingState.loading || s.processingState == ProcessingState.buffering;
      playing = s.playing && s.processingState != ProcessingState.completed;
      if (s.processingState == ProcessingState.completed) {
        current = null;
        _p.stop();
      }
      notifyListeners();
    });
  }

  Stream<Duration> get position => _p.positionStream;
  Duration? get duration => _p.duration;
  Future<void> seek(Duration d) => _p.seek(d);

  bool isCurrent(String url) => current == url;

  static String _name(String url) {
    var h = 0xcbf29ce484222325;
    for (final c in url.codeUnits) {
      h = ((h ^ c) * 0x100000001b3) & 0x7fffffffffffffff;
    }
    return '${h.toRadixString(16)}.mp3';
  }

  Future<File> _file(String url) async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/hisn_audio');
    if (!await d.exists()) await d.create(recursive: true);
    return File('${d.path}/${_name(url)}');
  }

  /// تشغيل/إيقاف مؤقت لنفس الرابط، أو تبديل لرابط جديد. يرجع false عند الفشل.
  Future<bool> toggle(String url) async {
    error = null;
    try {
      if (current == url) {
        if (_p.playing) {
          await _p.pause();
        } else {
          await _p.play();
        }
        return true;
      }
      current = url;
      loading = true;
      notifyListeners();
      final f = await _file(url);
      if (await f.exists() && await f.length() > 1000) {
        await _p.setFilePath(f.path);
      } else {
        await _p.setUrl(url);
        unawaited(_download(url, f));
      }
      unawaited(_p.play());
      return true;
    } catch (e) {
      current = null;
      loading = false;
      playing = false;
      error = '$e';
      notifyListeners();
      return false;
    }
  }

  Future<void> _download(String url, File f) async {
    final tmp = File('${f.path}.part');
    try {
      final c = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      final r = await (await c.getUrl(Uri.parse(url))).close();
      if (r.statusCode != 200) {
        c.close();
        return;
      }
      final sink = tmp.openWrite();
      await r.pipe(sink);
      c.close();
      await tmp.rename(f.path);
    } catch (_) {
      if (await tmp.exists()) await tmp.delete();
    }
  }

  Future<void> stop() async {
    current = null;
    await _p.stop();
    notifyListeners();
  }

  /// حجم الصوت المخزّن بالميجابايت.
  Future<double> cacheMb() async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/hisn_audio');
    if (!await d.exists()) return 0;
    var n = 0;
    await for (final e in d.list()) {
      if (e is File) n += await e.length();
    }
    return n / 1048576;
  }

  Future<void> clearCache() async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/hisn_audio');
    if (await d.exists()) await d.delete(recursive: true);
    notifyListeners();
  }
}

