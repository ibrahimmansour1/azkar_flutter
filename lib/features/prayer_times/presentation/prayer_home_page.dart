import 'package:azkar/features/reminders/presentation/reminders_view_model.dart';
import 'package:provider/provider.dart';
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/features/adhan/presentation/adhan_settings_page.dart';
import 'package:azkar/features/prayer_times/data/location_service.dart';
import 'package:azkar/features/prayer_times/domain/prayer_models.dart';
import 'package:azkar/features/prayer_times/domain/prayer_prefs.dart';
import 'package:azkar/features/prayer_times/presentation/city_picker.dart';
import 'package:azkar/features/prayer_times/presentation/prayer_settings_page.dart';
import 'package:azkar/features/prayer_times/presentation/prayer_view_model.dart';
import 'package:azkar/features/prayer_wird/presentation/prayer_wird_page.dart';
import 'package:azkar/features/qibla/presentation/qibla_page.dart';
import 'package:azkar/features/reminders/presentation/reminders_page.dart';
import 'package:azkar/core/ui/ui.dart';

String fmtTime(DateTime t) {
  final h12 = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$h12:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'ص' : 'م'}';
}

String fmtDur(Duration d) {
  final s = d.inSeconds < 0 ? 0 : d.inSeconds;
  return '${(s ~/ 3600).toString().padLeft(2, '0')}:${((s % 3600) ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
}

/// شاشة الصلاة: الصلاة القادمة بعدّاد حي، وأوقات اليوم، والروابط للقبلة والأذان والتذكيرات.
class PrayerHomePage extends StatefulWidget {
  const PrayerHomePage({super.key});
  @override
  State<PrayerHomePage> createState() => _PrayerHomePageState();
}

class _PrayerHomePageState extends State<PrayerHomePage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: gradientAppBar(context, 'مواقيت الصلاة', actions: [
        IconButton(tooltip: 'القبلة', icon: const Icon(Icons.explore), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const QiblaPage()))),
        IconButton(tooltip: 'إعدادات الحساب', icon: const Icon(Icons.tune), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrayerSettingsPage()))),
      ]),
      body: ListenableBuilder(
        listenable: Listenable.merge([context.read<PrayerTimesViewModel>(), context.read<PrayerPrefs>()]),
        builder: (context, _) {
          final d = context.read<PrayerTimesViewModel>().today;
          if (d == null) return _empty(context);
          return RefreshIndicator(
            onRefresh: context.read<PrayerTimesViewModel>().refresh,
            child: ListView(padding: const EdgeInsets.all(12), children: [
              _header(context, d),
              _NextCard(day: d),
              for (final p in Prayer.values) _row(d, p),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: OutlinedButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdhanSettingsPage())), icon: const Icon(Icons.volume_up), label: const Text('الأذان والمؤذنون'))),
                const SizedBox(width: 8),
                Expanded(child: OutlinedButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrayerRemindersPage())), icon: const Icon(Icons.notifications_active), label: const Text('التذكيرات والصمت'))),
              ]),
              const SizedBox(height: 8),
              FilledButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrayerWirdPage())), icon: const Icon(Icons.menu_book), label: const Text('ورد الصلوات (قراءة ومراجعة وأذكار)')),
              const SizedBox(height: 20),
            ]),
          );
        },
      ),
    );
  }

  /// لا أوقات بعد: تحميل، أو خطأ مع إعادة المحاولة، أو "حدد موقعك".
  Widget _empty(BuildContext context) {
    if (context.read<PrayerTimesViewModel>().loading && !context.read<PrayerTimesViewModel>().needsPlace) return const Center(child: CircularProgressIndicator());
    if (context.read<PrayerTimesViewModel>().error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off, size: 48),
            const SizedBox(height: 8),
            Text(context.read<PrayerTimesViewModel>().error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(onPressed: context.read<PrayerTimesViewModel>().refresh, icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة')),
            TextButton(onPressed: () => _chooseCity(context), child: const Text('اختيار مدينة')),
          ]),
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.location_off, size: 56),
          const SizedBox(height: 10),
          const Text('حدد موقعك', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          muted(context, _locHelp() ?? 'لحساب مواقيت الصلاة اسمح بالوصول للموقع أو اختر مدينتك يدويًا.'),
          const SizedBox(height: 14),
          FilledButton.icon(onPressed: () => _chooseCity(context), icon: const Icon(Icons.location_city), label: const Text('اختيار مدينة أو محافظة')),
          const SizedBox(height: 6),
          OutlinedButton.icon(onPressed: context.read<PrayerTimesViewModel>().useGps, icon: const Icon(Icons.my_location), label: const Text('استخدام موقعي')),
          ..._locActions(),
        ]),
      ),
    );
  }

  String? _locHelp() {
    switch (context.read<PrayerTimesViewModel>().locStatus) {
      case LocStatus.serviceOff:
        return 'خدمة الموقع (GPS) مغلقة على الجهاز.';
      case LocStatus.denied:
        return 'لم يُمنح إذن الموقع.';
      case LocStatus.deniedForever:
        return 'إذن الموقع مرفوض نهائيًا. فعّله من إعدادات التطبيق.';
      case LocStatus.error:
        return 'تعذّر تحديد موقعك الآن.';
      default:
        return null;
    }
  }

  List<Widget> _locActions() {
    switch (context.read<PrayerTimesViewModel>().locStatus) {
      case LocStatus.serviceOff:
        return [TextButton(onPressed: context.read<PrayerTimesViewModel>().location.openLocationSettings, child: const Text('فتح إعدادات الموقع'))];
      case LocStatus.deniedForever:
        return [TextButton(onPressed: context.read<PrayerTimesViewModel>().location.openAppSettings, child: const Text('فتح إعدادات التطبيق'))];
      default:
        return [];
    }
  }

  Future<void> _chooseCity(BuildContext context) async {
    final c = await pickEgyptCity(context);
    if (c != null) await context.read<PrayerTimesViewModel>().setCity(c.id);
  }

  Widget _header(BuildContext context, PrayerDay d) {
    final warn = _locHelp();
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.place, color: context.pal.g),
          const SizedBox(width: 6),
          Expanded(child: Text(d.place, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
          if (context.read<PrayerTimesViewModel>().loading) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
        ]),
        const SizedBox(height: 4),
        Row(children: [
          Chip(label: Text(d.sourceLabel), visualDensity: VisualDensity.compact),
          const SizedBox(width: 6),
          if (d.stale) Chip(label: const Text('غير محدث'), visualDensity: VisualDensity.compact, backgroundColor: const Color(0xFFFFE0B2)),
        ]),
        if (context.read<PrayerPrefs>().placeMode == 'gps' && warn != null) ...[muted(context, warn, size: 12), ..._locActions()],
        if (context.read<PrayerTimesViewModel>().locStatus == LocStatus.reduced) muted(context, 'الموقع تقريبي — فعّل الدقة العالية لنتيجة أدق.', size: 12),
        if (context.read<PrayerTimesViewModel>().error != null) Text(context.read<PrayerTimesViewModel>().error!, style: const TextStyle(color: Color(0xFFB3261E), fontSize: 12)),
        Row(children: [
          TextButton.icon(onPressed: () => _chooseCity(context), icon: const Icon(Icons.location_city, size: 18), label: const Text('اختيار مدينة')),
          if (context.read<PrayerPrefs>().placeMode == 'city') TextButton.icon(onPressed: context.read<PrayerTimesViewModel>().useGps, icon: const Icon(Icons.my_location, size: 18), label: const Text('استخدام موقعي')),
          const Spacer(),
          IconButton(tooltip: 'تحديث', onPressed: context.read<PrayerTimesViewModel>().refresh, icon: const Icon(Icons.refresh)),
        ]),
      ]),
    );
  }

  Widget _row(PrayerDay d, Prayer p) {
    final isNext = context.read<PrayerTimesViewModel>().next(DateTime.now())?.prayer == p;
    final t = d.times[p]!;
    return Panel(
      child: Row(children: [
        Icon(p == Prayer.sunrise ? Icons.wb_twilight : Icons.access_time, color: isNext ? context.pal.gold : context.pal.mu),
        const SizedBox(width: 10),
        Expanded(child: Text(p.ar, style: TextStyle(fontSize: 18, fontWeight: isNext ? FontWeight.bold : FontWeight.normal))),
        Text(fmtTime(t), style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isNext ? context.pal.g : context.pal.tx)),
      ]),
    );
  }
}

/// بطاقة الصلاة القادمة بعدّاد تنازلي يتحدث كل ثانية.
class _NextCard extends StatelessWidget {
  final PrayerDay day;
  const _NextCard({required this.day});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<int>(
      stream: Stream.periodic(const Duration(seconds: 1), (i) => i),
      builder: (context, _) {
        final now = DateTime.now();
        final n = context.read<PrayerTimesViewModel>().next(now);
        if (n == null) return const SizedBox.shrink();
        final left = n.at.difference(now);
        if (left.isNegative) WidgetsBinding.instance.addPostFrameCallback((_) => context.read<PrayerTimesViewModel>().refresh());
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(gradient: LinearGradient(colors: [context.pal.gd, context.pal.g]), borderRadius: BorderRadius.circular(18)),
          child: Column(children: [
            Text('الصلاة القادمة', style: TextStyle(color: context.pal.on.withValues(alpha: .8))),
            Text(n.prayer.ar, style: TextStyle(color: context.pal.on, fontSize: 30, fontWeight: FontWeight.bold)),
            Text(fmtTime(n.at) + (n.approx ? ' (تقريبي)' : ''), style: TextStyle(color: context.pal.on, fontSize: 18)),
            const SizedBox(height: 6),
            Text(fmtDur(left), style: TextStyle(color: context.pal.on, fontSize: 40, fontWeight: FontWeight.bold, fontFeatures: const [FontFeature.tabularFigures()])),
          ]),
        );
      },
    );
  }
}
