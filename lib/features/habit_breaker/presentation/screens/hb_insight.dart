import 'package:provider/provider.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/features/habit_breaker/data/habit_models.dart';
import 'package:azkar/features/habit_breaker/data/habit_notifier.dart';
import 'package:azkar/features/habit_breaker/data/habit_store.dart';
import 'package:azkar/features/habit_breaker/domain/habit_config.dart';
import 'package:azkar/features/habit_breaker/domain/habit_engine.dart';
import 'package:azkar/features/habit_breaker/presentation/ds/hb_ds.dart';
import 'package:azkar/features/habit_breaker/presentation/screens/hb_detail.dart' show fmtMin;

// ---------------- شجرة الرحلة ----------------
class HbTree extends StatelessWidget {
  const HbTree({super.key});
  @override
  Widget build(BuildContext context) {
    final ps = context.read<HabitStore>().plans.where((p) => p.archivedAt == null).toList();
    final pts = context.read<HabitStore>().growthAll(ps), st = treeStageFor(pts), nt = nextTreeThreshold(pts);
    return HbScaffold(title: 'شجرة الرحلة', body: ListView(padding: const EdgeInsets.all(18), children: [
      Semantics(label: 'شجرتك في مرحلة ${treeStageNames[st]}', child: Container(height: 260, decoration: BoxDecoration(color: Hb.mint, borderRadius: BorderRadius.circular(24)), child: AnimatedSwitcher(duration: Hb.d(700), child: CustomPaint(key: ValueKey(st), size: const Size(double.infinity, 260), painter: TreePainter(st))))),
      const SizedBox(height: 14),
      Text(treeStageNames[st], style: hbT(24, w: FontWeight.w800), textAlign: TextAlign.center),
      Text(nt == null ? 'بلغت أعلى مراحل النمو. وتبقى الشجرة تُثمر ما دمت تعتني بها.' : 'نقاط النمو: $pts · المرحلة التالية عند $nt', style: hbT(14.5, c: Hb.mu), textAlign: TextAlign.center),
      const SizedBox(height: 6),
      HbCard(color: Hb.warm, child: Text('شجرتك لا تموت ولا تذبل عند التعثر. تتوقف عن النمو فقط حتى تعود، وما نمَوته محفوظ.', style: hbT(14.5, h: 1.8))),
      const HbHeader('مراحل النمو'),
      for (var i = 0; i < treeStageNames.length; i++) HbCard(color: i <= st ? Hb.mint : Hb.surface, child: Row(children: [SizedBox(width: 44, height: 44, child: CustomPaint(painter: TreePainter(i))), const SizedBox(width: 12), Expanded(child: Text(treeStageNames[i], style: hbT(15.5, w: i <= st ? FontWeight.w800 : FontWeight.w500))), Text(i <= st ? 'تحققت' : '${treeThresholds[i]} نقطة', style: hbT(13, c: Hb.mu))])),
      const HbHeader('ما الذي ينمّي شجرتك؟'),
      for (final t in const ['يوم ناجح تسجله', 'لحظة مقاومة تؤكدها', 'بديل تنفذه', 'مهمة تنجزها', 'مراجعة أسبوعية', 'محفز تسجله لتفهم نفسك', 'إتمام مرحلة']) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(children: [Icon(Icons.eco_outlined, size: 18, color: Hb.emerald), const SizedBox(width: 10), Text(t, style: hbT(15))])),
    ]));
  }
}

// ---------------- خريطة الانتصارات ----------------
class HbMap extends StatefulWidget {
  final Plan plan;
  const HbMap({super.key, required this.plan});
  @override
  State<HbMap> createState() => _MapState();
}

class _MapState extends State<HbMap> {
  late DateTime month;
  late Plan cur;
  @override
  void initState() { super.initState(); month = DateTime(DateTime.now().year, DateTime.now().month); cur = widget.plan; }

  static const _mn = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
  static const _wd = ['س', 'ح', 'ن', 'ث', 'ر', 'خ', 'ج'];

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month, 1), n = DateTime(month.year, month.month + 1, 0).day, off = (first.weekday + 1) % 7;
    final plans = context.read<HabitStore>().plans;
    return HbScaffold(title: 'خريطة الانتصارات', body: ListView(padding: const EdgeInsets.all(16), children: [
      if (plans.length > 1) SizedBox(height: 52, child: ListView(scrollDirection: Axis.horizontal, children: [for (final x in plans) Padding(padding: const EdgeInsets.only(left: 8), child: HbChoice(context.read<HabitStore>().nameOf(x), x.id == cur.id, () => setState(() => cur = x)))])),
      Row(children: [IconButton(tooltip: 'الشهر السابق', icon: const Icon(Icons.chevron_right_rounded), onPressed: () => setState(() => month = DateTime(month.year, month.month - 1))), Expanded(child: Text('${_mn[month.month - 1]} ${month.year}', style: hbT(18, w: FontWeight.w800), textAlign: TextAlign.center)), IconButton(tooltip: 'الشهر التالي', icon: const Icon(Icons.chevron_left_rounded), onPressed: () => setState(() => month = DateTime(month.year, month.month + 1)))]),
      Row(children: [for (final d in _wd) Expanded(child: Center(child: Text(d, style: hbT(13, c: Hb.mu, w: FontWeight.w700))))]),
      const SizedBox(height: 6),
      GridView.count(crossAxisCount: 7, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 4, crossAxisSpacing: 4, children: [
        for (var i = 0; i < off; i++) const SizedBox.shrink(),
        for (var d = 1; d <= n; d++) _cell(DateTime(month.year, month.month, d)),
      ]),
      const SizedBox(height: 14),
      Wrap(spacing: 14, runSpacing: 6, children: [for (final c in const ['clean', 'near_miss', 'relapse', 'skipped']) Row(mainAxisSize: MainAxisSize.min, children: [Icon(dayIcon(c), size: 18, color: dayColor(c)), const SizedBox(width: 4), Text(DayStatusX.parse(c).label, style: hbT(13, c: Hb.mu))])]),
    ]));
  }

  Widget _cell(DateTime d) {
    final k = dayKey(d), l = context.read<HabitStore>().logOn(cur.id, k);
    final future = d.isAfter(DateTime.now());
    return Semantics(
      button: true, label: '${d.day} ${_mn[d.month - 1]}: ${l?.status.label ?? 'غير مسجل'}',
      child: InkWell(
        borderRadius: BorderRadius.circular(12), onTap: future ? null : () => _day(d, l),
        child: Container(
          decoration: BoxDecoration(color: l == null ? Hb.sand.withValues(alpha: .5) : Hb.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: dayKey(DateTime.now()) == k ? Hb.emerald : Hb.border, width: dayKey(DateTime.now()) == k ? 2 : 1)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text('${d.day}', style: hbT(12.5, c: future ? Hb.sage : Hb.tx, h: 1.1)), if (l != null) Icon(dayIcon(l.status.code), size: 17, color: dayColor(l.status.code))]),
        ),
      ),
    );
  }

  void _day(DateTime d, DailyLog? l) {
    final a = DateTime(d.year, d.month, d.day).millisecondsSinceEpoch, b = a + 86400000;
    final res = context.read<HabitStore>().sessions.where((s) => s.planId == cur.id && s.startedAt >= a && s.startedAt < b).toList();
    final rel = context.read<HabitStore>().relapses.where((r) => r.planId == cur.id && r.at >= a && r.at < b).toList();
    final alts = context.read<HabitStore>().altLogs.where((x) => x.planId == cur.id && x.day == dayKey(d)).length;
    final h = context.read<HabitStore>().habitOf(cur);
    hbSheet(context, (x) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${d.day} ${_mn[d.month - 1]} ${d.year}', style: hbT(19, w: FontWeight.w800)),
          const SizedBox(height: 8),
          Text('الحالة: ${l?.status.label ?? 'لم يُسجّل'}', style: hbT(16)),
          if (l?.reason != null) Text('ما وراء الإلحاح: ${l!.reason}', style: hbT(15, c: Hb.mu)),
          if (res.isNotEmpty) Text('لحظات مقاومة: ${res.length}', style: hbT(15, c: Hb.mu)),
          if (alts > 0) Text('بدائل نفّذتها: $alts', style: hbT(15, c: Hb.mu)),
          if (h.family == HabitFamily.tongue) Text('قاومت ${context.read<HabitStore>().tongueOn(cur.id, d, 'win')} · زلّ ${context.read<HabitStore>().tongueOn(cur.id, d, 'slip')}', style: hbT(15, c: Hb.mu)),
          if (rel.isNotEmpty) Text('تعثّر مسجل في هذا اليوم، وعدت إلى الطريق.', style: hbT(15, c: Hb.mu)),
          if (l?.note != null && l!.note!.isNotEmpty) Text('ملاحظة: ${l.note}', style: hbT(15, c: Hb.mu)),
          const SizedBox(height: 10),
        ]));
  }
}

// ---------------- تقدمي ----------------
class HbStats extends StatefulWidget {
  final Plan plan;
  const HbStats({super.key, required this.plan});
  @override
  State<HbStats> createState() => _StatsState();
}

class _StatsState extends State<HbStats> {
  int period = 30; // 0 = الكل
  Plan get p => widget.plan;
  @override
  Widget build(BuildContext context) {
    final h = context.read<HabitStore>().habitOf(p), now = DateTime.now();
    final from = period == 0 ? DateTime(2000) : DateTime(now.year, now.month, now.day).subtract(Duration(days: period - 1));
    final ls = context.read<HabitStore>().logsOf(p.id).where((l) => !parseDay(l.day).isBefore(from)).toList();
    int c(DayStatus s) => ls.where((l) => l.status == s).length;
    final rec = ls.where((l) => l.status != DayStatus.skipped).length;
    final fromMs = from.millisecondsSinceEpoch;
    final res = context.read<HabitStore>().sessions.where((s) => s.planId == p.id && s.confirmedWin && s.startedAt >= fromMs).length + context.read<HabitStore>().tongue.where((e) => e.$1 == p.id && e.$3 == 'win' && e.$2 >= fromMs).length;
    final urges = context.read<HabitStore>().sessions.where((s) => s.planId == p.id && s.startedAt >= fromMs).length;
    final alts = context.read<HabitStore>().altLogs.where((a) => a.planId == p.id && a.at >= fromMs).length;
    final st = context.read<HabitStore>().streaks(p.id), lv = context.read<HabitStore>().level, nl = nextLevel(context.read<HabitStore>().totalXp);
    final slips = context.read<HabitStore>().tongue.where((e) => e.$1 == p.id && e.$3 == 'slip' && e.$2 >= fromMs).length;
    final b = context.read<HabitStore>().baselines[p.id];
    Widget m(String l, String v) => Expanded(child: HbCard(margin: const EdgeInsets.all(4), child: Column(children: [Text(v, style: hbT(26, w: FontWeight.w800, c: Hb.emerald)), Text(l, style: hbT(12.5, c: Hb.mu), textAlign: TextAlign.center)])));
    return HbScaffold(title: 'تقدمي', body: ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [for (final (v, t) in const [(7, '7 أيام'), (30, '30 يومًا'), (90, '90 يومًا'), (0, 'الكل')]) Expanded(child: Padding(padding: const EdgeInsets.all(3), child: HbChoice(t, period == v, () => setState(() => period = v))))]),
      const SizedBox(height: 6),
      Row(children: [m('أيام ناجحة', '${c(DayStatus.clean)}'), m('قاومت الإلحاح', '${c(DayStatus.nearMiss)}')]),
      Row(children: [m('تعثّر', '${c(DayStatus.relapse)}'), m('أيام مسجلة', '$rec')]),
      Row(children: [m('لحظات مقاومة مؤكدة', '$res'), m('مرات استعنت بالغرفة', '$urges')]),
      Row(children: [m('بدائل نفّذتها', '$alts'), m('أطول تتابع', '${st.best}')]),
      if (rec < 3) HbCard(color: Hb.warm, child: Text('سجلاتك في هذه الفترة قليلة، لذلك لا نعرض نسبًا. كلما سجّلت أكثر صارت الصورة أدق.', style: hbT(14.5, h: 1.7)))
      else HbCard(child: Text('من ${rec} يومًا مسجلًا، ${c(DayStatus.clean) + c(DayStatus.nearMiss)} يومًا كان ناجحًا. الأيام غير المسجلة لا تُحسب عليك ولا لك.', style: hbT(14.5, h: 1.7))),
      if (h.family == HabitFamily.tongue) HbCard(child: Text('زلّات اللسان المسجلة: $slips · لحظات قاومت فيها: ${context.read<HabitStore>().tongue.where((e) => e.$1 == p.id && e.$3 == 'win' && e.$2 >= fromMs).length}', style: hbT(15, h: 1.7))),
      if (b != null && h.id == 'smoking') Builder(builder: (c0) { final r = smokingSavings(b, st.total); return HbCard(child: Text('تقدير تقريبي: تجنبت نحو ${r.avoided} سيجارة، ووفّرت نحو ${r.money.toStringAsFixed(0)} جنيهًا، بحسب ما أدخلته عن عادتك.', style: hbT(15, h: 1.7))); }),
      const HbHeader('مستواك'),
      HbCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${lv.name} · المستوى ${lv.no}', style: hbT(18, w: FontWeight.w800)), Text(lv.desc, style: hbT(14, c: Hb.mu)), const SizedBox(height: 8), Gauge(nl == null ? 1 : (context.read<HabitStore>().totalXp - lv.xp) / (nl.xp - lv.xp)), const SizedBox(height: 4), Text(nl == null ? 'أعلى مستوى' : '${context.read<HabitStore>().totalXp} نقطة · التالي «${nl.name}» عند ${nl.xp}', style: hbT(13, c: Hb.mu)), const SizedBox(height: 6), Text('النقاط تكافئ التزامك بالخطوات، ولا تُخصم عند التعثر، ولا تقيس قيمتك.', style: hbT(13, c: Hb.mu))])),
    ]));
  }
}

// ---------------- افهم نفسك ----------------
class HbUnderstand extends StatefulWidget {
  final Plan plan;
  const HbUnderstand({super.key, required this.plan});
  @override
  State<HbUnderstand> createState() => _UnderState();
}

class _UnderState extends State<HbUnderstand> {
  late final HabitStore _hs = context.read<HabitStore>();
  Plan get p => widget.plan;
  @override
  void initState() { super.initState(); _hs.addListener(_r); }
  void _r() { if (mounted) setState(() {}); }
  @override
  void dispose() { _hs.removeListener(_r); super.dispose(); }

  Widget _bars(List<int> v, List<String> lab) {
    final mx = v.fold(1, (a, b) => b > a ? b : a);
    return SizedBox(height: 90, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [for (var i = 0; i < v.length; i++) Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 1.5), child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [Container(height: 8 + 54.0 * v[i] / mx, decoration: BoxDecoration(color: v[i] == 0 ? Hb.sand : Hb.emerald.withValues(alpha: .35 + .65 * v[i] / mx), borderRadius: BorderRadius.circular(4))), const SizedBox(height: 2), Text(lab[i], style: hbT(9.5, c: Hb.mu, h: 1))])))]));
  }

  @override
  Widget build(BuildContext context) {
    final times = context.read<HabitStore>().urgeTimes(p.id), enough = times.length >= 5;
    final h = context.read<HabitStore>().habitOf(p);
    final rank = triggerRanking(context.read<HabitStore>().triggerLabels(p.id));
    final ev = context.read<HabitStore>().triggersOf(p.id);
    final sug = (!context.read<HabitStore>().smartDeclined(p.id)) ? proposeDangerWindow(ev, manual: context.read<HabitStore>().dangerOf(p.id), smart: context.read<HabitStore>().smartOf(p.id)) : null;
    final rates = context.read<HabitStore>().helpRate(p);
    return HbScaffold(title: 'افهم نفسك', body: ListView(padding: const EdgeInsets.all(16), children: [
      Text('هذه ملاحظات من سجلاتك أنت. تكرار الشيء مع الإلحاح لا يعني أنه السبب.', style: hbT(14.5, c: Hb.mu, h: 1.7)),
      const SizedBox(height: 8),
      HbButton('سجّل محفزًا الآن', icon: Icons.add_rounded, primary: false, onTap: _add),
      if (!enough) HbEmpty('نحتاج بيانات أكثر', 'سجّل ${5 - times.length} حالات أخرى من الإلحاح أو المحفزات لنعرض لك الأنماط. حاليًا ${times.length}.')
      else ...[
        const HbHeader('أي ساعات اليوم؟'),
        HbCard(child: _bars(hourHistogram(times), [for (var i = 0; i < 24; i++) i % 3 == 0 ? '$i' : ''])),
        const HbHeader('أي أيام الأسبوع؟'),
        HbCard(child: _bars(weekdayHistogram(times), const ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'])),
        if (rank.isNotEmpty) ...[const HbHeader('أكثر ما يتكرر'), for (final t in rank.take(5)) HbCard(child: Row(children: [Expanded(child: Text(t.label, style: hbT(16, w: FontWeight.w700))), Text('${t.count} مرة', style: hbT(14, c: Hb.mu))]))],
      ],
      if (rates.isNotEmpty) ...[const HbHeader('أي بديل ساعدك؟'), for (final e in rates.entries) HbCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(h.replacements[e.key].action, style: hbT(15, h: 1.6)), const SizedBox(height: 6), Gauge(e.value), Text('ساعدك في ${(e.value * 100).round()}% من المرات التي قيّمته فيها', style: hbT(12.5, c: Hb.mu))]))],
      if (sug != null) HbCard(color: Hb.mint, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('اقتراح تذكير', style: hbT(17, w: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('تكرر الإلحاح ${sug.count} مرات يوم ${weekdayAr[sug.weekday]} بين ${fmtMin(sug.startMinute)} و${fmtMin(sug.endMinute)}. هل تريد تنبيهًا هادئًا قبله؟ قد لا يكون هذا الوقت هو السبب.', style: hbT(14.5, h: 1.7)),
        const SizedBox(height: 8),
        Row(children: [Expanded(child: HbButton('نعم', onTap: () async { await context.read<HabitStore>().acceptSmart(p.id, sug); context.read<HabitNotifier>().reschedule(); })), const SizedBox(width: 8), Expanded(child: HbButton('لا الآن', primary: false, onTap: () => context.read<HabitStore>().declineSmart(p.id)))]),
      ])),
      for (final w in context.read<HabitStore>().smartOf(p.id)) HbCard(child: Row(children: [Expanded(child: Text('تنبيه يوم ${weekdayAr[w.weekday]} ${fmtMin(w.startMinute)}', style: hbT(15))), IconButton(tooltip: 'حذف', icon: Icon(Icons.delete_outline_rounded, color: Hb.mu), onPressed: () async { await context.read<HabitStore>().removeSmart(w.id); context.read<HabitNotifier>().reschedule(); })])),
    ]));
  }

  Future<void> _add() async {
    String? place, state; int sev = 1;
    await hbSheet(context, (x) => StatefulBuilder(builder: (x, set) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('ما الذي حدث الآن؟', style: hbT(18, w: FontWeight.w800)),
          const HbHeader('أين أنت؟'),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final t in const ['البيت', 'العمل', 'الطريق', 'مجلس أصحاب', 'السرير', 'الهاتف']) HbChoice(t, place == t, () => set(() => place = t))]),
          const HbHeader('وكيف تشعر؟'),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final t in const ['الملل', 'الوحدة', 'الغضب', 'القلق', 'التعب', 'الفراغ']) HbChoice(t, state == t, () => set(() => state = t))]),
          const HbHeader('شدّة الإلحاح'),
          Row(children: [for (final i in [1, 2, 3]) Expanded(child: Padding(padding: const EdgeInsets.all(3), child: HbChoice(const ['خفيف', 'متوسط', 'قوي'][i - 1], sev == i, () => set(() => sev = i))))]),
          const SizedBox(height: 12),
          HbButton('حفظ', onTap: () async { await context.read<HabitStore>().addTrigger(p, place: place, state: state, severity: sev); if (x.mounted) Navigator.pop(x); }),
        ])));
  }
}

// ---------------- أسبوع من رحلتك ----------------
class HbWeekly extends StatelessWidget {
  final Plan plan;
  const HbWeekly({super.key, required this.plan});
  @override
  Widget build(BuildContext context) {
    final r = context.read<HabitStore>().reportFor(plan), d = r.payload;
    final rec = d['recorded'] as int;
    final wins = d['wins'] as int, wp = d['wins_prev'] as int;
    final lines = <String>[
      'أيام ناجحة: ${d['clean']} · قاومت فيها الإلحاح: ${d['near_miss']} · تعثّر: ${d['relapse']}',
      if (rec < 3) 'سجلاتك هذا الأسبوع قليلة، فالصورة تقريبية.',
      if (wins > 0 || wp > 0) 'لحظات المقاومة المؤكدة: $wins ${wins > wp ? '(أكثر من الأسبوع الماضي)' : wins < wp ? '(أقل من الأسبوع الماضي)' : '(مثل الأسبوع الماضي)'}',
      if (d['top_trigger'] != null) 'أكثر ما تكرر معك: ${d['top_trigger']}',
      if ((d['best'] as String).isNotEmpty) 'أكثر بديل استخدمته: ${d['best']}',
      if ((d['tongue'] as int) > 0 || (d['tongue_prev'] as int) > 0) 'زلّات اللسان: ${d['tongue']} (الأسبوع الماضي ${d['tongue_prev']})',
    ];
    return HbScaffold(title: 'أسبوع من رحلتك', body: ListView(padding: const EdgeInsets.all(18), children: [
      if (d['hard'] == true) HbCard(color: Hb.warm, child: Text('كان أسبوعًا ثقيلًا. الأهم أنك هنا تنظر إليه بصدق. اختر خطوة صغيرة واحدة للأسبوع القادم.', style: hbT(15.5, h: 1.8)))
      else HbCard(color: Hb.mint, child: Text('أسبوع آخر في طريقك. تأمّل ما نجح فيه لتكرره.', style: hbT(15.5, h: 1.8))),
      for (final l in lines) HbCard(child: Text(l, style: hbT(15.5, h: 1.7))),
      HbHeader('مهمة الأسبوع القادم', sub: 'اختر هذه أو أخف منها'),
      HbCard(child: Text(d['mission'] as String, style: hbT(16, w: FontWeight.w700, h: 1.7))),
      const SizedBox(height: 8),
      HbButton(r.readAt == null ? 'أتممت المراجعة' : 'تمت مراجعة هذا الأسبوع', onTap: r.readAt != null ? null : () async { await context.read<HabitStore>().markReportRead(r); if (context.mounted) { hbSnack(context, 'أحسنت. المراجعة عادة تبني الوعي.'); Navigator.pop(context); } }),
    ]));
  }
}
