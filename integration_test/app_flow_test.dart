import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:azkar/core/platform/reminder_plan.dart';
import 'package:azkar/data/models/reminder.dart';
import 'package:azkar/features/reminders/presentation/reminders_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:azkar/app/app.dart';
import 'package:azkar/app/bootstrap.dart';
import 'package:azkar/app/providers.dart';
import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/features/habits/presentation/habits_view_model.dart';
import 'package:azkar/features/wird/presentation/quran_wird_view_model.dart';

/// مسارات التطبيق على المحاكي. كل اختبار يبدأ بتخزين فارغ.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> boot(WidgetTester t, {bool fresh = true}) async {
    // مدينة محفوظة في كل اختبار كي لا يطلب التطبيق الموقع (نافذة نظام تعطّل الاختبارات على محاكٍ جديد).
    if (fresh) SharedPreferences.setMockInitialValues({'prayer_prefs': '{"placeMode":"city","cityId":"cairo"}'});
    final deps = await bootstrap();
    await t.pumpWidget(MultiProvider(providers: buildProviders(deps), child: const AzkarApp()));
    await t.pump(const Duration(seconds: 2));
  }

  T vm<T>(WidgetTester t) => Provider.of<T>(t.element(find.byType(Scaffold).first), listen: false);

  Future<void> openFromHome(WidgetTester t, String label) async {
    final f = find.text(label);
    await t.tap(label == 'أذكاري' ? f.last : f.first); // 'أذكاري' يظهر أيضًا كعنوان الصفحة
    await t.pump(const Duration(seconds: 1));
  }

  Future<void> back(WidgetTester t) async {
    await t.tap(find.byIcon(Icons.arrow_back).first);
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('home shows the wheel', (t) async {
    await boot(t);
    expect(find.text('أذكاري'), findsWidgets);
    expect(find.text('عاداتي'), findsWidgets);
  });

  for (final tab in const ['أذكاري', 'عاداتي', 'مهامي', 'ورد القرآن', 'المكتبة', 'أثر استوقفني', 'الإعدادات']) {
    testWidgets('opens tab $tab and returns home', (t) async {
      await boot(t);
      await openFromHome(t, tab);
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);
      expect(t.takeException(), isNull);
      await back(t);
      expect(find.byIcon(Icons.arrow_back), findsNothing);
    });
  }

  for (final page in const ['الصلاة والأذان', 'ورد الصلوات', 'إحصائياتي']) {
    testWidgets('opens page $page', (t) async {
      await boot(t);
      await openFromHome(t, page);
      await t.pump(const Duration(seconds: 2));
      expect(t.takeException(), isNull);
      expect(find.byType(Scaffold), findsWidgets);
    });
  }

  testWidgets('habit check toggles, persists, and survives a restart', (t) async {
    await boot(t);
    await openFromHome(t, 'عاداتي');
    final h = vm<HabitsViewModel>(t);
    final id = h.habitsOf('azkar').first.id;
    expect(h.hDone(id), isFalse);
    await t.tap(find.byIcon(Icons.check).first);
    await t.pump(const Duration(seconds: 1));
    expect(h.hDone(id), isTrue);
    // إعادة تشغيل: نفس التخزين بدون تفريغ
    await t.pumpWidget(const SizedBox());
    await boot(t, fresh: false);
    expect(vm<HabitsViewModel>(t).hDone(id), isTrue);
  });

  testWidgets('quran wird adds pages and persists', (t) async {
    await boot(t);
    final q = vm<QuranWirdViewModel>(t);
    await q.wAdd(3);
    expect(q.wToday(), 3);
    await t.pumpWidget(const SizedBox());
    await boot(t, fresh: false);
    expect(vm<QuranWirdViewModel>(t).wToday(), 3);
    expect(dayKey(), isNotEmpty);
  });

  testWidgets('library search accepts input without errors', (t) async {
    await boot(t);
    await openFromHome(t, 'المكتبة');
    final field = find.byType(TextField);
    if (field.evaluate().isNotEmpty) {
      await t.enterText(field.first, 'سبحان');
      await t.pump(const Duration(seconds: 1));
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('settings hides Android-only sections on iOS', (t) async {
    await boot(t);
    await openFromHome(t, 'الإعدادات');
    await t.scrollUntilVisible(find.text('التنبيهات والأصوات'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('تجربة شاشة الفتح'), Platform.isIOS ? findsNothing : findsOneWidget);
    expect(find.text('فقاعة الذكر العائمة'), Platform.isIOS ? findsNothing : findsOneWidget);
  });

  testWidgets('habit breaker opens and shows onboarding or home without errors', (t) async {
    await boot(t);
    await t.scrollUntilVisible(find.text('كاسر العادات السيئة'), 300, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('كاسر العادات السيئة'));
    await t.pump(const Duration(seconds: 3));
    expect(t.takeException(), isNull);
    expect(find.text('تعذّر فتح القسم'), findsNothing);
  });

  testWidgets('reminders page opens from settings', (t) async {
    await boot(t);
    await openFromHome(t, 'الإعدادات');
    await t.scrollUntilVisible(find.text('التنبيهات والأصوات'), 300, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('التنبيهات والأصوات'));
    await t.pump(const Duration(seconds: 2));
    expect(t.takeException(), isNull);
  });

  testWidgets('a reminder becomes a pending local notification, and removing it cancels it', (t) async {
    if (!Platform.isIOS) return; // على Android تتولاه خدمة Kotlin
    await boot(t);
    final rem = vm<RemindersViewModel>(t);
    final r = Reminder(id: 4242, title: 'تجربة', body: 'نص', h: 23, m: 59);
    await rem.upsert(r);
    final plugin = FlutterLocalNotificationsPlugin();
    var pending = await plugin.pendingNotificationRequests();
    expect(pending.any((p) => p.id >= reminderIdBase && p.id < reminderIdLimit && p.title == 'تجربة'), isTrue);
    await rem.remove(r);
    pending = await plugin.pendingNotificationRequests();
    expect(pending.any((p) => p.title == 'تجربة'), isFalse);
  });
}
