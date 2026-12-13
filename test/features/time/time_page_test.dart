import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/features/time/domain/time_models.dart';
import 'package:azkar/features/time/presentation/time_page.dart';
import '../../helpers/muhasaba_harness.dart';

String u(String pkg, String label, String cat, int min) => jsonEncode({'pkg': pkg, 'label': label, 'cat': cat, 'ms': min * 60000, 'opens': 4});

void forbiddenWordsAbsent(WidgetTester t) {
  final all = t.allWidgets.whereType<Text>().map((e) => e.data ?? '').join(' ');
  for (final w in ['إدمان', 'بتضيع وقتك', 'فشلت', 'ممنوع']) {
    expect(all.contains(w), isFalse, reason: 'forbidden word: $w');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('turning tracking on explains the permission first; "not now" keeps the module alive', (t) async {
    final h = Harness(t);
    await h.start(const TimePage(), onboarded: true);
    await h.tap(find.byKey(const Key('track_switch')));
    expect(find.byKey(const Key('perm_title')), findsOneWidget);
    expect(find.textContaining('مش بنقرا رسايلك'), findsOneWidget);
    await h.tap(find.byKey(const Key('perm_later')));
    expect(h.plat.opened, isEmpty);
    expect(h.time.settings.tracking, isTrue);
    expect(find.byKey(const Key('need_perm')), findsOneWidget);
    forbiddenWordsAbsent(t);
    await h.dispose();
  });

  testWidgets('"open settings" goes to the usage screen; returning with the permission is detected automatically', (t) async {
    final h = Harness(t);
    await h.start(const TimePage(), onboarded: true);
    await h.tap(find.byKey(const Key('track_switch')));
    await h.tap(find.byKey(const Key('perm_open')));
    expect(h.plat.opened, ['usage']);
    // المستخدم يمنح الإذن من الإعدادات ثم يرجع للتطبيق
    h.plat.usage = true;
    h.plat.todayJson = '[${u('com.a', 'إنستجرام', 'social', 50)},${u('com.b', 'يوتيوب', 'video', 90)}]';
    for (final st in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      t.binding.handleAppLifecycleStateChanged(st);
    }
    // إعادة التحميل بها استعلامات قاعدة بيانات متتالية (حقيقية) فنكرّر الانتظار حتى تنتهي
    for (var i = 0; i < 30 && find.byKey(const Key('after_return')).evaluate().isEmpty; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(const Key('after_return')), findsOneWidget);
    expect(find.textContaining('تمام ✓'), findsOneWidget);
    expect(find.byKey(const Key('today_total')), findsOneWidget);
    expect(find.textContaining('ساعتين و20 دقيقة'), findsWidgets); // 140 دقيقة
    forbiddenWordsAbsent(t);
    await h.dispose();
  });

  testWidgets('top apps are listed by time and "set a limit" creates a limit that is pushed to the platform', (t) async {
    final h = Harness(t);
    h.plat.usage = true;
    h.plat.todayJson = '[${u('com.a', 'إنستجرام', 'social', 50)},${u('com.b', 'يوتيوب', 'video', 90)}]';
    await h.start(const TimePage(), onboarded: true);
    await t.runAsync(() => h.time.setTracking(true));
    await h.settle();
    expect(find.byKey(const Key('top_com.b')), findsOneWidget);
    await h.tap(find.byKey(const Key('limit_com.a')));
    await h.tap(find.byKey(const Key('lim_60')));
    final j = jsonDecode(h.plat.pushes.last) as Map;
    expect((j['limits'] as List).any((l) => l['target'] == 'pkg:com.a' && l['limitMin'] == 60), isTrue);
    await h.dispose();
  });

  testWidgets('first block rule: usage permission, then overlay permission are asked one at a time, each with "not now"', (t) async {
    final h = Harness(t);
    await h.start(const TimePage(), onboarded: true);
    await h.tap(find.byKey(const Key('add_rule')));
    expect(find.byKey(const Key('perm_title')), findsOneWidget); // إذن الاستخدام أولًا
    await h.tap(find.byKey(const Key('perm_later')));
    expect(h.plat.opened, isEmpty);
    h.plat.usage = true;
    await h.tap(find.byKey(const Key('add_rule')));
    expect(find.textContaining('نعرض شاشة فوقه'), findsOneWidget); // ثم إذن العرض
    await h.tap(find.byKey(const Key('perm_open')));
    expect(h.plat.opened, ['overlay']);
    await h.dispose();
  });

  testWidgets('adding a time-limit rule, toggling and deleting it; stop button always available', (t) async {
    final h = Harness(t);
    h.plat.usage = true;
    h.plat.overlay = true;
    await h.start(const TimePage(), onboarded: true);
    await h.tap(find.byKey(const Key('add_rule')));
    expect(find.byKey(const Key('rule_save')), findsOneWidget);
    await h.tap(find.byKey(const Key('cat_social')));
    await h.tap(find.byKey(const Key('limit_inc')));
    await h.tap(find.byKey(const Key('rule_save')));
    expect(h.time.rules.single.kind, RuleKind.timeLimit);
    expect(h.time.rules.single.target, 'cat:social');
    expect(h.time.rules.single.limitMin, 50);
    expect(find.byKey(const Key('stop_blocking')), findsOneWidget);
    expect(find.textContaining('الحجب شغال ✓'), findsOneWidget);
    await h.tap(find.byKey(const Key('stop_blocking')));
    await h.tap(find.byKey(const Key('stop_ok')));
    expect(h.time.settings.blocking, isFalse);
    expect(((jsonDecode(h.plat.pushes.last) as Map)['enabled']), false);
    expect(find.byKey(const Key('resume_blocking')), findsOneWidget);
    await h.tap(find.byKey(const Key('resume_blocking')));
    expect(h.time.settings.blocking, isTrue);
    await h.tap(find.byKey(Key('del_${h.time.rules.single.id}')));
    expect(h.time.rules, isEmpty);
    await h.dispose();
  });

  testWidgets('status line offers the 5-minute exemption only while today\'s one is unused', (t) async {
    final h = Harness(t);
    h.plat.usage = true;
    h.plat.overlay = true;
    await h.start(const TimePage(), onboarded: true);
    await h.tap(find.byKey(const Key('lock_now')));
    await h.tap(find.byKey(const Key('lock_video')));
    await h.tap(find.byKey(const Key('lock_go')));
    expect(find.textContaining('استثناء 5 دقايق متاح'), findsOneWidget);
    h.plat.snoozeUsed = true;
    await t.runAsync(() => h.time.refresh());
    await h.settle();
    expect(find.textContaining('استثناء 5 دقايق متاح'), findsNothing);
    expect(find.textContaining('الحجب شغال ✓'), findsOneWidget);
    await h.dispose();
  });

  testWidgets('"lock something now" creates an hour-long timed block per category', (t) async {
    final h = Harness(t);
    h.plat.usage = true;
    h.plat.overlay = true;
    await h.start(const TimePage(), onboarded: true);
    await h.tap(find.byKey(const Key('lock_now')));
    await h.tap(find.byKey(const Key('lock_social')));
    await h.tap(find.byKey(const Key('lock_games')));
    await h.tap(find.byKey(const Key('lock_go')));
    expect(h.time.rules.length, 2);
    expect(h.time.rules.every((r) => r.kind == RuleKind.timed), isTrue);
    await h.dispose();
  });

  testWidgets('rest day can be chosen and is pushed; exceptions screen states the locked list', (t) async {
    final h = Harness(t);
    await h.start(const TimePage(), onboarded: true);
    await h.tap(find.byKey(const Key('rest_day')));
    await h.tap(find.byKey(const Key('rest_6'))); // الجمعة
    expect(h.time.settings.graceDow, 6);
    expect(((jsonDecode(h.plat.pushes.last) as Map)['graceDow']), 6);
    expect(find.textContaining('استثناء أساسي'), findsOneWidget);
    await h.dispose();
  });

  testWidgets('weekly report renders a sentence and 7 bars once tracking has data', (t) async {
    final h = Harness(t);
    h.plat.usage = true;
    h.plat.todayJson = '[${u('com.a', 'إنستجرام', 'social', 50)}]';
    await h.start(const TimePage(), onboarded: true);
    await t.runAsync(() => h.time.setTracking(true));
    await h.settle();
    await t.dragUntilVisible(find.byKey(const Key('week_sentence')), find.byType(ListView).first, const Offset(0, -300));
    expect(find.byKey(const Key('week_sentence')), findsOneWidget);
    expect(find.byKey(const Key('wbar_6')), findsOneWidget);
    forbiddenWordsAbsent(t);
    await h.dispose();
  });
}
