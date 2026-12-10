import 'package:azkar/core/platform/platform_features.dart';
import 'package:provider/provider.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/features/habit_breaker/data/habit_models.dart';
import 'package:azkar/features/habit_breaker/data/habit_notifier.dart';
import 'package:azkar/features/habit_breaker/data/habit_store.dart';
import 'package:azkar/features/habit_breaker/domain/habit_config.dart';
import 'package:azkar/features/habit_breaker/presentation/ds/hb_ds.dart';
import 'package:azkar/features/habit_breaker/presentation/screens/hb_detail.dart' show fmtMin;

Widget _tf(TextEditingController c, String l, {int lines = 1, TextInputType? k}) => Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: TextField(controller: c, minLines: lines, maxLines: lines == 1 ? 1 : lines + 3, keyboardType: k, decoration: InputDecoration(labelText: l, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)))));

// ---------------- خططي للمواقف الصعبة (إذا حدث… فسوف أفعل…) ----------------
class HbIfThen extends StatefulWidget {
  final Plan plan;
  const HbIfThen({super.key, required this.plan});
  @override
  State<HbIfThen> createState() => _IfState();
}

class _IfState extends State<HbIfThen> {
  late final HabitStore _hs = context.read<HabitStore>();
  Plan get p => widget.plan;
  @override
  void initState() { super.initState(); _hs.addListener(_r); }
  void _r() { if (mounted) setState(() {}); }
  @override
  void dispose() { _hs.removeListener(_r); super.dispose(); }

  Future<void> _edit([IfThenPlan? x]) async {
    final a = TextEditingController(text: x?.situation ?? ''), b = TextEditingController(text: x?.response ?? '');
    final h = context.read<HabitStore>().habitOf(p);
    await hbSheet(context, (c) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('خطة لموقف صعب', style: hbT(18, w: FontWeight.w800)),
          _tf(a, 'إذا حدث…'), _tf(b, 'فسوف أفعل…'),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final r in h.replacements.take(4)) ActionChip(label: Text(r.trigger.length > 28 ? '${r.trigger.substring(0, 28)}…' : r.trigger), onPressed: () { a.text = r.trigger; b.text = r.action; })]),
          const SizedBox(height: 12),
          HbButton('حفظ', onTap: () async { if (a.text.trim().isEmpty || b.text.trim().isEmpty) return; if (x == null) { await context.read<HabitStore>().addIfThen(p.id, a.text.trim(), b.text.trim()); } else { await context.read<HabitStore>().editIfThen(x, a.text.trim(), b.text.trim()); } if (c.mounted) Navigator.pop(c); }),
        ]));
  }

  @override
  Widget build(BuildContext context) {
    final xs = context.read<HabitStore>().ifThen.where((e) => e.planId == p.id).toList();
    return HbScaffold(title: 'خططي للمواقف الصعبة', body: xs.isEmpty ? HbEmpty('لا خطط بعد', 'قرار تتخذه الآن وأنت هادئ يسهّل عليك الموقف الصعب لاحقًا. تظهر خططك داخل غرفة المقاومة.', action: 'أضف خطة', onAction: _edit) : ListView(padding: const EdgeInsets.all(16), children: [
      for (final x in xs) HbCard(onTap: () => _edit(x), child: Row(children: [Expanded(child: Text('إذا ${x.situation}، فسوف ${x.response}', style: hbT(15.5, h: 1.7))), IconButton(tooltip: 'حذف', icon: Icon(Icons.delete_outline_rounded, color: Hb.mu), onPressed: () async { if (await hbConfirm(context, 'حذف الخطة؟', 'ستُحذف هذه الخطة نهائيًا.', yes: 'حذف')) context.read<HabitStore>().delIfThen(x.id); })])),
      const SizedBox(height: 8), HbButton('إضافة خطة', icon: Icons.add_rounded, onTap: _edit),
    ]));
  }
}

// ---------------- حديث مع نفسي ----------------
class HbJournal extends StatefulWidget {
  final Plan plan;
  const HbJournal({super.key, required this.plan});
  @override
  State<HbJournal> createState() => _JState();
}

class _JState extends State<HbJournal> {
  late final HabitStore _hs = context.read<HabitStore>();
  Plan get p => widget.plan;
  @override
  void initState() { super.initState(); _hs.addListener(_r); }
  void _r() { if (mounted) setState(() {}); }
  @override
  void dispose() { _hs.removeListener(_r); super.dispose(); }

  Future<void> _add() async {
    final c = TextEditingController(); var kind = 'خاطرة';
    await hbSheet(context, (x) => StatefulBuilder(builder: (x, set) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('حديث مع نفسي', style: hbT(18, w: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [for (final k in const ['خاطرة', 'امتنان', 'درس تعلمته', 'ما أحتاجه']) HbChoice(k, kind == k, () => set(() => kind = k))]),
          _tf(c, 'اكتب بحرّية. هذا لك وحدك.', lines: 4),
          HbButton('حفظ', onTap: () async { if (c.text.trim().isEmpty) return; await context.read<HabitStore>().addJournal(p.id, kind, c.text.trim()); if (x.mounted) Navigator.pop(x); }),
        ])));
  }

  @override
  Widget build(BuildContext context) {
    final es = context.read<HabitStore>().journal.where((e) => e.planId == p.id).toList();
    return HbScaffold(title: 'حديث مع نفسي', actions: [IconButton(tooltip: 'إضافة', icon: const Icon(Icons.add_rounded), onPressed: _add)], body: es.isEmpty ? HbEmpty('دفترك فارغ', 'اكتب ما تشعر به أو ما تعلمته. لا أحد يراه غيرك.', action: 'اكتب', onAction: _add) : ListView(padding: const EdgeInsets.all(16), children: [
      for (final e in es) HbCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Text(e.kind, style: hbT(13, c: Hb.gold, w: FontWeight.w800)), const Spacer(), Text(dayKey(DateTime.fromMillisecondsSinceEpoch(e.at)), style: hbT(12, c: Hb.mu)), IconButton(tooltip: 'حذف', icon: Icon(Icons.delete_outline_rounded, size: 20, color: Hb.mu), onPressed: () async { if (await hbConfirm(context, 'حذف التدوينة؟', 'ستُحذف نهائيًا.', yes: 'حذف')) context.read<HabitStore>().delJournal(e.id); })]),
        Text(e.text, style: hbT(15.5, h: 1.8)),
      ])),
    ]));
  }
}

// ---------------- رسالة إلى نفسي ----------------
class HbLetter extends StatefulWidget {
  final Plan plan;
  const HbLetter({super.key, required this.plan});
  @override
  State<HbLetter> createState() => _LState();
}

class _LState extends State<HbLetter> {
  late final HabitStore _hs = context.read<HabitStore>();
  Plan get p => widget.plan;
  @override
  void initState() { super.initState(); _hs.addListener(_r); }
  void _r() { if (mounted) setState(() {}); }
  @override
  void dispose() { _hs.removeListener(_r); super.dispose(); }
  static const rules = {'d7': 'بعد سبعة أيام', 'd30': 'بعد ثلاثين يومًا', 'stage': 'عند إتمام مرحلة', 'urge': 'عند حاجتي للمقاومة'};

  Future<void> _write() async {
    final c = TextEditingController(); var r = 'd7';
    await hbSheet(context, (x) => StatefulBuilder(builder: (x, set) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('رسالة إلى نفسي', style: hbT(18, w: FontWeight.w800)),
          _tf(c, 'اكتب لنفسك في المستقبل…', lines: 5),
          Text('متى تُفتح؟', style: hbT(14, c: Hb.mu)),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final e in rules.entries) HbChoice(e.value, r == e.key, () => set(() => r = e.key))]),
          const SizedBox(height: 12),
          HbButton('حفظ الرسالة', onTap: () async { if (c.text.trim().isEmpty) return; await context.read<HabitStore>().saveLetter(p.id, c.text.trim(), r); if (x.mounted) Navigator.pop(x); }),
        ])));
  }

  @override
  Widget build(BuildContext context) {
    final ls = context.read<HabitStore>().letters.where((e) => e.planId == p.id).toList().reversed.toList();
    return HbScaffold(title: 'رسالة إلى نفسي', actions: [IconButton(tooltip: 'كتابة رسالة', icon: const Icon(Icons.edit_outlined), onPressed: _write)], body: ls.isEmpty ? HbEmpty('لا رسائل بعد', 'اكتب رسالة تقرؤها حين تحتاج إليها: بعد أسبوع، أو شهر، أو عند لحظة صعبة.', action: 'اكتب رسالة', onAction: _write) : ListView(padding: const EdgeInsets.all(16), children: [
      for (final l in ls) HbCard(onTap: () async { if (!context.read<HabitStore>().letterOpenable(l)) { hbSnack(context, 'لم يحن موعدها بعد. تُفتح ${rules[l.rule]}.'); return; } await context.read<HabitStore>().openLetter(l); if (mounted) hbSheet(context, (x) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [Text('من نفسك السابقة', style: hbT(17, w: FontWeight.w800)), const SizedBox(height: 8), Text(l.text, style: hbT(16.5, h: 2)), const SizedBox(height: 10)])); },
          child: Row(children: [Icon(context.read<HabitStore>().letterOpenable(l) ? Icons.mail_outline_rounded : Icons.lock_clock_outlined, color: Hb.gold), const SizedBox(width: 12), Expanded(child: Text(context.read<HabitStore>().letterOpenable(l) ? 'رسالة جاهزة للقراءة' : 'مغلقة: ${rules[l.rule]}', style: hbT(15.5, w: FontWeight.w700))), Text(dayKey(DateTime.fromMillisecondsSinceEpoch(l.createdAt)), style: hbT(12, c: Hb.mu))])),
    ]));
  }
}

// ---------------- الإنجازات والمستويات ----------------
class HbAchievements extends StatefulWidget {
  const HbAchievements({super.key});
  @override
  State<HbAchievements> createState() => _AchState();
}

class _AchState extends State<HbAchievements> {
  @override
  void initState() { super.initState(); WidgetsBinding.instance.addPostFrameCallback((_) { for (final id in [...context.read<HabitStore>().unshown]) { context.read<HabitStore>().ackAchievement(id); } }); }
  @override
  Widget build(BuildContext context) {
    final lv = context.read<HabitStore>().level, groups = <String, List<AchDef>>{};
    for (final a in achievementDefs) { (groups[a.group] ??= []).add(a); }
    return HbScaffold(title: 'الإنجازات', body: ListView(padding: const EdgeInsets.all(16), children: [
      HbCard(color: Hb.mint, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${lv.name} · المستوى ${lv.no} من 8', style: hbT(20, w: FontWeight.w800)), Text(lv.desc, style: hbT(14.5, c: Hb.mu)), const SizedBox(height: 8), Text('${context.read<HabitStore>().totalXp} نقطة التزام', style: hbT(14, w: FontWeight.w700))])),
      for (final l in hbLevels) Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Row(children: [Icon(l.no <= lv.no ? Icons.check_circle_rounded : Icons.radio_button_unchecked, size: 18, color: l.no <= lv.no ? Hb.emerald : Hb.sage), const SizedBox(width: 10), Text('${l.no}. ${l.name}', style: hbT(14.5, w: l.no == lv.no ? FontWeight.w800 : FontWeight.w500)), const Spacer(), Text('${l.xp}', style: hbT(12.5, c: Hb.mu))])),
      for (final g in groups.entries) ...[
        HbHeader(g.key),
        GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 1.15, children: [
          for (final a in g.value) Semantics(label: '${a.title}: ${context.read<HabitStore>().earned.containsKey(a.id) ? 'حصلت عليه' : 'لم يتحقق بعد'}', child: HbCard(margin: EdgeInsets.zero, pad: const EdgeInsets.all(10), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [SizedBox(width: 44, height: 44, child: CustomPaint(painter: BadgePainter(a.group, context.read<HabitStore>().earned.containsKey(a.id)))), const SizedBox(height: 6), Text(a.title, style: hbT(13.5, w: FontWeight.w800, c: context.read<HabitStore>().earned.containsKey(a.id) ? Hb.tx : Hb.mu, h: 1.3), textAlign: TextAlign.center), Text(a.desc, style: hbT(11.5, c: Hb.mu, h: 1.3), textAlign: TextAlign.center, maxLines: 2)]))),
        ]),
      ],
    ]));
  }
}

// ---------------- الإعدادات والخصوصية ----------------
class HbSettings extends StatefulWidget {
  const HbSettings({super.key});
  @override
  State<HbSettings> createState() => _SetState();
}

class _SetState extends State<HbSettings> {
  late final HabitStore _hs = context.read<HabitStore>();
  @override
  void initState() { super.initState(); _hs.addListener(_r); }
  void _r() { if (mounted) setState(() {}); }
  @override
  void dispose() { _hs.removeListener(_r); super.dispose(); }

  Widget _sw(String t, bool v, Future<void> Function(bool) f, {String? sub}) => SwitchListTile(contentPadding: EdgeInsets.zero, activeColor: Hb.emerald, title: Text(t, style: hbT(15.5, w: FontWeight.w700)), subtitle: sub == null ? null : Text(sub, style: hbT(13, c: Hb.mu)), value: v, onChanged: (x) => f(x));

  Future<void> _time(String key, int def, String help) async {
    final m = context.read<HabitStore>().minuteOf(key, def);
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60), helpText: help);
    if (t != null) { await context.read<HabitStore>().putMinute(key, t.hour * 60 + t.minute); context.read<HabitNotifier>().reschedule(); }
  }

  Future<void> _pin() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (x) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(backgroundColor: Hb.surface, title: Text('رقم سري من 4 إلى 6 أرقام', style: hbT(17, w: FontWeight.w800)), content: TextField(controller: c, keyboardType: TextInputType.number, obscureText: true, maxLength: 6, autofocus: true), actions: [TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('إلغاء')), TextButton(onPressed: () => Navigator.pop(x, c.text.length >= 4 && RegExp(r'^\d+$').hasMatch(c.text)), child: const Text('حفظ'))])));
    if (ok == true) { await context.read<HabitStore>().setPin(c.text); }
  }

  Future<void> _bio(bool v) async {
    if (!v) { await context.read<HabitStore>().putFlag('biometric_enabled', false); return; }
    try {
      final la = LocalAuthentication();
      if (!await la.isDeviceSupported()) { if (mounted) hbSnack(context, 'جهازك لا يدعم البصمة أو القفل الحيوي.'); return; }
      if (await la.authenticate(localizedReason: 'تفعيل الفتح بالبصمة')) await context.read<HabitStore>().putFlag('biometric_enabled', true);
    } catch (_) { if (mounted) hbSnack(context, 'تعذّر تفعيل البصمة على هذا الجهاز.'); }
  }

  Future<void> _export() async {
    final j = await context.read<HabitStore>().exportJson();
    await Clipboard.setData(ClipboardData(text: j));
    if (mounted) hbSnack(context, 'نُسخت بياناتك إلى الحافظة بصيغة JSON. احفظها في مكان آمن ثم امسحها من الحافظة.');
  }

  Future<void> _wipe() async {
    if (!await hbConfirm(context, 'حذف كل بيانات القسم؟', 'سيُمسح كل شيء في هذا القسم من جهازك: السجلات والخطط والدفتر والرقم السري. لا يمكن التراجع.', yes: 'متابعة')) return;
    final c = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (x) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(backgroundColor: Hb.surface, title: Text('اكتب «حذف» للتأكيد', style: hbT(17, w: FontWeight.w800)), content: TextField(controller: c), actions: [TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('إلغاء')), TextButton(onPressed: () => Navigator.pop(x, c.text.trim() == 'حذف'), child: const Text('حذف نهائي'))])));
    if (ok == true) { await context.read<HabitNotifier>().cancelAll(); await context.read<HabitStore>().wipe(); if (mounted) Navigator.of(context).popUntil((r) => r.isFirst); }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<HabitStore>();
    return HbScaffold(title: 'الإعدادات والخصوصية', body: ListView(padding: const EdgeInsets.all(16), children: [
      const HbHeader('الإشعارات'),
      _sw('تفعيل الإشعارات', s.notifOn, (v) async { await s.putFlag('notifications_enabled', v); if (v) await context.read<HabitNotifier>().requestPermission(); context.read<HabitNotifier>().reschedule(); }, sub: 'ثلاثة يوميًا على الأكثر، بنص عام هادئ.'),
      _sw('إخفاء نص الإشعار', s.hideText, (v) async { await s.putFlag('hide_notification_text', v); context.read<HabitNotifier>().reschedule(); }, sub: 'يظهر «تذكير» فقط.'),
      ListTile(contentPadding: EdgeInsets.zero, title: Text('وقت نية الصباح', style: hbT(15.5, w: FontWeight.w700)), trailing: Text(fmtMin(s.minuteOf('morning_time', 390)), style: hbT(15, c: Hb.emerald, w: FontWeight.w800)), onTap: () => _time('morning_time', 390, 'وقت نية الصباح')),
      ListTile(contentPadding: EdgeInsets.zero, title: Text('وقت تسجيل المساء', style: hbT(15.5, w: FontWeight.w700)), trailing: Text(fmtMin(s.minuteOf('evening_time', 1290)), style: hbT(15, c: Hb.emerald, w: FontWeight.w800)), onTap: () => _time('evening_time', 1290, 'وقت تسجيل المساء')),
      const HbHeader('الخصوصية'),
      _sw('قفل القسم برقم سري', s.lockEnabled, (v) async { if (v) { await _pin(); } else { await s.removePin(); } }, sub: 'يُطلب عند فتح القسم وبعد غيابك 30 ثانية.'),
      if (s.lockEnabled) _sw('الفتح بالبصمة', s.biometricOn, _bio),
      _sw('إخفاء أسماء العادات', s.hideNames, (v) => s.putFlag('hide_habit_names', v), sub: 'تظهر «رحلتي 1» بدل الاسم.'),
      _sw('منع لقطة الشاشة', s.flag('secure_screen', true), (v) async { await s.putFlag('secure_screen', v); try { await context.read<PlatformFeatures>().secure(v); } catch (_) {} }),
      const HbHeader('الحركة والاهتزاز'),
      _sw('تقليل الحركة', s.reduceMotion, (v) => s.putFlag('reduce_motion', v)),
      _sw('اهتزاز خفيف', s.haptics, (v) => s.putFlag('haptics_on', v)),
      const HbHeader('بياناتك'),
      HbCard(color: Hb.warm, child: Text('كل بياناتك محفوظة على جهازك فقط، ولا يوجد اتصال بالإنترنت ولا تحليلات ولا حسابات. قاعدة البيانات نفسها غير مشفّرة؛ القفل يحمي فتح القسم لا ملف القاعدة. يُنصح بمنع النسخ الاحتياطي التلقائي لهذا القسم في إعدادات جهازك.', style: hbT(14, h: 1.8))),
      const SizedBox(height: 6),
      HbButton('تصدير بياناتي', primary: false, icon: Icons.ios_share_rounded, onTap: _export),
      const SizedBox(height: 8),
      HbButton('حذف كل بيانات القسم', primary: false, icon: Icons.delete_outline_rounded, color: Hb.mu, onTap: _wipe),
      const SizedBox(height: 8),
      HbButton('مساعدة متخصصة', primary: false, icon: Icons.support_agent_outlined, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HbHelp()))),
    ]));
  }
}

// ---------------- مساعدة متخصصة ----------------
class HbHelp extends StatelessWidget {
  const HbHelp({super.key});
  @override
  Widget build(BuildContext context) {
    final e = context.read<HabitStore>().seed.egypt;
    return HbScaffold(title: 'مساعدة متخصصة', body: ListView(padding: const EdgeInsets.all(18), children: [
      Text('بعض العادات يصعب تجاوزها وحدك، وطلب المساعدة قوة لا ضعف.', style: hbT(16, h: 1.8)),
      HbCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(e.name, style: hbT(17, w: FontWeight.w800)), const SizedBox(height: 4),
        Text(e.note, style: hbT(14.5, c: Hb.mu)), const SizedBox(height: 10),
        HbButton('اتصل ${e.phone}', icon: Icons.call_outlined, onTap: () => context.read<PlatformFeatures>().dial(e.phone)),
        const SizedBox(height: 8),
        Text('المصدر: ${e.source} · تم التحقق في ${e.verified}', style: hbT(12.5, c: Hb.mu)),
      ])),
      HbCard(color: Hb.warm, child: Text('إن شعرت بخطر على نفسك أو على غيرك، فاتصل بالإسعاف أو بأقرب شخص تثق به فورًا.', style: hbT(15, h: 1.8))),
    ]));
  }
}

// ---------------- حياة جديدة ----------------
class HbNewLife extends StatelessWidget {
  final Plan plan;
  const HbNewLife({super.key, required this.plan});
  @override
  Widget build(BuildContext context) {
    final st = context.read<HabitStore>().streaks(plan.id);
    return HbScaffold(title: 'حياة جديدة', body: ListView(padding: const EdgeInsets.all(20), children: [
      SizedBox(height: 180, child: CustomPaint(painter: TreePainter(7))),
      Text('أتممت الرحلة', style: hbT(26, w: FontWeight.w800), textAlign: TextAlign.center),
      Text('${context.read<HabitStore>().nameOf(plan)} · ${st.total} يومًا ناجحًا · أطول تتابع ${st.best}', style: hbT(14.5, c: Hb.mu), textAlign: TextAlign.center),
      const SizedBox(height: 14),
      HbCard(color: Hb.mint, child: Text('ما بنيته في هذه الرحلة يبقى معك: وعيك بنفسك، وبدائلك، وقدرتك على عبور اللحظة. احرص على ما حميتَ به نفسك، وراجع حياتك بين حين وآخر.', style: hbT(15.5, h: 1.9))),
      const HbHeader('لتبقى على الطريق'),
      for (final t in const ['حافظ على بدائلك المفضلة قريبة منك.', 'راجع «افهم نفسك» مرة في الشهر.', 'إن ظهر الإلحاح من جديد فغرفة المقاومة موجودة، ولا عيب في العودة.']) Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(Icons.eco_outlined, size: 18, color: Hb.emerald), const SizedBox(width: 10), Expanded(child: Text(t, style: hbT(15, h: 1.7)))])),
      const SizedBox(height: 14),
      if (plan.archivedAt == null) HbButton('حفظ في الأرشيف', onTap: () async { await context.read<HabitStore>().archive(plan); if (context.mounted) Navigator.pop(context); }),
      const SizedBox(height: 8),
      HbButton('أحتاج دعمًا من جديد', primary: false, onTap: () async { await context.read<HabitStore>().resumePlan(plan); context.read<HabitNotifier>().reschedule(); if (context.mounted) Navigator.pop(context); }),
    ]));
  }
}
