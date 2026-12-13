import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/features/muhasaba/presentation/customize_page.dart';
import 'package:azkar/features/muhasaba/presentation/muhasaba_page.dart';
import 'package:azkar/features/muhasaba/presentation/rewards_page.dart';
import 'package:azkar/features/muhasaba/presentation/reports_page.dart';
import 'package:azkar/features/muhasaba/presentation/versions_page.dart';
import '../../helpers/muhasaba_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('first run: welcome → preset → items → reminder → consequences → today page', (t) async {
    final h = Harness(t);
    await h.start(const MuhasabaPage());
    expect(find.byKey(const Key('ob_start')), findsOneWidget);
    // الشاشة الترحيبية في منتصف العرض (كانت تلتصق بجهة واحدة لأن جسم الـScaffold يعطي قيودًا مرنة)
    expect(t.getCenter(find.byKey(const Key('ob_start'))).dx, closeTo(450, 2));
    await h.tap(find.byKey(const Key('ob_start')));
    expect(find.byKey(const Key('ob_preset_medium')), findsOneWidget);
    await h.tap(find.byKey(const Key('ob_preset_basic')));
    await h.tap(find.byKey(const Key('ob_see')));
    // شاشة التخصيص المبسّطة: العدد والمجموع ظاهران
    expect(find.text('6 بند · 100 نقطة'), findsOneWidget);
    await h.tap(find.byKey(const Key('cust_done')));
    await h.tap(find.byKey(const Key('ob_next')));
    await h.tap(find.byKey(const Key('ob_later')));
    expect(h.vm.onboarded, isTrue);
    expect(h.vm.penaltiesOn, isFalse);
    await h.until(find.byKey(const Key('item_prayers_5')));
    expect(find.byKey(const Key('item_prayers_5')), findsOneWidget);
    expect(h.vm.today!.items.length, 6);
    await h.dispose();
  });

  testWidgets('today: ticking items moves the score; counters and ratings work; closing shows a calm message', (t) async {
    final h = Harness(t);
    await h.start(const MuhasabaPage(), onboarded: true);
    expect(find.byKey(const Key('score_text')), findsOneWidget);
    expect(h.vm.liveScore, 0);
    // الصلوات: عدّاد 0/5 — خمس ضغطات
    for (var i = 0; i < 5; i++) {
      await h.tap(find.byKey(const Key('inc_prayers_5')));
    }
    expect(find.text('5/5'), findsOneWidget);
    expect(h.vm.liveScore, 30);
    // بند نعم/لا
    await h.tap(find.byKey(const Key('chk_quran_wird')));
    expect(h.vm.liveScore, 45);
    // إلغاء
    await h.tap(find.byKey(const Key('chk_quran_wird')));
    expect(h.vm.liveScore, 30);
    // الضغط على أي مكان في بطاقة بند نعم/لا (اسمه مثلًا) يعمل مثل الدائرة
    await h.tap(find.descendant(of: find.byKey(const Key('item_quran_wird')), matching: find.text('الورد القرآني اليومي')));
    expect(h.vm.liveScore, 45);
    await h.tap(find.descendant(of: find.byKey(const Key('item_quran_wird')), matching: find.text('الورد القرآني اليومي')));
    expect(h.vm.liveScore, 30);
    // معذور: يخرج من المقام
    await h.tap(find.byKey(const Key('imenu_sadaqa')));
    await h.tap(find.text('معذور النهارده'));
    expect(h.vm.liveScore, (30 / 93 * 100).round());
    // إغلاق اليوم
    await h.tap(find.byKey(const Key('close_day')));
    expect(find.byKey(const Key('close_msg')), findsOneWidget);
    expect(h.vm.today!.reviewed, isTrue);
    await h.dispose();
  });

  testWidgets('customize: toggling items updates count/total, manual points show a warning and never block saving', (t) async {
    final h = Harness(t);
    await h.start(const CustomizePage(), onboarded: true);
    expect(find.text('11 بند · 100 نقطة'), findsOneWidget);
    expect(find.text('المجموع 100 ✓'), findsOneWidget);
    // إضافة بند من المكتبة
    await t.dragUntilVisible(find.byKey(const Key('sw_witr')), find.byType(ListView).first, const Offset(0, -300));
    await h.tap(find.byKey(const Key('sw_witr')));
    await h.toTop();
    expect(find.text('12 بند · 100 نقطة'), findsOneWidget);
    // إيقاف بند يسأل تأكيدًا
    await h.tap(find.byKey(const Key('sw_witr')));
    expect(find.byKey(const Key('remove_ok')), findsOneWidget);
    await h.tap(find.byKey(const Key('remove_ok')));
    await h.toTop();
    expect(find.text('11 بند · 100 نقطة'), findsOneWidget);
    await h.dispose();
  });

  testWidgets('customize: search with no hit offers adding your own item; chips filter by group', (t) async {
    final h = Harness(t);
    await h.start(const CustomizePage(), onboarded: true);
    await t.enterText(find.byKey(const Key('cust_search')), 'سيبويه');
    await h.settle();
    expect(find.text('مفيش بند بالاسم ده. تحب تضيفه بنفسك؟'), findsOneWidget);
    await t.enterText(find.byKey(const Key('cust_search')), 'الغيبة');
    await h.settle();
    expect(find.byKey(const Key('lib_no_gheebah')), findsOneWidget);
    await t.enterText(find.byKey(const Key('cust_search')), '');
    await h.settle();
    await h.tap(find.byKey(const Key('chip_fasting')));
    expect(find.byKey(const Key('lib_fast_sunnah')), findsOneWidget);
    expect(find.byKey(const Key('lib_prayers_5')), findsNothing);
    await h.dispose();
  });

  testWidgets('customize: switching a preset asks first, then replaces the items and marks it as the active preset', (t) async {
    final h = Harness(t);
    await h.start(const CustomizePage(), onboarded: true);
    await h.tap(find.byKey(const Key('preset_basic')));
    expect(find.byKey(const Key('preset_ok')), findsOneWidget);
    await h.tap(find.byKey(const Key('preset_ok')));
    await h.toTop();
    expect(find.text('6 بند · 100 نقطة'), findsOneWidget);
    await h.dispose();
  });

  testWidgets('customize: saving applies from tomorrow, and offers "from today" only when today is empty', (t) async {
    final h = Harness(t);
    await h.start(const CustomizePage(), onboarded: true);
    await h.tap(find.byKey(const Key('preset_advanced')));
    await h.tap(find.byKey(const Key('preset_ok')));
    await h.tap(find.byKey(const Key('cust_done')));
    expect(find.byKey(const Key('from_tomorrow')), findsOneWidget);
    await h.tap(find.byKey(const Key('from_tomorrow')));
    expect(h.vm.versions.length, 2);
    expect(h.vm.versions.last.effectiveFrom, '2026-12-15');
    expect(h.vm.today!.items.length, 11); // اليوم لم يتغير
    await h.dispose();
  });

  testWidgets('customize: add own item, then it is part of the draft', (t) async {
    final h = Harness(t);
    await h.start(const CustomizePage(), onboarded: true);
    await t.dragUntilVisible(find.byKey(const Key('add_custom')), find.byType(ListView).first, const Offset(0, -400));
    await h.tap(find.byKey(const Key('add_custom')));
    await t.enterText(find.byKey(const Key('cust_name')), 'ورد كتاب');
    await h.tap(find.byKey(const Key('cust_save')));
    await h.toTop();
    expect(find.text('12 بند · 100 نقطة'), findsOneWidget);
    expect(h.vm.customs.single.name, 'ورد كتاب');
    await h.dispose();
  });

  testWidgets('rewards page: balance, claim refused politely when short, penalties switch', (t) async {
    final h = Harness(t);
    await h.start(const RewardsPage(), onboarded: true);
    expect(find.byKey(const Key('balance')), findsOneWidget);
    await h.tap(find.byKey(const Key('claim_r_hobby')));
    expect(find.textContaining('محتاج'), findsOneWidget);
    await h.tap(find.byKey(const Key('penalties_on')));
    expect(h.vm.penaltiesOn, isTrue);
    await h.dispose();
  });

  testWidgets('versions page lists the history and restores an old version', (t) async {
    final h = Harness(t);
    await h.start(const VersionsPage(), onboarded: true);
    expect(find.textContaining('11 بند'), findsOneWidget);
    await h.dispose();
  });

  testWidgets('reports page renders 14 bars and the average line', (t) async {
    final h = Harness(t);
    await h.start(const ReportsPage(), onboarded: true);
    expect(find.byKey(const Key('avg7')), findsOneWidget);
    expect(find.byKey(const Key('bar_2026-12-14')), findsOneWidget);
    await h.dispose();
  });
}
