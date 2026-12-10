import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:azkar/features/adhan/domain/muezzin.dart';

/// مؤذنون إضافيون (غير مضمّنين): قائمة من alfurqan.online، وتنزيل عند الطلب بحجم وتقدّم وإعادة محاولة وحذف.
class MuezzinRepository extends ChangeNotifier {
  static const _listUrl = 'https://alfurqan.online/api/v1/athan/list';

  List<Muezzin> list = [];
  bool loading = false;
  String? error;
  final Map<String, int?> sizes = {};
  final Map<String, double> progress = {}; // أثناء التنزيل 0..1
  final Map<String, String> failed = {}; // رسالة الفشل لكل مؤذن
  final Set<String> downloaded = {};
  Directory? _dir;

  Future<Directory> _athanDir() async {
    if (_dir != null) return _dir!;
    final d = Directory('${(await getApplicationDocumentsDirectory()).path}/athans');
    if (!await d.exists()) await d.create(recursive: true);
    return _dir = d;
  }

  Future<void> init() async {
    final d = await _athanDir();
    downloaded
      ..clear()
      ..addAll([for (final f in d.listSync()) if (f is File && f.path.endsWith('.mp3')) f.uri.pathSegments.last.replaceAll('.mp3', '')]);
    final p = await SharedPreferences.getInstance();
    final c = p.getString('muezzin_list');
    if (c != null) _parse(c);
    notifyListeners();
  }

  void _parse(String body) {
    final j = jsonDecode(body) as Map<String, dynamic>;
    list = [
      for (final e in (j['athans'] as List))
        Muezzin(e['id'] as String, (e['name'] ?? e['muezzin'] ?? '') as String, (e['location'] ?? '') as String, (e['audioUrl'] ?? '') as String),
    ];
  }

  Future<String> _get(Uri u) async {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final r = await (await c.getUrl(u)).close().timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) throw HttpException('HTTP ${r.statusCode}');
      return await r.transform(utf8.decoder).join();
    } finally {
      c.close(force: true);
    }
  }

  Future<void> loadList() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final body = await _get(Uri.parse(_listUrl));
      _parse(body);
      (await SharedPreferences.getInstance()).setString('muezzin_list', body);
    } catch (_) {
      if (list.isEmpty) error = 'تعذّر تحميل قائمة المؤذنين. تحقق من الاتصال ثم أعد المحاولة.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// حجم الملف قبل التنزيل (طلب HEAD).
  Future<void> loadSize(Muezzin m) async {
    if (sizes.containsKey(m.id)) return;
    sizes[m.id] = null;
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final r = await (await c.openUrl('HEAD', m.uri)).close().timeout(const Duration(seconds: 10));
      sizes[m.id] = r.contentLength > 0 ? r.contentLength : null;
    } catch (_) {
      sizes.remove(m.id); // نعيد المحاولة لاحقًا
    } finally {
      c.close(force: true);
      notifyListeners();
    }
  }

  Future<String?> pathOf(String id) async {
    if (!downloaded.contains(id)) return null;
    final f = File('${(await _athanDir()).path}/$id.mp3');
    return await f.exists() ? f.path : null;
  }

  Future<void> download(Muezzin m) async {
    failed.remove(m.id);
    progress[m.id] = 0;
    notifyListeners();
    final dir = await _athanDir();
    final part = File('${dir.path}/${m.id}.part');
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final r = await (await c.getUrl(m.uri)).close();
      if (r.statusCode != 200) throw HttpException('HTTP ${r.statusCode}');
      final total = r.contentLength;
      var got = 0;
      final sink = part.openWrite();
      await for (final chunk in r) {
        sink.add(chunk);
        got += chunk.length;
        if (total > 0) {
          progress[m.id] = got / total;
          notifyListeners();
        }
      }
      await sink.close();
      if (got < 2000) throw const FormatException('ملف غير صالح');
      await part.rename('${dir.path}/${m.id}.mp3');
      downloaded.add(m.id);
    } catch (_) {
      failed[m.id] = 'فشل التنزيل';
      if (await part.exists()) await part.delete();
    } finally {
      c.close(force: true);
      progress.remove(m.id);
      notifyListeners();
    }
  }

  Future<void> delete(String id) async {
    final f = File('${(await _athanDir()).path}/$id.mp3');
    if (await f.exists()) await f.delete();
    downloaded.remove(id);
    notifyListeners();
  }

  Muezzin? byId(String id) {
    for (final m in list) {
      if (m.id == id) return m;
    }
    return null;
  }

  /// مصدر الصوت لكود Android: الافتراضي من assets مباشرة، أو ملف منزّل.
  Future<String> nativeSpec(String id) async {
    if (id != 'default') {
      final p = await pathOf(id);
      if (p != null) return 'uri:file://$p';
    }
    return 'asset:flutter_assets/assets/athans/default.m4a';
  }
}

