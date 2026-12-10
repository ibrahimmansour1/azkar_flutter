import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// قاعدة مستقلة habits.db داخل مجلد التطبيق الخاص. غير مشفّرة (القفل بالرقم لا يشفّر الملف)،
/// ولا تُصدَّر إلا بطلب المستخدم. التحديثات تتم عبر Migrations ولا تحذف بيانات.
class HabitDb {
  static const version = 1;
  static Database? _db;

  static Future<Database> open() async {
    if (_db != null) return _db!;
    final path = p.join(await getDatabasesPath(), 'habits.db');
    return _db = await openDatabase(path, version: version, onConfigure: (d) async => d.execute('PRAGMA foreign_keys = ON'), onCreate: (d, v) async => _create(d), onUpgrade: _migrate);
  }

  static Future<void> close() async { await _db?.close(); _db = null; }
  static Future<void> deleteAll() async { await close(); await deleteDatabase(p.join(await getDatabasesPath(), 'habits.db')); }

  /// كل ترقية تُضاف هنا كشرط `if (o < N)` دون حذف أي جدول أو عمود.
  static Future<void> _migrate(Database d, int o, int n) async {}

  static Future<void> _create(Database d) async {
    const t = [
      'CREATE TABLE habits (id TEXT PRIMARY KEY, name_ar TEXT NOT NULL, family TEXT NOT NULL, sort_order INTEGER NOT NULL, created_at INTEGER NOT NULL)',
      '''CREATE TABLE plans (id INTEGER PRIMARY KEY AUTOINCREMENT, habit_id TEXT NOT NULL, started_at INTEGER NOT NULL, stage INTEGER NOT NULL DEFAULT 1,
        stage_started_at INTEGER NOT NULL, total_clean_days INTEGER NOT NULL DEFAULT 0, current_streak INTEGER NOT NULL DEFAULT 0, best_streak INTEGER NOT NULL DEFAULT 0,
        graduated_at INTEGER, archived_at INTEGER, FOREIGN KEY (habit_id) REFERENCES habits(id))''',
      '''CREATE TABLE daily_logs (id INTEGER PRIMARY KEY AUTOINCREMENT, plan_id INTEGER NOT NULL, day TEXT NOT NULL, status TEXT NOT NULL, urge_level INTEGER, note TEXT,
        near_miss_reason TEXT, created_at INTEGER NOT NULL, UNIQUE(plan_id, day), FOREIGN KEY (plan_id) REFERENCES plans(id))''',
      '''CREATE TABLE relapses (id INTEGER PRIMARY KEY AUTOINCREMENT, plan_id INTEGER NOT NULL, at INTEGER NOT NULL, trigger_category TEXT, feeling_before TEXT,
        what_happened TEXT, next_step TEXT, FOREIGN KEY (plan_id) REFERENCES plans(id))''',
      'CREATE TABLE adhkar_log (id INTEGER PRIMARY KEY AUTOINCREMENT, plan_id INTEGER NOT NULL, dhikr_id TEXT NOT NULL, day TEXT NOT NULL, count INTEGER NOT NULL DEFAULT 0, UNIQUE(plan_id, dhikr_id, day))',
      'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
      "CREATE TABLE tongue_events (id INTEGER PRIMARY KEY AUTOINCREMENT, plan_id INTEGER NOT NULL, habit_id TEXT NOT NULL, at INTEGER NOT NULL, kind TEXT NOT NULL DEFAULT 'slip')",
      'CREATE TABLE panic_events (id INTEGER PRIMARY KEY AUTOINCREMENT, plan_id INTEGER NOT NULL, at INTEGER NOT NULL, outcome TEXT NOT NULL, extended INTEGER NOT NULL DEFAULT 0, action_taken TEXT)',
      'CREATE TABLE trigger_events (id INTEGER PRIMARY KEY AUTOINCREMENT, plan_id INTEGER NOT NULL, at INTEGER NOT NULL, place TEXT, state TEXT, severity INTEGER NOT NULL DEFAULT 1, note TEXT)',
      'CREATE TABLE daily_tasks (id INTEGER PRIMARY KEY AUTOINCREMENT, plan_id INTEGER NOT NULL, day TEXT NOT NULL, task TEXT NOT NULL, done INTEGER NOT NULL DEFAULT 0, UNIQUE(plan_id, day))',
      'CREATE TABLE weekly_reports (id INTEGER PRIMARY KEY AUTOINCREMENT, plan_id INTEGER NOT NULL, week_start TEXT NOT NULL, payload TEXT NOT NULL, read_at INTEGER, UNIQUE(plan_id, week_start))',
      'CREATE TABLE milestones_seen (plan_id INTEGER NOT NULL, milestone TEXT NOT NULL, seen_at INTEGER NOT NULL, PRIMARY KEY (plan_id, milestone))',
      'CREATE TABLE smart_windows (id INTEGER PRIMARY KEY AUTOINCREMENT, plan_id INTEGER NOT NULL, weekday INTEGER NOT NULL, start_minute INTEGER NOT NULL, end_minute INTEGER NOT NULL, accepted_at INTEGER NOT NULL, active INTEGER NOT NULL DEFAULT 1)',
      'CREATE TABLE weekly_missions (plan_id INTEGER NOT NULL, week_start TEXT NOT NULL, idx INTEGER NOT NULL, postponed INTEGER NOT NULL DEFAULT 0, light INTEGER NOT NULL DEFAULT 0, done INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (plan_id, week_start))',
      '''CREATE TABLE resistance_sessions (id TEXT PRIMARY KEY, plan_id INTEGER NOT NULL, started_at INTEGER NOT NULL, reason TEXT, alt_key TEXT, outcome TEXT,
        timer_end_at INTEGER, finished_at INTEGER, source TEXT NOT NULL DEFAULT 'room')''',
      'CREATE TABLE replacement_logs (id TEXT PRIMARY KEY, plan_id INTEGER NOT NULL, alt_key TEXT NOT NULL, day TEXT NOT NULL, at INTEGER NOT NULL, helped INTEGER)',
      'CREATE TABLE favorite_alts (plan_id INTEGER NOT NULL, alt_key TEXT NOT NULL, PRIMARY KEY (plan_id, alt_key))',
      'CREATE TABLE xp_transactions (tx_key TEXT PRIMARY KEY, plan_id INTEGER NOT NULL, amount INTEGER NOT NULL, kind TEXT NOT NULL, at INTEGER NOT NULL)',
      'CREATE TABLE achievements (id TEXT PRIMARY KEY, earned_at INTEGER NOT NULL, shown INTEGER NOT NULL DEFAULT 0)',
      '''CREATE TABLE personal_plans (plan_id INTEGER PRIMARY KEY, reasons TEXT NOT NULL DEFAULT '[]', trigger TEXT NOT NULL DEFAULT '', alts TEXT NOT NULL DEFAULT '[]',
        safe_place TEXT NOT NULL DEFAULT '', trusted_name TEXT NOT NULL DEFAULT '', trusted_phone TEXT NOT NULL DEFAULT '', phrase TEXT NOT NULL DEFAULT '', dhikr_id TEXT NOT NULL DEFAULT '')''',
      'CREATE TABLE if_then_plans (id INTEGER PRIMARY KEY AUTOINCREMENT, plan_id INTEGER NOT NULL, situation TEXT NOT NULL, response TEXT NOT NULL)',
      'CREATE TABLE journal_entries (id INTEGER PRIMARY KEY AUTOINCREMENT, plan_id INTEGER NOT NULL, at INTEGER NOT NULL, kind TEXT NOT NULL, text TEXT NOT NULL)',
      'CREATE TABLE letters (id INTEGER PRIMARY KEY AUTOINCREMENT, plan_id INTEGER NOT NULL, created_at INTEGER NOT NULL, text TEXT NOT NULL, rule TEXT NOT NULL, opened_at INTEGER)',
      'CREATE TABLE habit_baselines (plan_id INTEGER PRIMARY KEY, per_day REAL NOT NULL, pack_price REAL NOT NULL, pack_size REAL NOT NULL)',
      'CREATE TABLE weekly_reviews (plan_id INTEGER NOT NULL, week_start TEXT NOT NULL, change_note TEXT, done_at INTEGER NOT NULL, PRIMARY KEY (plan_id, week_start))',
      'CREATE INDEX idx_logs_plan ON daily_logs(plan_id, day)',
      'CREATE INDEX idx_res_plan ON resistance_sessions(plan_id, started_at)',
    ];
    for (final s in t) { await d.execute(s); }
  }
}
