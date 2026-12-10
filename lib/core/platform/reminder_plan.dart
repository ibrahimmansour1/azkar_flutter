import 'package:azkar/data/models/reminder.dart';

/// نطاق معرّفات إشعارات التنبيهات (مفصول عن الصلاة < 7,000,000 وكاسر العادات 7–8 مليون).
const int reminderIdBase = 8000000, reminderIdLimit = 9000000;

enum PlanRepeat { none, daily, weekly }

class PlannedReminder {
  final int id;
  final String title, body;
  final DateTime at; // أول موعد (محلي)
  final PlanRepeat repeat;
  const PlannedReminder(this.id, this.title, this.body, this.at, this.repeat);
}

/// يحوّل التنبيهات إلى مواعيد إشعارات محلية: يومي/أسبوعي بتكرار النظام، أو لمرة واحدة.
/// أيام الأسبوع 0=الأحد…6=السبت. معرّف الإشعار = قاعدة + (id % 100000) * 10 + يوم (7 = يومي/مرة).
List<PlannedReminder> planReminders(List<Reminder> items, DateTime now) {
  final out = <PlannedReminder>[];
  for (final r in items) {
    if (!r.on) continue;
    final title = r.title.isEmpty ? 'أذكاري' : r.title;
    final key = reminderIdBase + (r.id % 100000) * 10;
    if (r.date.isNotEmpty) {
      final p = r.date.split('-').map(int.tryParse).toList();
      if (p.length != 3 || p.contains(null)) continue;
      final at = DateTime(p[0]!, p[1]!, p[2]!, r.h, r.m);
      if (at.isAfter(now)) out.add(PlannedReminder(key + 7, title, r.body, at, PlanRepeat.none));
    } else if (r.days.isEmpty) {
      var at = DateTime(now.year, now.month, now.day, r.h, r.m);
      if (!at.isAfter(now)) at = DateTime(now.year, now.month, now.day + 1, r.h, r.m);
      out.add(PlannedReminder(key + 7, title, r.body, at, PlanRepeat.daily));
    } else {
      for (final d in r.days.toSet()) {
        if (d < 0 || d > 6) continue;
        var at = DateTime(now.year, now.month, now.day, r.h, r.m);
        var add = (d - (now.weekday % 7) + 7) % 7;
        at = DateTime(at.year, at.month, at.day + add, r.h, r.m);
        if (!at.isAfter(now)) at = DateTime(at.year, at.month, at.day + 7, r.h, r.m);
        out.add(PlannedReminder(key + d, title, r.body, at, PlanRepeat.weekly));
      }
    }
  }
  return out;
}
