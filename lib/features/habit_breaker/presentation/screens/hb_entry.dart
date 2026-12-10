import 'package:azkar/core/ui/ui.dart';
import 'package:azkar/core/platform/platform_features.dart';
import 'package:provider/provider.dart';
import 'package:flutter/material.dart' hide Text, Baseline;
import 'package:local_auth/local_auth.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/features/habit_breaker/data/habit_models.dart';
import 'package:azkar/features/habit_breaker/data/habit_notifier.dart';
import 'package:azkar/features/habit_breaker/data/habit_store.dart';
import 'package:azkar/features/habit_breaker/presentation/ds/hb_ds.dart';
import 'package:azkar/features/habit_breaker/presentation/screens/hb_home.dart';

/// نقطة دخول القسم. تقرر: تحميل ← قفل ← تمهيد ← الرئيسية. initial: today | urge | relapse (من الإشعارات).
class HabitBreakerEntry extends StatefulWidget {
  final String initial;
  const HabitBreakerEntry({super.key, this.initial = ''});
  @override
  State<HabitBreakerEntry> createState() => _EntryState();
}

class _EntryState extends State<HabitBreakerEntry> with WidgetsBindingObserver {
  late final HabitStore _hs = context.read<HabitStore>();
  bool _ready = false, _err = false;

  late final PlatformFeatures _native;
  @override
  void initState() {
    super.initState();
    _native = context.read<PlatformFeatures>();
    WidgetsBinding.instance.addObserver(this);
    _hs.addListener(_r);
    _boot();
  }

  Future<void> _boot() async {
    try {
      await context.read<HabitStore>().load();
      if (context.read<HabitStore>().flag('secure_screen', true)) { try { await _native.secure(true); } catch (_) {} }
      context.read<HabitNotifier>().reschedule();
      if (mounted) setState(() => _ready = true);
    } catch (_) { if (mounted) setState(() => _err = true); }
  }

  void _r() { if (mounted) setState(() {}); }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) context.read<HabitStore>().onBackground();
    if (s == AppLifecycleState.resumed) context.read<HabitStore>().onForeground();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hs.removeListener(_r);
    try { _native.secure(false); } catch (_) {}
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Hb.dk = context.darkUi;
    Hb.reduceMotion = _hs.reduceMotion;
    Hb.haptics = _hs.haptics;
    if (_err) return HbScaffold(title: 'رحلتي', body: HbEmpty('تعذّر فتح القسم', 'حدث خطأ أثناء قراءة بياناتك المحلية. أغلق القسم وافتحه مرة أخرى.', action: 'حاول مرة أخرى', onAction: () { setState(() => _err = false); _boot(); }));
    if (!_ready) return HbScaffold(title: 'رحلتي', body: Center(child: CircularProgressIndicator(color: Hb.emerald)));
    if (context.read<HabitStore>().lockEnabled && !context.read<HabitStore>().unlocked) return const HbLockScreen();
    if (!context.read<HabitStore>().onboarded || context.read<HabitStore>().plans.isEmpty && !context.read<HabitStore>().flag('skip_onboarding')) return HbOnboarding(onDone: () => setState(() {}));
    return HabitHome(initial: widget.initial);
  }
}

// ---------------- القفل ----------------
class HbLockScreen extends StatefulWidget {
  const HbLockScreen({super.key});
  @override
  State<HbLockScreen> createState() => _LockState();
}

class _LockState extends State<HbLockScreen> {
  String pin = '';
  bool bad = false;
  @override
  void initState() { super.initState(); if (context.read<HabitStore>().biometricOn) WidgetsBinding.instance.addPostFrameCallback((_) => _bio()); }

  Future<void> _bio() async {
    try {
      final la = LocalAuthentication();
      if (!await la.isDeviceSupported()) return;
      if (await la.authenticate(localizedReason: 'افتح قسمك الخاص', options: const AuthenticationOptions(stickyAuth: true))) context.read<HabitStore>().markUnlocked();
    } catch (_) {}
  }

  Future<void> _tap(String d) async {
    if (pin.length >= 6) return;
    setState(() { pin += d; bad = false; });
    if (pin.length >= 4 && await context.read<HabitStore>().checkPin(pin)) return;
    if (pin.length == 6) setState(() { bad = true; pin = ''; });
  }

  Future<void> _forgot() async {
    final ok = await hbConfirm(context, 'نسيت الرقم؟', 'لا يمكن استرجاع الرقم. إعادة التعيين تمسح كل بيانات هذا القسم من الجهاز، وهذا لا يمكن التراجع عنه.', yes: 'متابعة');
    if (!ok || !mounted) return;
    final c = TextEditingController();
    final t = await showDialog<bool>(context: context, builder: (x) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(backgroundColor: Hb.surface, title: Text('اكتب «حذف» للتأكيد', style: hbT(17, w: FontWeight.w800)), content: TextField(controller: c), actions: [TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('إلغاء')), TextButton(onPressed: () => Navigator.pop(x, c.text.trim() == 'حذف'), child: const Text('مسح'))])));
    if (t == true) await context.read<HabitStore>().wipe();
  }

  @override
  Widget build(BuildContext context) => HbScaffold(
        title: 'قسمك الخاص',
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Spacer(),
            Icon(Icons.lock_outline_rounded, size: 44, color: Hb.emerald),
            const SizedBox(height: 12),
            Text('أدخل الرقم السري', style: hbT(20, w: FontWeight.w800)),
            const SizedBox(height: 14),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var i = 0; i < 6; i++) Container(margin: const EdgeInsets.all(5), width: 14, height: 14, decoration: BoxDecoration(shape: BoxShape.circle, color: i < pin.length ? Hb.emerald : Colors.transparent, border: Border.all(color: Hb.emerald)))]),
            SizedBox(height: 22, child: bad ? Text('الرقم غير صحيح. جرّب مرة أخرى.', style: hbT(14, c: Hb.mu)) : null),
            const SizedBox(height: 8),
            for (final row in const [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9']])
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (final d in row) _key(d, () => _tap(d))]),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _key(context.read<HabitStore>().biometricOn ? '👆' : '', context.read<HabitStore>().biometricOn ? _bio : null, icon: context.read<HabitStore>().biometricOn ? Icons.fingerprint : null),
              _key('0', () => _tap('0')),
              _key('', () => setState(() => pin = pin.isEmpty ? '' : pin.substring(0, pin.length - 1)), icon: Icons.backspace_outlined),
            ]),
            const Spacer(),
            TextButton(onPressed: _forgot, child: Text('نسيت الرقم؟', style: hbT(14, c: Hb.mu))),
          ]),
        ),
      );

  Widget _key(String t, VoidCallback? f, {IconData? icon}) => Padding(
        padding: const EdgeInsets.all(5),
        child: SizedBox(width: 72, height: 60, child: f == null && icon == null ? null : Material(color: Hb.surface, borderRadius: BorderRadius.circular(18), child: InkWell(borderRadius: BorderRadius.circular(18), onTap: f, child: Center(child: icon != null ? Icon(icon, color: Hb.emerald) : Text(t, style: hbT(22, w: FontWeight.w700)))))),
      );
}

// ---------------- التمهيد ----------------
const _famNames = {HabitFamily.desire: 'عادات الشهوة والإدمان', HabitFamily.tongue: 'عادات اللسان', HabitFamily.heart: 'عادات القلب والسلوك'};
const _famSub = {HabitFamily.desire: 'ما يشدّك إليه الإلحاح.', HabitFamily.tongue: 'ما يخرج منك دون انتباه.', HabitFamily.heart: 'ما يسكن النفس والعلاقات.'};
const _famIcon = {HabitFamily.desire: Icons.local_fire_department_outlined, HabitFamily.tongue: Icons.record_voice_over_outlined, HabitFamily.heart: Icons.favorite_border_rounded};

class HbOnboarding extends StatefulWidget {
  final VoidCallback onDone;
  final bool addMode; // إضافة عادة لاحقًا: يبدأ من الاختيار
  const HbOnboarding({super.key, required this.onDone, this.addMode = false});
  @override
  State<HbOnboarding> createState() => _OnbState();
}

class _OnbState extends State<HbOnboarding> {
  int step = 0, qi = 0, ri = 0;
  HabitFamily? fam;
  final picked = <String>[];
  bool ack = false, busy = false;
  final ans = <String, Map<String, String>>{}; // habit -> answers
  List<Plan> made = [];

  @override
  void initState() { super.initState(); if (widget.addMode) step = 1; }

  List<Habit> get fh => context.read<HabitStore>().seed.habits.where((h) => h.family == fam).toList();
  Habit get cur => context.read<HabitStore>().seed.byId(picked[ri]);
  void go(int s) => setState(() { step = s; ack = false; });

  @override
  Widget build(BuildContext context) {
    final w = switch (step) { 0 => _welcome(), 1 => _family(), 2 => _pick(), 3 => _ruling(), 4 => _questions(), _ => _ready() };
    return HbScaffold(
      title: step == 0 ? '' : 'بداية جديدة',
      bg: step == 0 ? Hb.forest : null,
      actions: [if (widget.addMode || step > 0) IconButton(tooltip: 'إغلاق', icon: const Icon(Icons.close_rounded), onPressed: () { if (widget.addMode) { Navigator.pop(context); } else if (step > 0) { go(step - 1 == 3 ? 2 : step - 1); } })],
      body: AnimatedSwitcher(duration: Hb.d(300), child: KeyedSubtree(key: ValueKey('$step-$ri-$qi'), child: w)),
    );
  }

  Widget _welcome() => Container(
        width: double.infinity, padding: const EdgeInsets.all(28),
        child: Column(children: [
          Expanded(child: LayoutBuilder(builder: (c, k) => CustomPaint(size: Size(k.maxWidth, k.maxHeight), painter: RoadPainter(.15, 1, true)))),
          const SizedBox(height: 22),
          Text('بداية جديدة', style: hbT(30, w: FontWeight.w800, c: Hb.onForest)),
          const SizedBox(height: 10),
          Text('قد لا تستطيع تغيير الماضي، لكنك تستطيع أن تبدأ اليوم طريقًا مختلفًا.', style: hbT(17, c: Hb.onForest.withValues(alpha: .9), h: 1.7), textAlign: TextAlign.center),
          const SizedBox(height: 26),
          HbButton('ابدأ رحلتي', onTap: () => go(1), color: Hb.gold),
        ]),
      );

  Widget _family() => ListView(padding: const EdgeInsets.all(20), children: [
        Text('ما الذي تريد تغييره؟', style: hbT(26, w: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('اختر العادة التي تريد أن تتحرر منها، وسنبني معك رحلة تناسبك.', style: hbT(15, c: Hb.mu, h: 1.7)),
        const SizedBox(height: 16),
        for (final f in HabitFamily.values)
          HbCard(onTap: () { fam = f; go(2); }, pad: const EdgeInsets.all(18), child: Row(children: [
            Container(width: 52, height: 52, decoration: BoxDecoration(color: Hb.mint, borderRadius: BorderRadius.circular(16)), child: Icon(_famIcon[f], color: Hb.emerald, size: 26)),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_famNames[f]!, style: hbT(17, w: FontWeight.w800)), Text(_famSub[f]!, style: hbT(13, c: Hb.mu))])),
            Icon(Icons.chevron_left_rounded, color: Hb.mu),
          ])),
      ]);

  Widget _pick() {
    final left = 3 - context.read<HabitStore>().activePlans.length;
    return Column(children: [
      Expanded(child: ListView(padding: const EdgeInsets.all(20), children: [
        Text(_famNames[fam]!, style: hbT(22, w: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('اختر ما يناسبك. حتى ثلاث عادات نشطة في وقت واحد.', style: hbT(14, c: Hb.mu)),
        const SizedBox(height: 12),
        for (final h in fh)
          Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: context.read<HabitStore>().hasHabit(h.id)
              ? HbCard(color: Hb.sand, child: Row(children: [Expanded(child: Text(h.nameAr, style: hbT(16, w: FontWeight.w700))), Text('نشطة بالفعل', style: hbT(13, c: Hb.mu))]))
              : HbChoice(h.nameAr, picked.contains(h.id), () => setState(() { if (picked.contains(h.id)) { picked.remove(h.id); } else if (picked.length >= left) { hbSnack(context, 'الأفضل أن تبدأ بما لا يزيد عن ثلاث عادات. ركّز على ما اخترته أولًا.'); } else { picked.add(h.id); } }))),
        if (picked.length >= 3) Padding(padding: const EdgeInsets.only(top: 8), child: Text('ثلاث عادات هي الحد الأقصى في وقت واحد. ركّز على الأقل أولًا إن استطعت.', style: hbT(13, c: Hb.mu))),
      ])),
      Padding(padding: const EdgeInsets.all(16), child: HbButton('متابعة', onTap: picked.isEmpty ? null : () { ri = 0; go(3); })),
    ]);
  }

  Widget _ruling() {
    final h = cur;
    return Column(children: [
      Expanded(child: ListView(padding: const EdgeInsets.all(20), children: [
        Text(h.nameAr, style: hbT(22, w: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(h.rulingSummary, style: hbT(15, c: Hb.emerald, w: FontWeight.w700)),
        const SizedBox(height: 10),
        HbCard(child: Text(h.rulingScreenText, style: hbT(15.5, h: 1.9))),
        if (h.evidence.isNotEmpty) ...[const HbHeader('الأدلة'), for (final e in h.evidence) HbCard(color: Hb.warm, child: Text(e, style: hbT(15, h: 1.9)))],
        if (h.harms.isNotEmpty) ...[const HbHeader('ما الذي يضرّك فيه؟'), for (final e in h.harms) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(Icons.circle, size: 7, color: Hb.gold), const SizedBox(width: 10), Expanded(child: Text(e, style: hbT(15, h: 1.7)))]))],
        const HbHeader('باب التوبة'),
        HbCard(color: Hb.mint, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final t in context.read<HabitStore>().seed.tawba) Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(t, style: hbT(15, h: 1.9)))])),
        if (h.rulingMandatory) CheckboxListTile(value: ack, onChanged: (v) => setState(() => ack = v ?? false), controlAffinity: ListTileControlAffinity.leading, contentPadding: EdgeInsets.zero, activeColor: Hb.emerald, title: Text('قرأت الحكم والأدلة وفهمتها.', style: hbT(15, w: FontWeight.w700))),
      ])),
      Padding(padding: const EdgeInsets.all(16), child: HbButton('متابعة', onTap: h.rulingMandatory && !ack ? null : () async { await context.read<HabitStore>().acceptRuling(h.id); if (ri + 1 < picked.length) { setState(() { ri++; ack = false; }); } else { ri = 0; qi = 0; go(4); } })),
    ]);
  }

  static const _since = ['أقل من شهر', 'من شهر إلى سنة', 'من سنة إلى خمس سنوات', 'أكثر من خمس سنوات'];
  static const _freq = ['نادرًا', 'أسبوعيًا', 'يوميًا', 'عدة مرات في اليوم'];
  static const _when = ['صباحًا', 'ظهرًا', 'عصرًا', 'مساءً', 'ليلًا', 'لا أعرف'];
  static const _whenRange = {'صباحًا': [360, 600], 'ظهرًا': [720, 900], 'عصرًا': [900, 1080], 'مساءً': [1080, 1320], 'ليلًا': [1320, 1439]};
  static const _trig = ['الملل', 'الوحدة', 'الغضب', 'القلق', 'التعب', 'الفراغ', 'الهاتف', 'موقف اجتماعي', 'شخص معين'];
  static const _why = ['رضا الله', 'صحتي', 'أهلي', 'عملي ودراستي', 'راحة نفسي', 'أن أكون قدوة'];

  Widget _questions() {
    final h = cur;
    final a = ans[h.id] ??= {};
    final qs = <(String, String, List<String>)>[
      ('since', 'منذ متى تعاني من هذه العادة؟', _since),
      ('freq', 'كم مرة تحدث تقريبًا؟', _freq),
      ('when', 'متى تكون أكثر عرضة لها؟', _when),
      ('trig', 'ما أكثر شيء يحفزك عليها؟', _trig),
      ('why', 'ما السبب الأهم الذي يدفعك لتركها؟', _why),
      ('alt', 'ما البديل الذي يناسبك؟', [for (final r in h.replacements.take(6)) r.action]),
    ];
    final q = qs[qi];
    final last = qi == qs.length - 1;
    void next() {
      if (!last) { setState(() => qi++); return; }
      if (ri + 1 < picked.length) { setState(() { ri++; qi = 0; }); } else { _finish(); }
    }
    return Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 0), child: Column(children: [Align(alignment: Alignment.centerRight, child: Text('${h.nameAr} · ${qi + 1} من ${qs.length}', style: hbT(13, c: Hb.mu))), const SizedBox(height: 6), Gauge((qi + 1) / qs.length)])),
      Expanded(child: ListView(padding: const EdgeInsets.all(20), children: [
        Text(q.$2, style: hbT(22, w: FontWeight.w800, h: 1.5)),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final o in q.$3) HbChoice(o, a[q.$1] == o, () => setState(() => a[q.$1] = o))]),
        if (h.id == 'smoking' && q.$1 == 'freq') ...[const HbHeader('لتقدير ما توفّره (اختياري)'), _num(h, 'perDay', 'عدد السجائر في اليوم'), _num(h, 'price', 'سعر العلبة'), _num(h, 'size', 'عدد السجائر في العلبة')],
      ])),
      Padding(padding: const EdgeInsets.all(16), child: Row(children: [Expanded(child: HbButton('تخطي', primary: false, onTap: () { a.remove(q.$1); next(); })), const SizedBox(width: 10), Expanded(flex: 2, child: HbButton(last ? 'إنهاء' : 'التالي', onTap: next))])),
    ]);
  }

  Widget _num(Habit h, String k, String label) {
    final a = ans[h.id]!;
    return Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: TextField(keyboardType: TextInputType.number, decoration: InputDecoration(labelText: label, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))), controller: TextEditingController(text: a[k] ?? ''), onChanged: (v) => a[k] = v));
  }

  Future<void> _finish() async {
    setState(() => busy = true);
    made = await context.read<HabitStore>().startPlans(picked);
    for (final p in made) {
      final a = ans[p.habitId] ?? {};
      for (final e in a.entries) { await context.read<HabitStore>().setProfile(p.id, e.key, e.value); }
      final r = _whenRange[a['when']];
      if (r != null) await context.read<HabitStore>().setDanger(p.id, r[0], r[1]);
      final h = context.read<HabitStore>().habitOf(p);
      if (a['why'] != null || a['alt'] != null || a['trig'] != null) {
        await context.read<HabitStore>().saveSafety(SafetyPlan(planId: p.id, reasons: a['why'] == null ? [] : [a['why']!], alts: a['alt'] == null ? [] : [a['alt']!], trigger: a['trig'] ?? ''));
      }
      if (h.id == 'smoking') { final pd = double.tryParse(a['perDay'] ?? ''), pr = double.tryParse(a['price'] ?? ''), sz = double.tryParse(a['size'] ?? ''); if (pd != null && pr != null && sz != null) await context.read<HabitStore>().saveBaseline(Baseline(p.id, pd, pr, sz)); }
    }
    await context.read<HabitStore>().putFlag('onboarded', true);
    setState(() { busy = false; step = 5; });
  }

  Widget _ready() => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          const Spacer(),
          TweenAnimationBuilder<double>(tween: Tween(begin: 0, end: 1), duration: Hb.d(900), builder: (c, v, _) => SizedBox(width: 140, height: 140, child: CustomPaint(painter: TreePainter(v < .5 ? 0 : 1)))),
          const SizedBox(height: 12),
          Text('رحلتك أصبحت جاهزة', style: hbT(26, w: FontWeight.w800)),
          const SizedBox(height: 12),
          for (final (i, n) in const ['التأسيس · سبعة أيام', 'الثبات · ثلاثون يومًا', 'التحرر · تسعون يومًا'].indexed) Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.circle, size: 10, color: i == 0 ? Hb.gold : Hb.sage), const SizedBox(width: 10), Text(n, style: hbT(16))])),
          const Spacer(),
          HbButton('لنبدأ', onTap: () async { await context.read<HabitNotifier>().requestPermission(); context.read<HabitNotifier>().reschedule(); if (widget.addMode) { if (mounted) Navigator.pop(context); } widget.onDone(); }),
        ]),
      );
}
