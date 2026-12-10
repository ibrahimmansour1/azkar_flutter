import 'package:azkar/core/platform/platform_features.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/features/habit_breaker/data/habit_models.dart';
import 'package:azkar/features/habit_breaker/data/habit_store.dart';
import 'package:azkar/features/habit_breaker/presentation/ds/hb_ds.dart';
import 'package:azkar/features/habit_breaker/presentation/screens/hb_more.dart';

const _reasons = ['الملل', 'الوحدة', 'الغضب', 'القلق', 'التعب', 'الفراغ', 'الهاتف', 'موقف اجتماعي', 'شخص معين', 'لا أعرف'];

/// غرفة المقاومة: توقف ← سبب ← بدائل ← ذكر ← مؤقت ← نتيجة. الجلسة تُحفظ في القاعدة وتستمر بعد إغلاق التطبيق.
class HbRoom extends StatefulWidget {
  final Plan plan;
  final ResistanceSession? resume;
  const HbRoom({super.key, required this.plan, this.resume});
  @override
  State<HbRoom> createState() => _RoomState();
}

class _RoomState extends State<HbRoom> with SingleTickerProviderStateMixin {
  late ResistanceSession s;
  int step = 0, stopLeft = 60, extended = 0;
  String? reason;
  int? altIdx;
  Timer? _t;
  late AnimationController _wave;
  bool loading = true;
  bool asked = false;

  Plan get p => widget.plan;
  Habit get h => context.read<HabitStore>().habitOf(p);

  @override
  void initState() {
    super.initState();
    _wave = AnimationController(vsync: this, duration: const Duration(seconds: 4));
    if (!context.read<HabitStore>().reduceMotion) _wave.repeat();
    _init();
  }

  Future<void> _init() async {
    s = widget.resume ?? await context.read<HabitStore>().startSession(p);
    reason = s.reason;
    if (s.altKey != null) altIdx = int.tryParse(s.altKey!.split('#').last);
    if (s.timerEndAt != null) { step = s.timerEndAt! > DateTime.now().millisecondsSinceEpoch ? 4 : 5; }
    else if (s.reason != null) { step = 2; }
    loading = false;
    _tick();
    if (mounted) setState(() {});
  }

  void _tick() {
    _t?.cancel();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (step == 0 && stopLeft > 0) { setState(() => stopLeft--); }
      if (step == 4 && s.timerEndAt != null && DateTime.now().millisecondsSinceEpoch >= s.timerEndAt!) { Hb.soft(); setState(() => step = 5); }
      else if (step == 4) { setState(() {}); }
    });
  }

  @override
  void dispose() { _t?.cancel(); _wave.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    if (loading) return HbScaffold(title: '', bg: Hb.room, body: Center(child: CircularProgressIndicator(color: Hb.amber)));
    final w = switch (step) { 0 => _stop(), 1 => _why(), 2 => _alts(), 3 => _dhikr(), 4 => _timer(), _ => _outcome() };
    return Theme(
      data: Theme.of(context).copyWith(brightness: Brightness.dark),
      child: HbScaffold(title: 'غرفة المقاومة', bg: Hb.room, actions: [IconButton(tooltip: 'إغلاق مع حفظ الجلسة', icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context))], body: AnimatedSwitcher(duration: Hb.d(300), child: KeyedSubtree(key: ValueKey(step), child: w))),
    );
  }

  Color get _fg => const Color(0xFFF2EFE6);
  TextStyle _t1(double sz, {FontWeight w = FontWeight.w500, Color? c}) => hbT(sz, w: w, c: c ?? _fg, h: 1.7);

  Widget _frame(Widget top, Widget bottom) => Padding(padding: const EdgeInsets.all(22), child: Column(children: [Expanded(child: SingleChildScrollView(child: top)), bottom]));

  Widget _stop() => _frame(
        Column(children: [
          const SizedBox(height: 18),
          Text('توقف لحظة', style: _t1(28, w: FontWeight.w800)),
          const SizedBox(height: 8),
          Text('هذه رغبة، وليست أمرًا. تنفّس ببطء، وانظر إليها دون أن تتبعها.', style: _t1(16, c: const Color(0xFFA9BDB1)), textAlign: TextAlign.center),
          const SizedBox(height: 28),
          AnimatedBuilder(animation: _wave, builder: (c, _) => SizedBox(width: 180, height: 180, child: CustomPaint(painter: WavePainter(((60 - stopLeft) / 60), _wave.value * 6.28, Hb.amber), child: Center(child: Text('$stopLeft', style: _t1(44, w: FontWeight.w800)))))),
          const SizedBox(height: 14),
          Text('شهيق أربع ثوانٍ، وزفير ست ثوانٍ.', style: _t1(14, c: const Color(0xFFA9BDB1))),
        ]),
        Row(children: [Expanded(child: HbButton('تخطي', primary: false, onTap: () => setState(() => step = 1))), const SizedBox(width: 10), Expanded(flex: 2, child: HbButton('أكملت', color: Hb.gold, onTap: stopLeft > 0 ? null : () => setState(() => step = 1)))]),
      );

  Widget _why() => _frame(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('ما الذي يحدث الآن؟', style: _t1(24, w: FontWeight.w800)),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final r in _reasons) HbChoice(r, reason == r, () async { setState(() => reason = r); if (r != 'لا أعرف') await context.read<HabitStore>().addTrigger(p, state: r); await context.read<HabitStore>().updateSession(s, reason: r); })]),
        ]),
        Row(children: [Expanded(child: HbButton('تخطي', primary: false, onTap: () => setState(() => step = 2))), const SizedBox(width: 10), Expanded(flex: 2, child: HbButton('التالي', color: Hb.gold, onTap: () => setState(() => step = 2)))]),
      );

  Widget _alts() {
    final order = context.read<HabitStore>().ranked(p, reason: reason).take(3).toList();
    final sp = context.read<HabitStore>().safety[p.id];
    return _frame(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('اختر شيئًا تفعله الآن', style: _t1(24, w: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('أسباب تركك: ${sp?.reasons.isNotEmpty == true ? sp!.reasons.join('، ') : 'اكتبها في «خطتي وقت الضعف»'}', style: _t1(14, c: const Color(0xFFA9BDB1))),
          const SizedBox(height: 12),
          for (final i in order)
            HbCard(color: altIdx == i ? Hb.mint : const Color(0xFF1D3128), onTap: () async { setState(() => altIdx = i); await context.read<HabitStore>().updateSession(s, altKey: context.read<HabitStore>().altKeyFor(h.id, i)); }, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(h.replacements[i].action, style: hbT(16, w: FontWeight.w700, c: altIdx == i ? const Color(0xFF26352E) : _fg, h: 1.6)), Text('${h.replacements[i].minutes} دقائق تقريبًا', style: hbT(13, c: altIdx == i ? const Color(0xFF5A6A61) : const Color(0xFFA9BDB1)))])),
          for (final x in context.read<HabitStore>().ifThen.where((e) => e.planId == p.id).take(2)) HbCard(color: const Color(0xFF223A2F), child: Text('إذا ${x.situation}، فسوف ${x.response}', style: _t1(14.5))),
        ]),
        Row(children: [Expanded(child: HbButton('تخطي', primary: false, onTap: () => setState(() => step = 3))), const SizedBox(width: 10), Expanded(flex: 2, child: HbButton('التالي', color: Hb.gold, onTap: () => setState(() => step = 3)))]),
      );
  }

  Widget _dhikr() {
    final sp = context.read<HabitStore>().safety[p.id];
    final d = h.adhkar.isEmpty ? null : h.adhkar.firstWhere((x) => x.id == sp?.dhikrId, orElse: () => h.adhkar.first);
    return _frame(
        Column(children: [
          Text('اذكر الله', style: _t1(24, w: FontWeight.w800)),
          const SizedBox(height: 16),
          if (d == null) Text('تنفّس واحمد الله على أنك توقفت.', style: _t1(17)) else ...[
            HbCard(color: const Color(0xFF1D3128), child: Column(children: [Text(d.text, style: hbT(18, c: _fg, h: 2), textAlign: TextAlign.center), if (d.source.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(d.source, style: hbT(13, c: const Color(0xFFA9BDB1)), textAlign: TextAlign.center))])),
            const SizedBox(height: 12),
            StatefulBuilder(builder: (c, set) { final n = context.read<HabitStore>().dhikrCount(p.id, d.id, dayKey(DateTime.now())); return HbButton('$n من ${d.target}', icon: Icons.touch_app_outlined, color: Hb.gold, onTap: () async { await context.read<HabitStore>().tapDhikr(p.id, d); set(() {}); }); }),
          ],
        ]),
        HbButton('بدء مؤقت الإلحاح', color: Hb.gold, onTap: () => setState(() => step = 4)),
      );
  }

  Widget _timer() {
    final end = s.timerEndAt;
    if (end == null) {
      return _frame(Column(children: [
        Text('كم تحتاج لتعبر هذه اللحظة؟', style: _t1(24, w: FontWeight.w800), textAlign: TextAlign.center),
        const SizedBox(height: 8), Text('الإلحاح يعلو ثم يهدأ. نبقى معك حتى يهدأ.', style: _t1(15, c: const Color(0xFFA9BDB1)), textAlign: TextAlign.center),
        const SizedBox(height: 18),
        for (final m in [5, 10, 15]) Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: HbButton('$m دقائق', color: Hb.gold, onTap: () async { await context.read<HabitStore>().updateSession(s, timerEnd: DateTime.now().add(Duration(minutes: m)).millisecondsSinceEpoch); setState(() {}); })),
      ]), const SizedBox.shrink());
    }
    final left = (end - DateTime.now().millisecondsSinceEpoch).clamp(0, 1 << 40) ~/ 1000;
    final total = ((end - s.startedAt) ~/ 1000).clamp(1, 1 << 30);
    final sp = context.read<HabitStore>().safety[p.id];
    return _frame(Column(children: [
      const SizedBox(height: 10),
      AnimatedBuilder(animation: _wave, builder: (c, _) => Semantics(label: 'متبقٍ ${left ~/ 60} دقيقة و${left % 60} ثانية', child: SizedBox(width: 210, height: 210, child: CustomPaint(painter: WavePainter(1 - left / (total < left ? left : total), _wave.value * 6.28, Hb.amber), child: Center(child: Text('${(left ~/ 60).toString().padLeft(2, '0')}:${(left % 60).toString().padLeft(2, '0')}', style: _t1(40, w: FontWeight.w800))))))),
      const SizedBox(height: 16),
      Text('اثبت. الموجة ترتفع ثم تهدأ.', style: _t1(17), textAlign: TextAlign.center),
      if (sp != null && sp.reasons.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text('تذكّر: ${sp.reasons.first}', style: _t1(15, c: Hb.amber), textAlign: TextAlign.center)),
      if (sp != null && sp.trustedPhone.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: HbButton('اتصل بـ ${sp.trustedName.isEmpty ? 'شخص أثق به' : sp.trustedName}', primary: false, icon: Icons.call_outlined, color: Hb.amber, onTap: () => context.read<PlatformFeatures>().dial(sp.trustedPhone))),
    ]), HbButton('انتهى الإلحاح أو أريد التسجيل', primary: false, color: Hb.amber, onTap: () => setState(() => step = 5)));
  }

  Widget _outcome() {
    return _frame(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('كيف حال الإلحاح الآن؟', style: _t1(24, w: FontWeight.w800)),
          const SizedBox(height: 4), Text('نسجّل ما تقوله أنت فقط.', style: _t1(14, c: const Color(0xFFA9BDB1))),
          const SizedBox(height: 14),
          for (final o in const [('gone', 'اختفت', Icons.wb_sunny_outlined), ('weaker', 'أصبحت أضعف', Icons.trending_down_rounded), ('still', 'ما زالت موجودة', Icons.hourglass_bottom_rounded), ('slip', 'تعثّرت', Icons.change_history_rounded)])
            Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: HbButton(o.$2, icon: o.$3, primary: o.$1 != 'slip', color: Hb.gold, onTap: () => _pick(o.$1))),
        ]),
        const SizedBox.shrink(),
      );
  }

  Future<void> _pick(String o) async {
    if (o == 'still') {
      extended++;
      await context.read<HabitStore>().updateSession(s, timerEnd: DateTime.now().add(const Duration(minutes: 5)).millisecondsSinceEpoch);
      if (mounted) { setState(() => step = 4); hbSnack(context, 'نمدّد خمس دقائق أخرى. أنت لست وحدك في هذه اللحظة.'); }
      return;
    }
    await context.read<HabitStore>().finishSession(s, o);
    if (!mounted) return;
    if (o == 'slip') { Navigator.pop(context); Navigator.of(context).push(MaterialPageRoute(builder: (_) => HbReturn(plan: p))); return; }
    if (s.altKey != null && !asked) {
      asked = true;
      final id = 'alt:${p.id}:${dayKey(DateTime.now())}:${s.altKey}';
      final yes = await hbConfirm(context, 'هل ساعدك هذا البديل؟', 'ستساعدنا إجابتك على اقتراح الأنسب لك لاحقًا.', yes: 'نعم', no: 'لا');
      await context.read<HabitStore>().rateAlt(id, yes);
    }
    if (mounted) { hbSnack(context, 'عبرت اللحظة. هذا انتصار حقيقي.'); Navigator.pop(context); }
  }
}

// ---------------- خطتي وقت الضعف ----------------
class HbSafety extends StatefulWidget {
  final Plan plan;
  const HbSafety({super.key, required this.plan});
  @override
  State<HbSafety> createState() => _SafetyState();
}

class _SafetyState extends State<HbSafety> {
  late List<String> reasons, alts;
  late TextEditingController trig, place, name, phone, phrase, newR;
  String dhikr = '';
  Plan get p => widget.plan;

  @override
  void initState() {
    super.initState();
    final s = context.read<HabitStore>().safety[p.id];
    reasons = [...?s?.reasons]; alts = [...?s?.alts]; dhikr = s?.dhikrId ?? '';
    trig = TextEditingController(text: s?.trigger ?? ''); place = TextEditingController(text: s?.safePlace ?? ''); name = TextEditingController(text: s?.trustedName ?? '');
    phone = TextEditingController(text: s?.trustedPhone ?? ''); phrase = TextEditingController(text: s?.phrase ?? ''); newR = TextEditingController();
  }

  Widget _f(String l, TextEditingController c, {TextInputType? k}) => Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: TextField(controller: c, keyboardType: k, decoration: InputDecoration(labelText: l, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)))));

  @override
  Widget build(BuildContext context) {
    final h = context.read<HabitStore>().habitOf(p);
    return HbScaffold(title: 'خطتي وقت الضعف', body: ListView(padding: const EdgeInsets.all(18), children: [
      Text('جهّزها الآن وأنت هادئ، لتجدها عند الحاجة.', style: hbT(15, c: Hb.mu)),
      const HbHeader('أسباب تركي لها'),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final r in reasons) InputChip(label: Text(r), onDeleted: () => setState(() => reasons.remove(r)))]),
      Row(children: [Expanded(child: _f('سبب جديد', newR)), IconButton(tooltip: 'إضافة', icon: Icon(Icons.add_circle_rounded, color: Hb.emerald), onPressed: () { final t = newR.text.trim(); if (t.isNotEmpty) setState(() { reasons.add(t); newR.clear(); }); })]),
      const HbHeader('بدائلي المفضلة'),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final r in h.replacements.take(8)) HbChoice(r.action, alts.contains(r.action), () => setState(() => alts.contains(r.action) ? alts.remove(r.action) : alts.add(r.action)))]),
      const HbHeader('تفاصيل'),
      _f('أكثر ما يحفزني', trig), _f('مكان آمن ألجأ إليه', place), _f('شخص أثق به (الاسم)', name), _f('رقم الشخص', phone, k: TextInputType.phone), _f('جملة تقوّيني', phrase),
      if (h.adhkar.isNotEmpty) ...[const HbHeader('ذكر أبدأ به'), Wrap(spacing: 8, runSpacing: 8, children: [for (final d in h.adhkar) HbChoice(d.text.length > 40 ? '${d.text.substring(0, 40)}…' : d.text, dhikr == d.id, () => setState(() => dhikr = d.id))])],
      const SizedBox(height: 16),
      HbButton('حفظ الخطة', onTap: () async { await context.read<HabitStore>().saveSafety(SafetyPlan(planId: p.id, reasons: reasons, alts: alts, trigger: trig.text.trim(), safePlace: place.text.trim(), trustedName: name.text.trim(), trustedPhone: phone.text.trim(), phrase: phrase.text.trim(), dhikrId: dhikr)); if (context.mounted) { hbSnack(context, 'تم حفظ خطتك.'); Navigator.pop(context); } }),
    ]));
  }
}

// ---------------- العودة إلى الطريق ----------------
class HbReturn extends StatefulWidget {
  final Plan plan;
  const HbReturn({super.key, required this.plan});
  @override
  State<HbReturn> createState() => _ReturnState();
}

class _ReturnState extends State<HbReturn> {
  int step = 0;
  String? trig, feel;
  String? note;
  final done = <int>{};
  Plan get p => widget.plan;

  @override
  Widget build(BuildContext context) {
    final h = context.read<HabitStore>().habitOf(p), sc = h.relapseScript;
    return HbScaffold(title: 'العودة إلى الطريق', bg: Hb.warm, body: AnimatedSwitcher(duration: Hb.d(300), child: KeyedSubtree(key: ValueKey(step), child: switch (step) {
      0 => ListView(padding: const EdgeInsets.all(22), children: [
            const SizedBox(height: 10),
            Text(sc.opening, style: hbT(19, w: FontWeight.w700, h: 1.9)),
            const SizedBox(height: 14),
            HbCard(color: Hb.mint, child: Text('تقدمك السابق محفوظ: ${context.read<HabitStore>().streaks(p.id).total} يومًا ناجحًا، وإنجازاتك كلها باقية.', style: hbT(15, h: 1.8))),
            const HbHeader('ما الذي كان وراء ذلك؟ (اختياري)'),
            Wrap(spacing: 8, runSpacing: 8, children: [for (final r in _reasons) HbChoice(r, trig == r, () => setState(() => trig = r))]),
            const HbHeader('كيف كنت تشعر قبلها؟ (اختياري)'),
            Wrap(spacing: 8, runSpacing: 8, children: [for (final r in const ['متعب', 'غاضب', 'وحيد', 'قلق', 'مرتاح أكثر من اللازم', 'لا أعرف']) HbChoice(r, feel == r, () => setState(() => feel = r))]),
            const SizedBox(height: 18),
            HbButton('سجّل وأعد إلى الطريق', onTap: () async { final m = await context.read<HabitStore>().recordRelapse(p, trigger: trig, feeling: feel); if (trig != null && trig != 'لا أعرف') await context.read<HabitStore>().addTrigger(p, state: trig); note = m; setState(() => step = 1); }),
            const SizedBox(height: 8),
            HbButton('لم يحدث. أعود للخلف', primary: false, onTap: () => Navigator.pop(context)),
          ]),
      _ => ListView(padding: const EdgeInsets.all(22), children: [
            if (note != null) HbCard(color: Hb.surface, child: Text(note!, style: hbT(15, h: 1.8))),
            Text('خطتك للأربع والعشرين ساعة القادمة', style: hbT(20, w: FontWeight.w800)),
            const SizedBox(height: 8),
            for (final (i, t) in sc.next24h.indexed) CheckboxListTile(value: done.contains(i), onChanged: (v) => setState(() => v == true ? done.add(i) : done.remove(i)), controlAffinity: ListTileControlAffinity.leading, contentPadding: EdgeInsets.zero, activeColor: Hb.emerald, title: Text(t, style: hbT(15.5, h: 1.7))),
            const SizedBox(height: 10),
            if (sc.questions.isNotEmpty) HbCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('أسئلة تساعدك على الفهم', style: hbT(16, w: FontWeight.w800)), const SizedBox(height: 6), for (final q in sc.questions) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text('• $q', style: hbT(14.5, c: Hb.mu, h: 1.7)))])),
            HbCard(color: Hb.mint, child: Text(sc.closing, style: hbT(16, h: 1.9))),
            if (h.isAddiction) HbButton('مساعدة متخصصة', primary: false, icon: Icons.support_agent_outlined, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HbHelp()))),
            const SizedBox(height: 8),
            HbButton('العودة إلى الطريق', onTap: () async { if (done.length >= 2) await context.read<HabitStore>().completeReturnPlan(p); await context.read<HabitStore>().markMilestone(p.id, 'apology', pending: true); if (context.mounted) Navigator.pop(context); }),
          ]),
    })));
  }
}
