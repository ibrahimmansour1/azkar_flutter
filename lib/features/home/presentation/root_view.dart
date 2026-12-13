import 'package:azkar/core/platform/platform_features.dart';
import 'package:azkar/features/reminders/presentation/reminders_view_model.dart';
import 'package:azkar/features/activity/data/pending_sync.dart';
import 'package:azkar/app/context_ext.dart';
import 'package:azkar/features/dhikr/presentation/items_view_model.dart';
import 'package:azkar/features/settings/presentation/settings_view_model.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:azkar/core/l10n/l10n.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/data/models/app_models.dart';
import 'package:azkar/features/adhan/presentation/adhan_settings_page.dart';
import 'package:azkar/features/habit_breaker/presentation/screens/hb_entry.dart';
import 'package:azkar/features/muhasaba/presentation/muhasaba_page.dart';
import 'package:azkar/features/prayer_times/presentation/prayer_home_page.dart';
import 'package:azkar/features/prayer_wird/presentation/prayer_wird_page.dart';
import 'package:azkar/features/qibla/presentation/qibla_page.dart';
import 'package:azkar/features/reminders/data/prayer_alerts_scheduler.dart';
import 'package:azkar/features/tasks/presentation/productivity_view_model.dart';
import 'package:azkar/core/platform/widget_sync.dart';
import 'package:azkar/features/athar/presentation/athar_tab.dart';
import 'package:azkar/features/habits/presentation/habits_tab.dart';
import 'package:azkar/features/home/presentation/home_view.dart';
import 'package:azkar/features/dhikr/presentation/items_tab.dart';
import 'package:azkar/features/library/presentation/library_tab.dart';
import 'package:azkar/features/home/presentation/lock_screen.dart';
import 'package:azkar/features/settings/presentation/settings_tab.dart';
import 'package:azkar/core/ui/ui.dart';
import 'package:azkar/features/stats/presentation/stats_tab.dart';
import 'package:azkar/features/tasks/presentation/tasks_tab.dart';
import 'package:azkar/features/wird/presentation/dua_wird_view.dart';
import 'package:azkar/features/wird/presentation/wird_view.dart';

class Root extends StatefulWidget {
  const Root({super.key});
  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> with WidgetsBindingObserver {
  int tab = 0;
  bool home = true; // الشاشة الرئيسية (العجلة)
  Item? lockItem;
  bool lockFromNative = false;
  late final Prod _prod;

  static const titles = ['أذكاري', 'العادات', 'المهام', 'ورد القرآن', 'المكتبة', 'أثر استوقفني', 'الإعدادات'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _prod = context.read<Prod>();
    _prod.addListener(_prodMsg);
    context.read<PlatformFeatures>().onUnlock = () => _showLock(fromNative: true);
    context.read<PlatformFeatures>().onOpenTab = _openMode;
    context.read<PlatformFeatures>().initialMode().then((m) {
      if (m != null) _openMode(m);
    });
    WidgetSync.start(context.read<PlatformFeatures>(), context.read<Prod>(), context.settings, context.habits, context.quran, context.duaWird);
    prayerTapTick.addListener(_prayerTap);
    context.read<PrayerAlertsScheduler>().launchedFromNotification().then((v) { if (v != null) _openMode(v); });
  }

  void _prayerTap() => _openMode(prayerTapPayload);

  /// يفتح الشاشة المطلوبة من الويدجتس/الإشعارات (tasks, addTask, wird, pomodoro, unlock).
  void _openMode(String m) {
    if (!mounted) return;
    switch (m) {
      case 'unlock':
        _showLock(fromNative: true);
        break;
      case 'tasks':
      case 'addTask':
      case 'pomodoro':
        setState(() { tab = 2; home = false; });
        break;
      case 'wird':
        setState(() { tab = 3; home = false; });
        break;
      case 'wird_prayer':
      case 'wird':
        Navigator.push(context, MaterialPageRoute(builder: (_) => const PrayerWirdPage()));
        break;
      case 'prayer':
        Navigator.push(context, MaterialPageRoute(builder: (_) => const PrayerHomePage()));
        break;
      case 'muhasaba':
        Navigator.push(context, MaterialPageRoute(builder: (_) => const MuhasabaPage()));
        break;
      case 'habit:today':
      case 'habit:urge':
      case 'habit:relapse':
        Navigator.push(context, MaterialPageRoute(builder: (_) => HabitBreakerEntry(initial: m.split(':').last)));
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _prod.removeListener(_prodMsg);
    prayerTapTick.removeListener(_prayerTap);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      context.read<PendingSync>().drain();
      context.settings.applyNative();
      WidgetSync.schedule();
      context.read<PrayerAlertsScheduler>().onResume();
      setState(() {}); // تحديث حالة الصلاحيات
    }
  }

  /// فتح قسم من العجلة: تبويبات داخلية أو صفحات مستقلة.
  void _openSection(String id) {
    const tabs = {'items': 0, 'habits': 1, 'tasks': 2, 'wird': 3, 'lib': 4, 'athar': 5, 'set': 6};
    if (tabs.containsKey(id)) { setState(() { tab = tabs[id]!; home = false; }); return; }
    Widget? w;
    switch (id) {
      case 'prayer': w = const PrayerHomePage(); break;
      case 'adhan': w = const AdhanSettingsPage(); break;
      case 'qibla': w = const QiblaPage(); break;
      case 'pwird': w = const PrayerWirdPage(); break;
      case 'habitbreaker': w = const HabitBreakerEntry(); break;
      case 'muhasaba': w = const MuhasabaPage(); break;
      case 'stats': w = Scaffold(appBar: gradientAppBar(context, 'الإحصائيات'), body: const StatsTab()); break;
    }
    if (w != null) Navigator.push(context, MaterialPageRoute(builder: (_) => w!));
  }

  void _showLock({bool fromNative = false}) {
    if (lockItem != null) return;
    if (context.read<Prod>().quietNow) {
      if (fromNative) context.read<PlatformFeatures>().moveToBack();
      return;
    }
    final it = context.items.pick();
    if (it == null) {
      if (fromNative) context.read<PlatformFeatures>().moveToBack();
      return;
    }
    setState(() {
      lockItem = it;
      lockFromNative = fromNative;
    });
  }

  void _prodMsg() {
    final m = context.read<Prod>().message;
    if (m == null || !mounted) return;
    context.read<Prod>().message = null;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), duration: const Duration(seconds: 3)));
  }

  void _closeLock(int count) {
    final it = lockItem;
    if (it != null) context.items.record(it.text, count, 'unlock');
    final fromNative = lockFromNative;
    setState(() => lockItem = null);
    if (fromNative) context.read<PlatformFeatures>().moveToBack();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<ItemsViewModel>();
    context.watch<SettingsViewModel>();
    final pages = [const ItemsTab(), const HabitsTab(), const TasksTab(), const WirdHub(quran: WirdPage(embedded: true)), const LibraryTab(), const AtharTab(), SettingsTab(onTestLock: () async { if (!await context.read<PlatformFeatures>().testLock()) _showLock(); })];
    return PopScope(
      canPop: false, // الرجوع معطّل أثناء شاشة الفتح الإجبارية؛ وفي الأقسام يرجع للعجلة
      onPopInvoked: (didPop) { if (!didPop && !home && lockItem == null) setState(() => home = true); },
      child: Stack(children: [
        Scaffold(
          appBar: home ? null : gradientAppBar(context, 
            titles[tab],
            leading: home ? null : IconButton(tooltip: 'الرئيسية', icon: const Icon(Icons.arrow_back), onPressed: () => setState(() => home = true)),
          ),
          body: home ? SafeArea(child: HomeView(onOpen: _openSection)) : pages[tab],
        ),
        if (lockItem != null) Positioned.fill(child: LockScreen(item: lockItem!, onClose: _closeLock)),
      ]),
    );
  }
}
