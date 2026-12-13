import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/features/activity/data/activity_log.dart';
import 'package:azkar/features/time/data/time_service.dart';
import 'package:azkar/features/wird/presentation/quran_wird_view_model.dart';

/// قيم تلقائية من أقسام التطبيق (الأذكار، الورد، الصلوات، وقت الموبايل). المفتاح = معرّف البند، والقيمة بنفس وحدة Entry.v.
abstract class AutoSignals {
  Future<Map<String, double>> forDate(DateTime d);
}

class AppAutoSignals implements AutoSignals {
  final ActivityLog log;
  final QuranWirdViewModel quran;
  final TimeService? time;
  AppAutoSignals(this.log, this.quran, this.time);

  @override
  Future<Map<String, double>> forDate(DateTime d) async {
    final k = dkey(d);
    final m = <String, double>{};
    for (final c in const ['morning', 'evening', 'sleep']) {
      m['adhkar_$c'] = log.hDone(c, d) ? 1 : 0;
    }
    final prayers = const ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'].where((p) => log.hDone(p, d)).length;
    m['prayers_5'] = prayers.toDouble();
    final pages = quran.wDays[k] ?? 0;
    m['quran_wird'] = pages >= quran.wGoal && quran.wGoal > 0 ? 1 : 0;
    m['extra_page'] = pages > quran.wGoal ? 1 : 0;
    final lp = await time?.lessPhoneValue(d);
    if (lp != null) m['less_phone'] = lp;
    return m;
  }
}

class NoSignals implements AutoSignals {
  const NoSignals();
  @override
  Future<Map<String, double>> forDate(DateTime d) async => const {};
}
