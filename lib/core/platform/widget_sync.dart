import 'package:azkar/core/platform/platform_features.dart';
import 'package:provider/provider.dart';
import 'package:azkar/features/settings/presentation/settings_view_model.dart';
import 'package:azkar/features/habits/presentation/habits_view_model.dart';
import 'package:azkar/features/wird/presentation/quran_wird_view_model.dart';
import 'package:azkar/features/wird/presentation/dua_wird_view_model.dart';
import 'dart:async';
import 'dart:convert';
import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/features/tasks/presentation/productivity_view_model.dart';

/// يدفع لقطة بيانات اليوم لويدجتس الشاشة الرئيسية (بتأخير بسيط لتجميع التغييرات).
class WidgetSync {
  static Timer? _t;
  static bool _started = false;

  static late Prod _prod;
  static late SettingsViewModel _settings;
  static late HabitsViewModel _habits;
  static late QuranWirdViewModel _quran;
  static late DuaWirdViewModel _dua;

  static late PlatformFeatures _native;

  static void start(PlatformFeatures native, Prod prod, SettingsViewModel settings, HabitsViewModel habits, QuranWirdViewModel quran, DuaWirdViewModel dua) {
    if (_started) return;
    _started = true;
    _native = native;
    _prod = prod;
    _settings = settings; _habits = habits; _quran = quran; _dua = dua;
    habits.log.addListener(schedule);
    settings.addListener(schedule);
    _prod.addListener(_onProd);
    schedule();
  }

  // البومودورو يغيّر الحالة كل نصف ثانية؛ لا نرسل إلا عند تغيّر التوقيع.
  static String _sig = '';
  static void _onProd() {
    final s = '${_prod.pmMode}|${_prod.pmRun}|${_prod.pmEnd}|${_prod.pmTask}|${_prod.tasks.length}|${_prod.tasks.where((t) => t.done).length}|${_prod.tlog.length}';
    if (s == _sig) return;
    _sig = s;
    schedule();
  }

  static void schedule() {
    _t?.cancel();
    _t = Timer(const Duration(seconds: 2), push);
  }

  static Future<void> push() async {
    final now = DateTime.now();
    final T = dkey(now);
    var done = 0, total = 0;
    for (final g in ['azkar', 'worship']) {
      for (final h in _habits.habitsOf(g)) {
        if (!h.appliesOn(now)) continue;
        total++;
        if (_habits.hDone(h.id)) done++;
      }
    }
    final open = _prod.open;
    final dueToday = _prod.sorted(open.where((t) => t.due.isNotEmpty && t.due.compareTo(T) <= 0));
    final dn = _prod.doneOn(T);
    final pt = _prod.tasks.where((t) => t.id == _prod.pmTask);
    final data = {
      'date': T,
      'habitsDone': done, 'habitsTotal': total,
      'wirdToday': _quran.wToday(), 'wirdGoal': _quran.wGoal,
      'duasToday': _dua.duasOn(now), 'duaGoal': _settings.duaGoal,
      'tasksDone': dn, 'tasksTotal': dn + dueToday.length,
      'tasks': [for (final t in dueToday.take(5)) {'t': t.title, 'p': t.pri, 'time': t.time}],
      'streak': _prod.streak,
      'pomoMode': _prod.pmMode, 'pomoRun': _prod.pmRun, 'pomoEnd': _prod.pmEnd, 'pomoLeft': _prod.leftMs,
      'pomoTask': pt.isEmpty ? '' : pt.first.title,
    };
    await _native.pushWidgets(jsonEncode(data));
  }
}
