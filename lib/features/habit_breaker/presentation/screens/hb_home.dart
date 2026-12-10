import 'package:provider/provider.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/features/habit_breaker/data/habit_models.dart';
import 'package:azkar/features/habit_breaker/data/habit_store.dart';
import 'package:azkar/features/habit_breaker/domain/habit_engine.dart';
import 'package:azkar/features/habit_breaker/presentation/ds/hb_ds.dart';
import 'package:azkar/features/habit_breaker/presentation/screens/hb_detail.dart';
import 'package:azkar/features/habit_breaker/presentation/screens/hb_entry.dart';
import 'package:azkar/features/habit_breaker/presentation/screens/hb_insight.dart';
import 'package:azkar/features/habit_breaker/presentation/screens/hb_more.dart';
import 'package:azkar/features/habit_breaker/presentation/screens/hb_room.dart';

void hbPush(BuildContext c, Widget w) => Navigator.of(c).push(MaterialPageRoute(builder: (_) => w));

class HabitHome extends StatefulWidget {
  final String initial;
  const HabitHome({super.key, this.initial = ''});
  @override
  State<HabitHome> createState() => _HomeState();
}

class _HomeState extends State<HabitHome> {
  late final HabitStore _hs = context.read<HabitStore>();
  int sel = 0;

  @override
  void initState() {
    super.initState();
    _hs.addListener(_r);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final p = _plan;
      if (p != null) {
        if (widget.initial == 'urge') { hbPush(context, HbRoom(plan: p)); }
        else if (widget.initial == 'relapse') { hbPush(context, HbReturn(plan: p)); }
        else if (widget.initial == 'today') { hbCheckIn(context, p); }
      }
      final o = context.read<HabitStore>().openSession;
      if (o != null && widget.initial != 'urge' && o.timerEndAt != null && mounted) {
        final pl = context.read<HabitStore>().planById(o.planId);
        hbPush(context, HbRoom(plan: pl, resume: o));
      }
      _milestones();
    });
  }

  void _r() { if (mounted) setState(() {}); }
  @override
  void dispose() { _hs.removeListener(_r); super.dispose(); }

  Plan? get _plan { final a = context.read<HabitStore>().activePlans; if (a.isEmpty) return null; return a[sel.clamp(0, a.length - 1)]; }

  Future<void> _milestones() async {
    for (final (p, m) in context.read<HabitStore>().pendingNow.take(1)) {
      if (!mounted) return;
      final txt = switch (m) { 'urge' => 'عبرت أول لحظة إلحاح بنجاح. هذه بداية مهارة تتقوى بالتكرار.', 'report' => 'أول مراجعة أسبوعية. أنت تنظر إلى رحلتك بوعي.', 'apology' => 'أول عودة بعد تعثر. هذا من أصعب ما في الطريق.', _ => 'وصلت إلى ${m} يومًا من التقدم. استمر بهدوء.' };
      await showDialog(context: context, builder: (x) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(backgroundColor: Hb.surface, title: Text('محطة في الطريق', style: hbT(18, w: FontWeight.w800)), content: Text(txt, style: hbT(16, h: 1.8)), actions: [TextButton(onPressed: () => Navigator.pop(x), child: Text('تابع', style: hbT(15, w: FontWeight.w800, c: Hb.emerald)))])));
      await context.read<HabitStore>().ackMilestone(p.id, m);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plans = context.read<HabitStore>().activePlans;
    final p = _plan;
    return HbScaffold(
      title: 'رحلتي',
      actions: [
        IconButton(tooltip: 'الإنجازات', icon: const Icon(Icons.emoji_events_outlined), onPressed: () => hbPush(context, const HbAchievements())),
        IconButton(tooltip: 'الإعدادات', icon: const Icon(Icons.tune_rounded), onPressed: () => hbPush(context, const HbSettings())),
      ],
      body: p == null ? _noActive() : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 110), children: [
        if (plans.length > 1) SizedBox(height: 52, child: ListView(scrollDirection: Axis.horizontal, children: [for (var i = 0; i < plans.length; i++) Padding(padding: const EdgeInsets.only(left: 8), child: HbChoice(context.read<HabitStore>().nameOf(plans[i]), i == sel, () => setState(() => sel = i)))])),
        _hero(p),
        _segmentBanner(p),
        _today(p),
        _taskCard(p),
        _advanceCard(p),
        _weeklyCard(p),
        const HbHeader('أدواتك'),
        _grid(p),
        if (plans.length < 3) HbCard(onTap: () => hbPush(context, HbOnboarding(addMode: true, onDone: () => setState(() {}))), child: Row(children: [Icon(Icons.add_circle_outline_rounded, color: Hb.emerald), const SizedBox(width: 12), Expanded(child: Text('إضافة عادة جديدة', style: hbT(16, w: FontWeight.w700)))])),
        if (context.read<HabitStore>().graduatedPlans.isNotEmpty || context.read<HabitStore>().archivedPlans.isNotEmpty) ...[const HbHeader('رحلات سابقة'), for (final g in [...context.read<HabitStore>().graduatedPlans, ...context.read<HabitStore>().archivedPlans]) HbCard(onTap: () => hbPush(context, g.graduatedAt != null ? HbNewLife(plan: g) : HbDetail(plan: g)), child: Row(children: [Icon(g.graduatedAt != null ? Icons.workspace_premium_outlined : Icons.inventory_2_outlined, color: Hb.gold), const SizedBox(width: 12), Expanded(child: Text(context.read<HabitStore>().nameOf(g), style: hbT(16, w: FontWeight.w700))), Text(g.graduatedAt != null ? 'متخرّج' : 'مؤرشف', style: hbT(13, c: Hb.mu))]))],
      ]),
      bottom: p == null ? null : SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 12), child: HbButton('أحتاج إلى المقاومة الآن', icon: Icons.shield_outlined, onTap: () => hbPush(context, HbRoom(plan: p)), color: Hb.forest))),
    );
  }

  Widget _noActive() => ListView(padding: const EdgeInsets.all(20), children: [
        HbEmpty('لا توجد رحلة نشطة', 'ابدأ رحلة جديدة متى كنت مستعدًا. سجلّك السابق محفوظ.', action: 'ابدأ رحلة', onAction: () => hbPush(context, HbOnboarding(addMode: true, onDone: () => setState(() {})))),
        for (final g in [...context.read<HabitStore>().graduatedPlans, ...context.read<HabitStore>().archivedPlans]) HbCard(onTap: () => hbPush(context, g.graduatedAt != null ? HbNewLife(plan: g) : HbDetail(plan: g)), child: Text(context.read<HabitStore>().nameOf(g), style: hbT(16, w: FontWeight.w700))),
      ]);

  Widget _hero(Plan p) {
    final st = context.read<HabitStore>().streaks(p.id), h = context.read<HabitStore>().habitOf(p);
    final nm = nextMilestone(st.total);
    final prog = nm == null ? 1.0 : st.total / nm;
    return GestureDetector(
      onTap: () => hbPush(context, HbDetail(plan: p)),
      child: Semantics(
        label: 'لديك ${st.current} يومًا متواصلًا و${st.total} يومًا ناجحًا في المجموع. ${context.read<HabitStore>().nameOf(p)}، المرحلة ${p.stage}',
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8), height: 250,
          child: Stack(children: [
            Positioned.fill(child: CustomPaint(painter: RoadPainter((st.total / 90).clamp(.03, 1).toDouble(), p.stage, Hb.dk))),
            Positioned(right: 22, top: 20, left: 22, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.read<HabitStore>().nameOf(p), style: hbT(15, c: Hb.onForest.withValues(alpha: .85), w: FontWeight.w700)),
              const SizedBox(height: 2),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('${st.current}', style: hbT(58, w: FontWeight.w800, c: Hb.onForest, h: 1.1)), const SizedBox(width: 8), Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('يوم متواصل', style: hbT(16, c: Hb.onForest.withValues(alpha: .9))))]),
              Text('${st.total} يومًا ناجحًا في المجموع', style: hbT(14, c: Hb.onForest.withValues(alpha: .85))),
            ])),
            Positioned(right: 22, bottom: 16, left: 22, child: Row(children: [
              Expanded(child: Text('المرحلة ${p.stage}: ${h.stages[p.stage - 1].title}${nm != null ? ' · التالي ${nm} يومًا' : ''}', style: hbT(13.5, c: Hb.onForest, w: FontWeight.w700))),
              SizedBox(width: 70, child: Gauge(prog.toDouble(), color: Hb.amber, height: 6)),
            ])),
          ]),
        ),
      ),
    );
  }

  Widget _segmentBanner(Plan p) {
    final s = context.read<HabitStore>().segment();
    final (String, String)? t = switch (s) {
      UserSegment.newUser => ('بداية هادئة', 'ابدأ اليوم بخطوة واحدة: سجّل يومك في آخره، وجهّز خطة وقت الضعف.'),
      UserSegment.recentSlip => ('اليوم يوم جديد', 'التعثر جزء من الطريق، وتقدمك السابق محفوظ. خطوة صغيرة الآن تكفي.'),
      UserSegment.returning => ('أهلًا بعودتك', 'لا شيء ضاع. ابدأ بتسجيل يوم واحد فقط.'),
      UserSegment.repeatedUrges => ('اللحظات الصعبة كثرت', 'جرّب أن تراجع «افهم نفسك» وتجهّز خطة لموقفك الأصعب.'),
      _ => null,
    };
    if (t == null) return const SizedBox.shrink();
    return HbCard(color: Hb.warm, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t.$1, style: hbT(16, w: FontWeight.w800)), const SizedBox(height: 4), Text(t.$2, style: hbT(14.5, c: Hb.mu, h: 1.7))]));
  }

  Widget _today(Plan p) {
    final h = context.read<HabitStore>().habitOf(p), l = context.read<HabitStore>().today(p.id);
    return HbCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('يومك', style: hbT(17, w: FontWeight.w800)),
      const SizedBox(height: 4),
      if (h.family == HabitFamily.tongue) _tongueRow(p)
      else if (h.family == HabitFamily.heart) Text(l != null ? 'سجّلت يومك: ${l.status.label}' : 'سجّل يومك في ثلاث لمسات.', style: hbT(14.5, c: Hb.mu))
      else Text(l != null ? 'سجّلت يومك: ${l.status.label}' : 'كيف كان يومك؟ اختر واحدة.', style: hbT(14.5, c: Hb.mu)),
      const SizedBox(height: 10),
      HbButton(l == null ? 'سجّل يومي' : 'تعديل تسجيل اليوم', primary: l == null, onTap: () => hbCheckIn(context, p)),
    ]));
  }

  Widget _tongueRow(Plan p) {
    final s = context.read<HabitStore>().tongueOn(p.id, DateTime.now(), 'slip'), w = context.read<HabitStore>().tongueOn(p.id, DateTime.now(), 'win');
    return Text('اليوم: $w مرة قاومت · $s مرة زلّ اللسان', style: hbT(14.5, c: Hb.mu));
  }

  Widget _taskCard(Plan p) {
    final day = dayKey(DateTime.now());
    final task = context.read<HabitStore>().taskOn(p.id, day)?.$1 ?? context.read<HabitStore>().dailyTaskText(p);
    final done = context.read<HabitStore>().taskOn(p.id, day)?.$2 ?? false;
    return HbCard(onTap: () => context.read<HabitStore>().setTask(p.id, day, task, done: !done), child: Row(children: [
      AnimatedContainer(duration: Hb.d(200), width: 30, height: 30, decoration: BoxDecoration(shape: BoxShape.circle, color: done ? Hb.emerald : Colors.transparent, border: Border.all(color: Hb.emerald, width: 2)), child: done ? const Icon(Icons.check_rounded, size: 18, color: Colors.white) : null),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('مهمة اليوم', style: hbT(13, c: Hb.mu)), Text(task, style: hbT(15.5, w: FontWeight.w600, h: 1.6))])),
    ]));
  }

  Widget _advanceCard(Plan p) {
    if (!context.read<HabitStore>().canAdv(p)) return const SizedBox.shrink();
    final grad = p.stage == 3;
    return HbCard(color: Hb.mint, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(grad ? 'أتممت الرحلة' : 'أنت جاهز للمرحلة التالية', style: hbT(17, w: FontWeight.w800)),
      const SizedBox(height: 4),
      Text(grad ? 'مرّ على رحلتك تسعون يومًا بثبات. يمكنك الآن أن تحتفل بها وتنتقل إلى حياة جديدة.' : 'أتممت أيام هذه المرحلة بثبات كافٍ.', style: hbT(14.5, h: 1.7)),
      const SizedBox(height: 10),
      HbButton(grad ? 'أحتفل بإتمام الرحلة' : 'ابدأ المرحلة التالية', onTap: () async { if (grad) { await context.read<HabitStore>().graduate(p); if (mounted) hbPush(context, HbNewLife(plan: p)); } else { await context.read<HabitStore>().advance(p); } }),
    ]));
  }

  Widget _weeklyCard(Plan p) {
    if (DateTime.now().weekday < 5 && !context.read<HabitStore>().reports.any((r) => r.planId == p.id && r.readAt == null)) return const SizedBox.shrink();
    return HbCard(onTap: () => hbPush(context, HbWeekly(plan: p)), child: Row(children: [Icon(Icons.event_note_outlined, color: Hb.gold), const SizedBox(width: 12), Expanded(child: Text('أسبوع من رحلتك', style: hbT(16, w: FontWeight.w700))), Icon(Icons.chevron_left_rounded, color: Hb.mu)]));
  }

  Widget _grid(Plan p) {
    final items = <(String, IconData, VoidCallback)>[
      ('شجرة الرحلة', Icons.park_outlined, () => hbPush(context, const HbTree())),
      ('خريطة الانتصارات', Icons.calendar_month_outlined, () => hbPush(context, HbMap(plan: p))),
      ('تقدمي', Icons.insights_outlined, () => hbPush(context, HbStats(plan: p))),
      ('افهم نفسك', Icons.psychology_alt_outlined, () => hbPush(context, HbUnderstand(plan: p))),
      ('خطتي وقت الضعف', Icons.health_and_safety_outlined, () => hbPush(context, HbSafety(plan: p))),
      ('خططي للمواقف الصعبة', Icons.alt_route_rounded, () => hbPush(context, HbIfThen(plan: p))),
      ('مكتبة البدائل', Icons.swap_horiz_rounded, () => hbPush(context, HbAlts(plan: p))),
      ('حماية المحفزات', Icons.fact_check_outlined, () => hbPush(context, HbProtection(plan: p))),
      ('حديث مع نفسي', Icons.edit_note_rounded, () => hbPush(context, HbJournal(plan: p))),
      ('رسالة إلى نفسي', Icons.mail_outline_rounded, () => hbPush(context, HbLetter(plan: p))),
      ('تفاصيل العادة', Icons.menu_book_outlined, () => hbPush(context, HbDetail(plan: p))),
      ('مساعدة متخصصة', Icons.support_agent_outlined, () => hbPush(context, const HbHelp())),
    ];
    return GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 2.3, children: [
      for (final i in items) Material(color: Hb.surface, borderRadius: BorderRadius.circular(16), child: InkWell(borderRadius: BorderRadius.circular(16), onTap: () { Hb.tap(); i.$3(); }, child: Container(padding: const EdgeInsets.symmetric(horizontal: 12), decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: Hb.border)), child: Row(children: [Icon(i.$2, size: 22, color: Hb.emerald), const SizedBox(width: 10), Expanded(child: Text(i.$1, style: hbT(13.5, w: FontWeight.w700, h: 1.3), maxLines: 2, overflow: TextOverflow.ellipsis))])))),
    ]);
  }
}

// ---------------- التسجيل اليومي: ثلاث لمسات أو أقل ----------------
Future<void> hbCheckIn(BuildContext context, Plan p) async {
  final h = context.read<HabitStore>().habitOf(p);
  await hbSheet(context, (x) => StatefulBuilder(builder: (x, set) {
        final l = context.read<HabitStore>().today(p.id);
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${context.read<HabitStore>().nameOf(p)} · يومك', style: hbT(19, w: FontWeight.w800)),
          const SizedBox(height: 10),
          if (h.family == HabitFamily.tongue) ...[
            _counter(x, set, p, 'قاومت', 'win'), const SizedBox(height: 8), _counter(x, set, p, 'زلّ لساني', 'slip'),
            const SizedBox(height: 14),
            HbButton('ختام اليوم', onTap: () async { final s = context.read<HabitStore>().tongueOn(p.id, DateTime.now(), 'slip'); await context.read<HabitStore>().setDay(p.id, s == 0 ? DayStatus.clean : DayStatus.nearMiss); if (x.mounted) Navigator.pop(x); }),
          ] else ...[
            if (h.family == HabitFamily.heart) ...[
              Text('${context.read<HabitStore>().dailyTaskText(p)}', style: hbT(15, c: Hb.mu, h: 1.7)),
              const SizedBox(height: 10),
            ],
            for (final s in [DayStatus.clean, DayStatus.nearMiss, DayStatus.relapse, DayStatus.skipped])
              Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: HbChoice(s.label, l?.status == s, () async {
                final prev = context.read<HabitStore>().today(p.id);
                if (s == DayStatus.relapse) { Navigator.pop(x); hbPush(context, HbReturn(plan: p)); return; }
                await context.read<HabitStore>().setDay(p.id, s);
                if (!x.mounted) return;
                Navigator.pop(x);
                hbSnack(context, 'تم تسجيل يومك.', action: 'تراجع', onAction: () => context.read<HabitStore>().restoreDay(p.id, prev));
                if (s == DayStatus.nearMiss) _reasonAsk(context, p);
              }, icon: dayIcon(s.code))),
          ],
          const SizedBox(height: 6),
        ]);
      }));
}

Widget _counter(BuildContext x, void Function(void Function()) set, Plan p, String label, String kind) {
  final n = x.read<HabitStore>().tongueOn(p.id, DateTime.now(), kind);
  return HbCard(margin: EdgeInsets.zero, child: Row(children: [
    Expanded(child: Text(label, style: hbT(16, w: FontWeight.w700))),
    IconButton(tooltip: 'إنقاص', onPressed: n == 0 ? null : () async { await x.read<HabitStore>().removeTongue(p, kind); set(() {}); }, icon: const Icon(Icons.remove_circle_outline_rounded)),
    SizedBox(width: 34, child: Text('$n', style: hbT(20, w: FontWeight.w800), textAlign: TextAlign.center)),
    IconButton(tooltip: 'زيادة', onPressed: () async { await x.read<HabitStore>().addTongue(p, kind); set(() {}); }, icon: Icon(Icons.add_circle_rounded, color: Hb.emerald)),
  ]));
}

Future<void> _reasonAsk(BuildContext c, Plan p) async {
  const rs = ['الملل', 'الوحدة', 'الغضب', 'القلق', 'التعب', 'الهاتف', 'لا أعرف'];
  await hbSheet(c, (x) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('ما الذي كان وراء الإلحاح؟', style: hbT(18, w: FontWeight.w800)),
        const SizedBox(height: 4), Text('اختياري. يساعدك على فهم نفسك لاحقًا.', style: hbT(13, c: Hb.mu)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final r in rs) HbChoice(r, false, () async { await c.read<HabitStore>().setReason(p.id, r); if (r != 'لا أعرف') await c.read<HabitStore>().addTrigger(p, state: r); if (x.mounted) Navigator.pop(x); })]),
        const SizedBox(height: 10),
        HbButton('تخطي', primary: false, onTap: () => Navigator.pop(x)),
      ]));
}
