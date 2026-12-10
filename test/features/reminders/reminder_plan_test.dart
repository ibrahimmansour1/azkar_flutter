import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/core/platform/reminder_plan.dart';
import 'package:azkar/data/models/reminder.dart';

void main() {
  final now = DateTime(2026, 12, 9, 10, 0); // Wednesday 10:00 (jsDay 3)

  test('disabled reminders are skipped', () {
    expect(planReminders([Reminder(id: 1, h: 12, on: false)], now), isEmpty);
  });

  test('daily reminder later today starts today and repeats daily', () {
    final p = planReminders([Reminder(id: 1, title: 'ت', h: 12, m: 30)], now).single;
    expect(p.at, DateTime(2026, 12, 9, 12, 30));
    expect(p.repeat, PlanRepeat.daily);
  });

  test('daily reminder already passed today starts tomorrow', () {
    final p = planReminders([Reminder(id: 1, h: 9, m: 0)], now).single;
    expect(p.at, DateTime(2026, 12, 10, 9, 0));
  });

  test('weekday reminder produces one weekly entry per day, on the right dates', () {
    final ps = planReminders([Reminder(id: 1, h: 8, days: [5, 0])], now); // Fri, Sun
    expect(ps.length, 2);
    expect(ps.every((p) => p.repeat == PlanRepeat.weekly), isTrue);
    final ats = ps.map((p) => p.at).toSet();
    expect(ats, {DateTime(2026, 12, 11, 8), DateTime(2026, 12, 13, 8)});
  });

  test('one-off reminder in the future is scheduled once; in the past is dropped', () {
    final fut = planReminders([Reminder(id: 1, h: 7, date: '2026-12-20')], now).single;
    expect((fut.at, fut.repeat), (DateTime(2026, 12, 20, 7), PlanRepeat.none));
    expect(planReminders([Reminder(id: 2, h: 7, date: '2026-12-01')], now), isEmpty);
  });

  test('ids are unique and inside the reserved reminder range', () {
    final ps = planReminders([Reminder(id: 5, h: 8, days: [0, 1, 2]), Reminder(id: 6, h: 9)], now);
    expect(ps.map((p) => p.id).toSet().length, ps.length);
    expect(ps.every((p) => p.id >= reminderIdBase && p.id < reminderIdLimit), isTrue);
  });

  test('empty title falls back to the app name', () {
    expect(planReminders([Reminder(id: 1, h: 12)], now).single.title, 'أذكاري');
  });
}
