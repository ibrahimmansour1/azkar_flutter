import 'dart:convert';
import 'package:azkar/core/storage/prefs_store.dart';
import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/data/models/app_models.dart';
import 'package:azkar/features/activity/data/activity_log.dart';
import 'package:azkar/features/wird/presentation/dua_wird_view_model.dart';
import 'package:azkar/features/wird/presentation/quran_wird_view_model.dart';

/// يستقبل تسجيلات البوب أب/شاشة الورد الأصلية التي تمت من كود Android والتطبيق مقفول.
class PendingSync {
  final PrefsStore prefs;
  final ActivityLog log;
  final QuranWirdViewModel quran;
  final DuaWirdViewModel dua;
  PendingSync(this.prefs, this.log, this.quran, this.dua);

  Future<void> drain() async {
    await prefs.raw.reload();
    final w = prefs.getString('pending_wird');
    if (w != null && w.isNotEmpty) {
      try {
        for (final e in jsonDecode(w) as List) {
          quran.applyPending((e['date'] ?? dayKey()) as String, ((e['pages'] ?? 0) as num).toInt());
        }
      } catch (_) {}
      await prefs.raw.remove('pending_wird');
      await quran.save();
      await log.commit();
    }
    final s = prefs.getString('pending_hist');
    if (s == null || s.isEmpty) return;
    try {
      for (final e in jsonDecode(s) as List) {
        final m = e as Map<String, dynamic>;
        log.hist.add(Hist.fromJson(m));
        if (m['src'] == 'dua' && m['id'] != null) {
          final id = m['id'] as String;
          final k = dayKey(DateTime.fromMillisecondsSinceEpoch((m['ts'] as num).toInt()));
          log.prog['$k|dua_$id'] = 1;
          dua.consume(id, k);
        }
      }
    } catch (_) {}
    await prefs.raw.remove('pending_hist');
    await dua.save();
    await log.commit();
  }
}
