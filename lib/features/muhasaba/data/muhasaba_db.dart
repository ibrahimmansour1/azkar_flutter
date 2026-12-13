import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:azkar/features/muhasaba/domain/models.dart';

/// صف استخدام يومي لتطبيق (ملحق §18 usage_daily).
class UsageRow {
  final String date, pkg, label, cat;
  final int ms, opens;
  const UsageRow(this.date, this.pkg, this.label, this.cat, this.ms, this.opens);
}

class BlockEventRow {
  final int ts;
  final String event, pkg, rule;
  const BlockEventRow(this.ts, this.event, this.pkg, this.rule);
}

/// قاعدة بيانات الموديول (محلية فقط). بدل Drift استخدمنا sqflite الموجودة فعلًا في المشروع.
/// الجداول: نسخ البنود، الأيام (مع البصمة)، سجل النقاط، بنود مخصصة، إعدادات، استخدام يومي، أحداث الحجب.
class MuhasabaDb {
  final Database _db;
  MuhasabaDb._(this._db);

  static Future<MuhasabaDb> open({String? path, DatabaseFactory? factory}) async {
    final f = factory ?? databaseFactory;
    final p = path ?? '${await f.getDatabasesPath()}/muhasaba.db';
    final db = await f.openDatabase(p, options: OpenDatabaseOptions(version: 1, onCreate: _create));
    return MuhasabaDb._(db);
  }

  static Future<void> _create(Database db, int v) async {
    await db.execute('CREATE TABLE item_set_versions(id TEXT PRIMARY KEY, created_at INTEGER, effective_from TEXT, preset_key TEXT, items_json TEXT, total_points INTEGER, note TEXT)');
    await db.execute('CREATE INDEX idx_versions_eff ON item_set_versions(effective_from)');
    await db.execute('CREATE TABLE days(date TEXT PRIMARY KEY, json TEXT NOT NULL)');
    await db.execute('CREATE TABLE points_ledger(id TEXT PRIMARY KEY, ts INTEGER, delta INTEGER, reason TEXT)');
    await db.execute('CREATE TABLE custom_items(id TEXT PRIMARY KEY, json TEXT NOT NULL, archived INTEGER DEFAULT 0)');
    await db.execute('CREATE TABLE kv(key TEXT PRIMARY KEY, value TEXT)');
    await db.execute('CREATE TABLE usage_daily(date TEXT, package_name TEXT, label TEXT, category TEXT, foreground_ms INTEGER, open_count INTEGER, PRIMARY KEY(date, package_name))');
    await db.execute('CREATE INDEX idx_usage_date ON usage_daily(date)');
    await db.execute('CREATE TABLE block_events(id INTEGER PRIMARY KEY AUTOINCREMENT, ts INTEGER, package_name TEXT, rule_id TEXT, event TEXT)');
  }

  Future<void> close() => _db.close();

  // ---- النسخ ----
  Future<void> putVersion(ItemSetVersion v) => _db.insert(
        'item_set_versions',
        {'id': v.id, 'created_at': v.createdAt, 'effective_from': v.effectiveFrom, 'preset_key': v.presetKey, 'items_json': jsonEncode(v.toJson()), 'total_points': v.totalPoints, 'note': v.note},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  /// من الأقدم للأحدث (ترتيب سريان ثم وقت الإنشاء).
  Future<List<ItemSetVersion>> versions() async {
    final r = await _db.query('item_set_versions', orderBy: 'effective_from ASC, created_at ASC');
    return [for (final x in r) ItemSetVersion.fromJson(jsonDecode(x['items_json'] as String) as Map<String, dynamic>)];
  }

  // ---- الأيام ----
  Future<void> putDay(DayRecord d) => _db.insert('days', {'date': d.date, 'json': jsonEncode(d.toJson())}, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<DayRecord?> day(String date) async {
    final r = await _db.query('days', where: 'date = ?', whereArgs: [date], limit: 1);
    if (r.isEmpty) return null;
    return DayRecord.fromJson(jsonDecode(r.first['json'] as String) as Map<String, dynamic>);
  }

  Future<Map<String, DayRecord>> daysBetween(String from, String to) async {
    final r = await _db.query('days', where: 'date >= ? AND date <= ?', whereArgs: [from, to], orderBy: 'date ASC');
    return {for (final x in r) x['date'] as String: DayRecord.fromJson(jsonDecode(x['json'] as String) as Map<String, dynamic>)};
  }

  Future<void> deleteAllDays() => _db.delete('days');
  Future<void> deleteDay(String date) => _db.delete('days', where: 'date = ?', whereArgs: [date]);

  // ---- النقاط (معرّف فريد يمنع المنح المزدوج) ----
  /// يرجع true لو أُضيف (false لو سبق منح نفس المعرّف).
  Future<bool> addPoints(String id, int delta, String reason, {int? ts}) async {
    final n = await _db.insert('points_ledger', {'id': id, 'ts': ts ?? DateTime.now().millisecondsSinceEpoch, 'delta': delta, 'reason': reason}, conflictAlgorithm: ConflictAlgorithm.ignore);
    return n > 0;
  }

  Future<int> balance() async {
    final r = await _db.rawQuery('SELECT COALESCE(SUM(delta),0) AS s FROM points_ledger');
    return (r.first['s'] as num).toInt();
  }

  Future<List<Map<String, Object?>>> ledger({int limit = 50}) => _db.query('points_ledger', orderBy: 'ts DESC', limit: limit);

  // ---- بنود مخصصة ----
  Future<void> putCustom(String id, Map<String, dynamic> json) => _db.insert('custom_items', {'id': id, 'json': jsonEncode(json), 'archived': 0}, conflictAlgorithm: ConflictAlgorithm.replace);
  Future<List<Map<String, dynamic>>> customItems() async {
    final r = await _db.query('custom_items', where: 'archived = 0');
    return [for (final x in r) jsonDecode(x['json'] as String) as Map<String, dynamic>];
  }

  Future<void> archiveCustom(String id) => _db.update('custom_items', {'archived': 1}, where: 'id = ?', whereArgs: [id]);

  // ---- إعدادات ----
  Future<String?> kv(String k) async {
    final r = await _db.query('kv', where: 'key = ?', whereArgs: [k], limit: 1);
    return r.isEmpty ? null : r.first['value'] as String?;
  }

  Future<void> setKv(String k, String v) => _db.insert('kv', {'key': k, 'value': v}, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<T?> kvJson<T>(String k, T Function(dynamic) parse) async {
    final s = await kv(k);
    if (s == null) return null;
    try {
      return parse(jsonDecode(s));
    } catch (_) {
      return null;
    }
  }

  Future<void> setKvJson(String k, Object v) => setKv(k, jsonEncode(v));

  // ---- الاستخدام اليومي (يُكتب عند إقفال اليوم ولا يُعدَّل بعدها) ----
  Future<bool> hasUsage(String date) async => (await _db.query('usage_daily', where: 'date = ?', whereArgs: [date], limit: 1)).isNotEmpty;

  Future<void> putUsage(String date, List<UsageRow> rows) async {
    final b = _db.batch();
    for (final r in rows) {
      b.insert('usage_daily', {'date': r.date, 'package_name': r.pkg, 'label': r.label, 'category': r.cat, 'foreground_ms': r.ms, 'open_count': r.opens}, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    // علامة «اليوم مسجّل» حتى لو لا استخدام
    b.insert('usage_daily', {'date': date, 'package_name': '_', 'label': '', 'category': '', 'foreground_ms': 0, 'open_count': 0}, conflictAlgorithm: ConflictAlgorithm.ignore);
    await b.commit(noResult: true);
  }

  Future<List<UsageRow>> usageRange(String from, String to) async {
    final r = await _db.query('usage_daily', where: "date >= ? AND date <= ? AND package_name != '_'", whereArgs: [from, to], orderBy: 'date ASC');
    return [for (final x in r) UsageRow(x['date'] as String, x['package_name'] as String, x['label'] as String? ?? '', x['category'] as String? ?? '', (x['foreground_ms'] as num).toInt(), (x['open_count'] as num).toInt())];
  }

  /// تقليم السجلات الأقدم من [beforeDate] (الاحتفاظ بالملخصات في الأيام).
  Future<void> pruneUsage(String beforeDate) => _db.delete('usage_daily', where: 'date < ?', whereArgs: [beforeDate]);

  // ---- أحداث الحجب ----
  Future<void> addEvents(List<BlockEventRow> evs) async {
    if (evs.isEmpty) return;
    final b = _db.batch();
    for (final e in evs) {
      b.insert('block_events', {'ts': e.ts, 'package_name': e.pkg, 'rule_id': e.rule, 'event': e.event});
    }
    await b.commit(noResult: true);
  }

  Future<List<BlockEventRow>> events({int limit = 100, int? since}) async {
    final r = await _db.query('block_events', where: since == null ? null : 'ts >= ?', whereArgs: since == null ? null : [since], orderBy: 'ts DESC', limit: limit);
    return [for (final x in r) BlockEventRow((x['ts'] as num).toInt(), x['event'] as String, x['package_name'] as String? ?? '', x['rule_id'] as String? ?? '')];
  }

  Future<void> wipeAll() async {
    for (final t in ['item_set_versions', 'days', 'points_ledger', 'custom_items', 'kv', 'usage_daily', 'block_events']) {
      await _db.delete(t);
    }
  }
}
