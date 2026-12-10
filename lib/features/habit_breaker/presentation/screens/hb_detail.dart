import 'package:provider/provider.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/features/habit_breaker/data/habit_models.dart';
import 'package:azkar/features/habit_breaker/data/habit_notifier.dart';
import 'package:azkar/features/habit_breaker/data/habit_store.dart';
import 'package:azkar/features/habit_breaker/domain/habit_engine.dart';
import 'package:azkar/features/habit_breaker/presentation/ds/hb_ds.dart';

String fmtMin(int m) { final h = m ~/ 60, mm = m % 60; final ap = h >= 12 ? 'م' : 'ص'; final hh = h % 12 == 0 ? 12 : h % 12; return '$hh:${mm.toString().padLeft(2, '0')} $ap'; }

class HbDetail extends StatefulWidget {
  final Plan plan;
  const HbDetail({super.key, required this.plan});
  @override
  State<HbDetail> createState() => _DetailState();
}

class _DetailState extends State<HbDetail> {
  late final HabitStore _hs = context.read<HabitStore>();
  Plan get p => widget.plan;
  @override
  void initState() { super.initState(); _hs.addListener(_r); }
  void _r() { if (mounted) setState(() {}); }
  @override
  void dispose() { _hs.removeListener(_r); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final h = context.read<HabitStore>().habitOf(p);
    return DefaultTabController(length: 4, child: HbScaffold(title: context.read<HabitStore>().nameOf(p), body: Column(children: [
      TabBar(labelColor: Hb.emerald, unselectedLabelColor: Hb.mu, indicatorColor: Hb.emerald, labelStyle: hbT(14, w: FontWeight.w800), tabs: const [Tab(text: 'اليوم'), Tab(text: 'المراحل'), Tab(text: 'الحكم'), Tab(text: 'إدارة')]),
      Expanded(child: TabBarView(children: [_today(h), _stages(h), _ruling(h), _manage(h)])),
    ])));
  }

  Widget _today(Habit h) {
    final st = context.read<HabitStore>().streaks(p.id);
    final sd = stageDays(p.stage), el = context.read<HabitStore>().elapsedDays(p).clamp(0, sd);
    final day = dayKey(DateTime.now());
    final m = context.read<HabitStore>().missionFor(p);
    final b = context.read<HabitStore>().baselines[p.id];
    return ListView(padding: const EdgeInsets.all(16), children: [
      HbCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('المرحلة ${p.stage}: ${h.stages[p.stage - 1].title}', style: hbT(18, w: FontWeight.w800)),
        const SizedBox(height: 8), Gauge(el / sd),
        const SizedBox(height: 6), Text('اليوم $el من $sd · ${st.total} يومًا ناجحًا · أطول تتابع ${st.best}', style: hbT(13.5, c: Hb.mu)),
        if (context.read<HabitStore>().canAdv(p)) Padding(padding: const EdgeInsets.only(top: 6), child: Text('أنت جاهز للانتقال. تجده في الشاشة الرئيسية.', style: hbT(14, c: Hb.emerald, w: FontWeight.w700))),
      ])),
      if (h.family == HabitFamily.tongue) HbCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('عدّاد اللسان', style: hbT(17, w: FontWeight.w800)), const SizedBox(height: 6), Row(children: [Expanded(child: HbButton('قاومت', icon: Icons.shield_outlined, onTap: () => context.read<HabitStore>().addTongue(p, 'win'))), const SizedBox(width: 8), Expanded(child: HbButton('زلّ لساني', primary: false, onTap: () => context.read<HabitStore>().addTongue(p, 'slip')))]), const SizedBox(height: 6), Text('اليوم: ${context.read<HabitStore>().tongueOn(p.id, DateTime.now(), 'win')} قاومت · ${context.read<HabitStore>().tongueOn(p.id, DateTime.now(), 'slip')} زلّ', style: hbT(13.5, c: Hb.mu))])),
      if (b != null && h.id == 'smoking') Builder(builder: (c) { final r = smokingSavings(b, st.total); return HbCard(child: Text('تقدير: تجنبت نحو ${r.avoided} سيجارة ووفّرت نحو ${r.money.toStringAsFixed(0)} جنيهًا. هذه أرقام تقريبية مبنية على ما أدخلته.', style: hbT(14.5, h: 1.7))); }),
      HbCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('مهمة الأسبوع', style: hbT(13, c: Hb.mu)),
        Text(context.read<HabitStore>().missionText(p, m), style: hbT(16, w: FontWeight.w700, h: 1.7)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          if (!m.done) HbChoice('أنجزتها', false, () { m.done = true; context.read<HabitStore>().saveMission(m); }),
          if (!m.done && !m.postponed) HbChoice('أؤجلها', false, () { m.postponed = true; context.read<HabitStore>().saveMission(m); }),
          if (!m.done && !m.light) HbChoice('نسخة أخف', false, () { m.light = true; context.read<HabitStore>().saveMission(m); }),
          if (m.done) Text('أنجزتها. أحسنت.', style: hbT(14, c: Hb.emerald, w: FontWeight.w700)),
        ]),
      ])),
      if (h.dailyQuestions.isNotEmpty) HbCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('أسئلة اليوم', style: hbT(16, w: FontWeight.w800)), for (final q in h.dailyQuestions) Padding(padding: const EdgeInsets.only(top: 6), child: Text('• $q', style: hbT(14.5, c: Hb.mu, h: 1.7)))])),
      const HbHeader('أذكار هذه الرحلة'),
      for (final d in h.adhkar) HbCard(onTap: () => context.read<HabitStore>().tapDhikr(p.id, d), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(d.text, style: hbT(16, h: 1.9)),
        if (d.source.isNotEmpty) Text(d.source, style: hbT(12.5, c: Hb.mu)),
        const SizedBox(height: 6),
        Row(children: [Expanded(child: Gauge(context.read<HabitStore>().dhikrCount(p.id, d.id, day) / (d.target < 1 ? 1 : d.target))), const SizedBox(width: 10), Text('${context.read<HabitStore>().dhikrCount(p.id, d.id, day)} / ${d.target}', style: hbT(13.5, w: FontWeight.w700))]),
      ])),
    ]);
  }

  Widget _stages(Habit h) => ListView(padding: const EdgeInsets.all(16), children: [
        for (final s in h.stages) HbCard(color: s.index == p.stage ? Hb.mint : Hb.surface, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(s.index < p.stage ? Icons.check_circle_rounded : (s.index == p.stage ? Icons.play_circle_fill_rounded : Icons.radio_button_unchecked), color: s.index <= p.stage ? Hb.emerald : Hb.sage), const SizedBox(width: 10), Expanded(child: Text('${s.title} · ${s.days} يومًا', style: hbT(17, w: FontWeight.w800)))]),
          const SizedBox(height: 8),
          for (final m in s.missions) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text('• $m', style: hbT(14.5, h: 1.7))),
          if (s.transitionRule.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(s.transitionRule, style: hbT(13.5, c: Hb.mu, h: 1.7))),
        ])),
        if (h.graduationCriteria.isNotEmpty) ...[const HbHeader('معايير التخرج'), for (final g in h.graduationCriteria) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text('• $g', style: hbT(14.5, h: 1.7)))],
      ]);

  Widget _ruling(Habit h) => ListView(padding: const EdgeInsets.all(16), children: [
        Text(h.rulingSummary, style: hbT(16, w: FontWeight.w800, c: Hb.emerald)),
        HbCard(child: Text(h.rulingScreenText, style: hbT(15.5, h: 1.9))),
        for (final e in h.evidence) HbCard(color: Hb.warm, child: Text(e, style: hbT(15, h: 1.9))),
        const HbHeader('باب التوبة'),
        HbCard(color: Hb.mint, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final t in context.read<HabitStore>().seed.tawba) Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(t, style: hbT(15, h: 1.9)))])),
      ]);

  Widget _manage(Habit h) {
    final d = context.read<HabitStore>().dangerOf(p.id);
    return ListView(padding: const EdgeInsets.all(16), children: [
      HbCard(onTap: () async {
        final s = await showTimePicker(context: context, initialTime: TimeOfDay(hour: (d?[0] ?? 1080) ~/ 60, minute: (d?[0] ?? 1080) % 60), helpText: 'بداية الوقت الصعب');
        if (s == null || !mounted) return;
        final e = await showTimePicker(context: context, initialTime: TimeOfDay(hour: ((s.hour * 60 + s.minute + 120) % 1440) ~/ 60, minute: s.minute), helpText: 'نهاية الوقت الصعب');
        if (e == null) return;
        var a = s.hour * 60 + s.minute, b2 = e.hour * 60 + e.minute;
        if (b2 <= a) b2 = 1439;
        await context.read<HabitStore>().setDanger(p.id, a, b2); context.read<HabitNotifier>().reschedule();
      }, child: Row(children: [Icon(Icons.schedule_rounded, color: Hb.emerald), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('وقتي الصعب', style: hbT(16, w: FontWeight.w700)), Text(d == null ? 'لم يُحدَّد بعد' : '${fmtMin(d[0])} – ${fmtMin(d[1])}', style: hbT(13.5, c: Hb.mu))]))])),
      if (p.active) HbCard(onTap: () async { if (await hbConfirm(context, 'أرشفة الرحلة؟', 'تُحفظ بياناتك كلها ويمكنك استئنافها لاحقًا.', yes: 'أرشفة')) { await context.read<HabitStore>().archive(p); context.read<HabitNotifier>().reschedule(); if (mounted) Navigator.pop(context); } }, child: Row(children: [Icon(Icons.inventory_2_outlined, color: Hb.emerald), const SizedBox(width: 12), Text('أرشفة الرحلة', style: hbT(16, w: FontWeight.w700))]))
      else HbCard(onTap: () async { await context.read<HabitStore>().resumePlan(p); context.read<HabitNotifier>().reschedule(); if (mounted) Navigator.pop(context); }, child: Row(children: [Icon(Icons.replay_rounded, color: Hb.emerald), const SizedBox(width: 12), Text('استئناف الرحلة', style: hbT(16, w: FontWeight.w700))])),
      HbCard(onTap: () async { if (await hbConfirm(context, 'إعادة ضبط هذه العادة؟', 'تُمسح سجلات هذه العادة فقط وتبدأ من المرحلة الأولى. لا يمكن التراجع.', yes: 'إعادة ضبط')) { await context.read<HabitStore>().resetHabit(p); if (mounted) hbSnack(context, 'تمت إعادة الضبط.'); } }, child: Row(children: [Icon(Icons.restart_alt_rounded, color: Hb.mu), const SizedBox(width: 12), Text('إعادة ضبط العادة', style: hbT(16, w: FontWeight.w700))])),
    ]);
  }
}

// ---------------- مكتبة البدائل ----------------
class HbAlts extends StatefulWidget {
  final Plan plan;
  const HbAlts({super.key, required this.plan});
  @override
  State<HbAlts> createState() => _AltsState();
}

class _AltsState extends State<HbAlts> {
  late final HabitStore _hs = context.read<HabitStore>();
  int cat = -1;
  Plan get p => widget.plan;
  @override
  void initState() { super.initState(); _hs.addListener(_r); }
  void _r() { if (mounted) setState(() {}); }
  @override
  void dispose() { _hs.removeListener(_r); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final h = context.read<HabitStore>().habitOf(p);
    final idx = [for (var i = 0; i < h.replacements.length; i++) if (cat < 0 || altCategories[cat].$2(h.replacements[i])) i];
    final order = context.read<HabitStore>().ranked(p).where(idx.contains).toList();
    return HbScaffold(title: 'مكتبة البدائل', body: Column(children: [
      SizedBox(height: 56, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), children: [Padding(padding: const EdgeInsets.only(left: 8), child: HbChoice('الكل', cat < 0, () => setState(() => cat = -1))), for (var i = 0; i < altCategories.length; i++) Padding(padding: const EdgeInsets.only(left: 8), child: HbChoice(altCategories[i].$1, cat == i, () => setState(() => cat = i)))])),
      Expanded(child: order.isEmpty ? const HbEmpty('لا بدائل هنا', 'جرّب تصنيفًا آخر.') : ListView(padding: const EdgeInsets.all(16), children: [
        for (final i in order) HbCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(h.replacements[i].action, style: hbT(16, w: FontWeight.w700, h: 1.7)),
          const SizedBox(height: 4), Text('عند: ${h.replacements[i].trigger} · ${h.replacements[i].minutes} دقائق', style: hbT(13, c: Hb.mu)),
          Row(children: [
            TextButton.icon(onPressed: () => context.read<HabitStore>().toggleFav(p.id, context.read<HabitStore>().altKeyFor(h.id, i)), icon: Icon(context.read<HabitStore>().isFav(p.id, context.read<HabitStore>().altKeyFor(h.id, i)) ? Icons.star_rounded : Icons.star_border_rounded, color: Hb.gold), label: Text('مفضل', style: hbT(13.5))),
            TextButton.icon(onPressed: () async { await context.read<HabitStore>().logAlt(p, context.read<HabitStore>().altKeyFor(h.id, i)); if (mounted) hbSnack(context, 'سُجّل أنك نفّذت هذا البديل.'); }, icon: Icon(Icons.check_circle_outline_rounded, color: Hb.emerald), label: Text('نفّذته', style: hbT(13.5))),
          ]),
        ])),
      ])),
    ]));
  }
}

// ---------------- قائمة حماية المحفزات ----------------
class HbProtection extends StatefulWidget {
  final Plan plan;
  const HbProtection({super.key, required this.plan});
  @override
  State<HbProtection> createState() => _ProtState();
}

class _ProtState extends State<HbProtection> {
  Plan get p => widget.plan;
  @override
  Widget build(BuildContext context) {
    final h = context.read<HabitStore>().habitOf(p);
    final n = h.replacements.length, d = [for (var i = 0; i < n; i++) if (context.read<HabitStore>().protDone(p.id, '$i')) i].length;
    return HbScaffold(title: 'حماية المحفزات', body: ListView(padding: const EdgeInsets.all(16), children: [
      Text('جهّز بيئتك قبل أن يأتي الإلحاح. لكل محفز استعداد.', style: hbT(15, c: Hb.mu, h: 1.7)),
      const SizedBox(height: 8), Gauge(n == 0 ? 0 : d / n), const SizedBox(height: 4), Text('$d من $n جاهز', style: hbT(13, c: Hb.mu)),
      for (var i = 0; i < n; i++) HbCard(onTap: () async { await context.read<HabitStore>().setProt(p.id, '$i', !context.read<HabitStore>().protDone(p.id, '$i')); setState(() {}); }, child: Row(children: [
        Icon(context.read<HabitStore>().protDone(p.id, '$i') ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, color: Hb.emerald), const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(h.replacements[i].trigger, style: hbT(13.5, c: Hb.mu)), Text(h.replacements[i].action, style: hbT(15.5, w: FontWeight.w600, h: 1.6))])),
      ])),
    ]));
  }
}
