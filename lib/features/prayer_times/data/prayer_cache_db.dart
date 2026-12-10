import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:azkar/features/prayer_times/domain/prayer_models.dart';

/// تخزين استجابات Aladhan في sqflite: لكل مدينة/موقع ولكل يوم، ويُخدم بدون إنترنت.
class PrayerCacheDb {
  Database? _db;

  Future<Database> _open() async {
    return _db ??= await openDatabase(
      '${await getDatabasesPath()}/prayer_cache.db',
      version: 1,
      onCreate: (db, v) => db.execute('CREATE TABLE aladhan_cache(place_key TEXT NOT NULL, day TEXT NOT NULL, json TEXT NOT NULL, saved INTEGER NOT NULL, PRIMARY KEY(place_key, day))'),
    );
  }

  Future<PrayerDay?> get(String placeKey, String day) async {
    final r = await (await _open()).query('aladhan_cache', where: 'place_key=? AND day=?', whereArgs: [placeKey, day], limit: 1);
    return r.isEmpty ? null : PrayerDay.fromJson(jsonDecode(r.first['json'] as String) as Map);
  }

  /// آخر يوم مخزّن لنفس المكان (للعرض كـ«غير محدث» لو تعذّر الاتصال).
  Future<PrayerDay?> latest(String placeKey) async {
    final r = await (await _open()).query('aladhan_cache', where: 'place_key=?', whereArgs: [placeKey], orderBy: 'day DESC', limit: 1);
    return r.isEmpty ? null : PrayerDay.fromJson(jsonDecode(r.first['json'] as String) as Map);
  }

  Future<void> put(PrayerDay d) async {
    final db = await _open();
    await db.insert('aladhan_cache', {'place_key': d.placeKey, 'day': dayId(d.date), 'json': jsonEncode(d.toJson()), 'saved': DateTime.now().millisecondsSinceEpoch}, conflictAlgorithm: ConflictAlgorithm.replace);
    // نُبقي آخر 10 أيام لكل مكان فقط
    await db.rawDelete('DELETE FROM aladhan_cache WHERE place_key=? AND day NOT IN (SELECT day FROM aladhan_cache WHERE place_key=? ORDER BY day DESC LIMIT 10)', [d.placeKey, d.placeKey]);
  }
}
