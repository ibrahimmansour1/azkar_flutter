import 'package:azkar/app/context_ext.dart';
import 'package:azkar/features/habits/presentation/habits_view_model.dart';
import 'package:azkar/features/wird/presentation/quran_wird_view_model.dart';
import 'package:provider/provider.dart';
import 'package:azkar/features/prayer_times/domain/prayer_models.dart';
import 'dart:async';
import 'dart:math';
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/features/prayer_times/presentation/prayer_view_model.dart';
import 'package:azkar/features/prayer_wird/data/prayer_wird_vm.dart';
import 'package:azkar/core/ui/ui.dart';

/// قسم في العجلة الرئيسية.
class HomeSection {
  final String id, name;
  final IconData icon;
  const HomeSection(this.id, this.name, this.icon);
}

/// 10 أقسام (الأذان والقبلة داخل «الصلاة والأذان»).
const List<HomeSection> homeSections = [
  HomeSection('items', 'أذكاري', Icons.blur_circular),
  HomeSection('habits', 'عاداتي', Icons.checklist_rounded),
  HomeSection('tasks', 'مهامي', Icons.task_alt),
  HomeSection('wird', 'ورد القرآن', Icons.auto_stories_outlined),
  HomeSection('lib', 'المكتبة', Icons.local_library_outlined),
  HomeSection('athar', 'أثر استوقفني', Icons.lightbulb_outline),
  HomeSection('prayer', 'الصلاة والأذان', Icons.mosque_outlined),
  HomeSection('pwird', 'ورد الصلوات', Icons.schedule),
  HomeSection('stats', 'إحصائياتي', Icons.bar_chart_rounded),
  HomeSection('set', 'الإعدادات', Icons.tune),
];

String _homeHm(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'ص' : 'م'}';
}

String _homeCd(Duration d) {
  final s = d.inSeconds < 0 ? 0 : d.inSeconds;
  return '${(s ~/ 3600).toString().padLeft(2, '0')}:${((s % 3600) ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
}

/// الشاشة الرئيسية: ترحيب + بحث + عجلة أقسام (المنتصف = الصلاة القادمة بعدّاد حي) + 3 كروت لليوم.
class HomeView extends StatefulWidget {
  final void Function(String id) onOpen;
  const HomeView({super.key, required this.onOpen});
  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    context.watch<HabitsViewModel>();
    context.watch<QuranWirdViewModel>();
    return ListenableBuilder(
      listenable: Listenable.merge([context.habits.log, context.quran, context.settings, context.read<PrayerTimesViewModel>(), context.read<PrayerWirdVm>()]),
      builder: (context, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                muted(context, 'السلام عليكم'),
                Text('أذكاري', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: context.pal.tx)),
              ]),
            ),
            GestureDetector(
              onTap: () => widget.onOpen('set'),
              child: Container(
                width: 42, height: 42,
                decoration: BoxDecoration(shape: BoxShape.circle, color: context.pal.card, border: Border.all(color: context.pal.bd)),
                child: Icon(Icons.tune, color: context.pal.g, size: 22),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 6),
        TextField(
          onChanged: (v) => setState(() => q = v.trim()),
          decoration: InputDecoration(
            hintText: 'ابحث في كل التطبيق',
            prefixIcon: Icon(Icons.search, color: context.pal.mu),
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide(color: context.pal.bd)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide(color: context.pal.bd)),
          ),
        ),
        const SizedBox(height: 14),
        if (q.isNotEmpty) ..._results() else ...[
          _Wheel(onOpen: widget.onOpen),
          const SizedBox(height: 16),
          _chips(),
          const SizedBox(height: 12),
          _habitEntry(),
          _muhasabaEntry(),
        ],
      ]),
    );
  }

  List<Widget> _results() {
    final s = q.toLowerCase();
    final secs = homeSections.where((e) => e.name.contains(s)).toList();
    final habs = [...context.habits.habitsOf('azkar'), ...context.habits.habitsOf('worship')].where((h) => h.name.contains(s)).take(12).toList();
    if (secs.isEmpty && habs.isEmpty) return [Padding(padding: const EdgeInsets.all(24), child: Center(child: muted(context, 'لا نتائج')))];
    return [
      for (final e in secs) Panel(child: ListTile(contentPadding: EdgeInsets.zero, leading: Icon(e.icon, color: context.pal.g), title: Text(e.name), onTap: () => widget.onOpen(e.id))),
      for (final h in habs) Panel(child: ListTile(contentPadding: EdgeInsets.zero, leading: habitIcon(h.icon, size: 24), title: Text(h.name), subtitle: const Text('عادة'), onTap: () => widget.onOpen('habits'))),
    ];
  }

  Widget _muhasabaEntry() => Panel(
        key: const Key('muhasaba_entry'),
        onTap: () => widget.onOpen('muhasaba'),
        child: Row(children: [
          Container(width: 46, height: 46, decoration: BoxDecoration(color: context.pal.gold.withValues(alpha: .16), borderRadius: BorderRadius.circular(14)), child: Icon(Icons.self_improvement, color: context.pal.gold)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('محاسبتي', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: context.pal.tx)),
            muted(context, 'راجع يومك بهدوء، وحدّد وقتك بنفسك'),
          ])),
          Icon(Icons.chevron_left_rounded, color: context.pal.mu),
        ]),
      );

  Widget _habitEntry() => Panel(
        onTap: () => widget.onOpen('habitbreaker'),
        child: Row(children: [
          Container(width: 46, height: 46, decoration: BoxDecoration(color: context.pal.g.withValues(alpha: .12), borderRadius: BorderRadius.circular(14)), child: Icon(Icons.route_rounded, color: context.pal.g)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('كاسر العادات السيئة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: context.pal.tx)),
            muted(context, 'رحلة هادئة نحو التحرر من العادات'),
          ])),
          Icon(Icons.chevron_left_rounded, color: context.pal.mu),
        ]),
      );

  Widget _chips() {
    final habs = [...context.habits.habitsOf('azkar'), ...context.habits.habitsOf('worship')].where((h) => h.appliesOn(DateTime.now())).toList();
    final hd = habs.where((h) => context.habits.hDone(h.id)).length;
    final cards = <(String, String, String)>[
      ('${context.quran.wToday()} من ${context.quran.wGoal}', 'ورد اليوم (صفحات)', 'wird'),
      ('$hd من ${habs.length}', 'عادات اليوم', 'habits'),
      (context.read<PrayerWirdVm>().total == 0 ? 'أضف وردك' : '${context.read<PrayerWirdVm>().doneCount} من ${context.read<PrayerWirdVm>().total}', 'ورد الصلوات', 'pwird'),
    ];
    return Row(children: [
      for (var i = 0; i < cards.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: GestureDetector(
            onTap: () => widget.onOpen(cards[i].$3),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
              decoration: BoxDecoration(color: context.pal.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: context.pal.bd)),
              child: Column(children: [
                Text(cards[i].$1, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: context.pal.g)),
                const SizedBox(height: 2),
                Text(cards[i].$2, textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: context.pal.mu)),
              ]),
            ),
          ),
        ),
      ],
    ]);
  }
}

/// العجلة: الأقسام حول منتصف يعرض الصلاة القادمة. الوضع الفخم = حلقة ذهبية ومنتصف ذهبي.
class _Wheel extends StatelessWidget {
  final void Function(String id) onOpen;
  const _Wheel({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    context.watch<HabitsViewModel>();
    context.watch<QuranWirdViewModel>();
    return LayoutBuilder(builder: (context, c) {
      final size = min(c.maxWidth, 400.0), R = size / 2, n = homeSections.length, royal = context.darkUi;
      final ib = R * .27; // قطر دائرة الأيقونة
      return Center(
        child: Container(
          width: size, height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: context.pal.card,
            border: Border.all(color: royal ? context.pal.gold : context.pal.bd, width: royal ? 6 : 1),
            boxShadow: royal ? const [BoxShadow(color: Color(0x88000000), blurRadius: 24, offset: Offset(0, 8))] : const [BoxShadow(color: Color(0x1F0F6B4F), blurRadius: 26, offset: Offset(0, 8))],
          ),
          child: Stack(children: [
            Positioned.fill(child: CustomPaint(painter: _LinesPainter(n, royal ? context.pal.gold.withValues(alpha: .4) : context.pal.bd))),
            for (var i = 0; i < n; i++) _item(context, i, n, R, ib),
            Center(child: _Hub(size: size * .32, onTap: () => onOpen('prayer'))),
          ]),
        ),
      );
    });
  }

  Widget _item(BuildContext context, int i, int n, double R, double ib) {
    final a = -pi / 2 + (i + .5) * 2 * pi / n, r = R * .70;
    final s = homeSections[i], w = R * .44;
    return Positioned(
      left: R + cos(a) * r - w / 2,
      top: R + sin(a) * r - ib * .62,
      width: w,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onOpen(s.id),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: ib, height: ib,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: context.darkUi ? context.pal.gm : context.pal.g.withValues(alpha: .10),
              border: context.darkUi ? Border.all(color: context.pal.gold, width: 1.5) : null,
            ),
            child: Icon(s.icon, color: context.pal.g, size: ib * .55),
          ),
          const SizedBox(height: 3),
          Text(s.name, textAlign: TextAlign.center, maxLines: 2, style: TextStyle(color: context.pal.tx, fontWeight: FontWeight.w700, fontSize: R * .058, height: 1.15)),
        ]),
      ),
    );
  }
}

/// منتصف العجلة: الصلاة القادمة وعدّاد تنازلي حي.
class _Hub extends StatefulWidget {
  final double size;
  final VoidCallback onTap;
  const _Hub({required this.size, required this.onTap});
  @override
  State<_Hub> createState() => _HubState();
}

class _HubState extends State<_Hub> {
  Timer? t;
  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(seconds: 1), (_) { if (mounted) setState(() {}); });
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<HabitsViewModel>();
    context.watch<QuranWirdViewModel>();
    final now = DateTime.now(), n = context.read<PrayerTimesViewModel>().next(now), royal = context.darkUi;
    final fg = royal ? context.pal.bg : context.pal.on;
    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        width: widget.size, height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: royal ? RadialGradient(colors: [context.pal.gold.withValues(alpha: .95), context.pal.gold.withValues(alpha: .75)]) : LinearGradient(colors: [context.pal.g, context.pal.gd], begin: Alignment.topRight, end: Alignment.bottomLeft),
          border: Border.all(color: royal ? context.pal.bg : context.pal.card, width: 4),
          boxShadow: [BoxShadow(color: (royal ? context.pal.gold : context.pal.g).withValues(alpha: .4), blurRadius: 16)],
        ),
        child: n == null
            ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.location_on, color: fg, size: widget.size * .3), Text('حدد موقعك', style: TextStyle(color: fg, fontSize: widget.size * .12, fontWeight: FontWeight.bold))])
            : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('الصلاة القادمة', style: TextStyle(color: fg.withValues(alpha: .8), fontSize: widget.size * .095)),
                Text(n.prayer.ar, style: TextStyle(color: fg, fontSize: widget.size * .2, fontWeight: FontWeight.w800)),
                Text(_homeCd(n.at.difference(now)), style: TextStyle(color: fg, fontSize: widget.size * .135, fontWeight: FontWeight.w600, fontFeatures: const [FontFeature.tabularFigures()])),
              ]),
      ),
    );
  }
}

class _LinesPainter extends CustomPainter {
  final int n;
  final Color color;
  _LinesPainter(this.n, this.color);
  @override
  void paint(Canvas c, Size s) {
    final ctr = s.center(Offset.zero), R = s.width / 2;
    final p = Paint()..color = color..strokeWidth = 1.2;
    for (var i = 0; i < n; i++) {
      final a = -pi / 2 + i * 2 * pi / n;
      c.drawLine(ctr + Offset(cos(a), sin(a)) * (R * .2), ctr + Offset(cos(a), sin(a)) * R, p);
    }
  }

  @override
  bool shouldRepaint(_LinesPainter o) => o.color != color || o.n != n;
}
