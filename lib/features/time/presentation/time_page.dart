import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/core/platform/platform_features.dart';
import 'package:azkar/core/ui/ui.dart';
import 'package:azkar/features/time/data/time_service.dart';
import 'package:azkar/features/time/domain/time_models.dart';
import 'package:azkar/features/time/presentation/rule_editor.dart';

/// «وقتك»: أداة المستخدم على نفسه. تصف ولا تحكم، وكل إذن يُطلب في لحظته بمبرر وبإمكانية «مش دلوقتي».
class TimePage extends StatefulWidget {
  const TimePage({super.key});
  @override
  State<TimePage> createState() => _TimePageState();
}

class _TimePageState extends State<TimePage> with WidgetsBindingObserver {
  WeekSummary? week;
  List<AppUsage> weekApps = [];
  String? _afterReturn; // رسالة تُعرض بعد الرجوع من الإعدادات

  TimeService get t => context.read<TimeService>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _reload(returned: true);
  }

  /// تحقق تلقائي بعد الرجوع من الإعدادات (بدون أن يقول المستخدم «عملته»).
  Future<void> _reload({bool returned = false}) async {
    final before = (t.usageGranted, t.overlayGranted, t.a11yEnabled);
    await t.refresh();
    await t.recordPastDays();
    final w = await t.weekSummary();
    final top = await t.weekTop();
    if (!mounted) return;
    setState(() {
      week = w;
      weekApps = top;
      if (returned) {
        if (!before.$1 && t.usageGranted) _afterReturn = 'تمام ✓ التتبّع شغال.';
        else if (!before.$2 && t.overlayGranted) _afterReturn = 'تمام ✓ إذن العرض شغال.';
        else if (!before.$3 && t.a11yEnabled) _afterReturn = 'تمام ✓ الحجب شغال.';
      }
    });
  }

  Future<bool> _explain({required String title, required String does, required String doesNot, required String openLabel, bool restricted = false}) async {
    final r = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, key: const Key('perm_title'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: context.pal.tx)),
              const SizedBox(height: 10),
              Text(does, style: const TextStyle(height: 1.5)),
              const SizedBox(height: 8),
              Text(doesNot, style: TextStyle(color: context.pal.mu, height: 1.5)),
              if (restricted) ...[
                const SizedBox(height: 8),
                Text('لو التطبيق متثبّت من برّه المتجر: معلومات التطبيق › ⋮ (النقط التلاتة) › السماح بالإعدادات المقيّدة، وبعدين فعّل الخدمة.', style: TextStyle(color: context.pal.mu, height: 1.5, fontSize: 13)),
              ],
              const SizedBox(height: 16),
              SizedBox(width: double.infinity, child: FilledButton(key: const Key('perm_open'), onPressed: () => Navigator.pop(c, true), child: Text(openLabel))),
              SizedBox(width: double.infinity, child: TextButton(key: const Key('perm_later'), onPressed: () => Navigator.pop(c, false), child: const Text('مش دلوقتي'))),
            ]),
          ),
        ),
      ),
    );
    return r == true;
  }

  Future<void> _enableTracking(bool on) async {
    if (!on) return t.setTracking(false);
    await t.setTracking(true);
    if (!t.usageGranted) {
      final go = await _explain(
        title: 'محتاجين إذن واحد',
        does: 'عشان نعرف وقتك الحقيقي، محتاجين إذن الوصول للاستخدام. البيانات بتفضل على جهازك ومش بتطلع منه.',
        doesNot: 'مش بنقرا رسايلك، مش بنشوف صورك، مش بنرفع حاجة على الإنترنت.',
        openLabel: 'افتح الإعدادات',
      );
      if (go) await context.read<PlatformFeatures>().usageOpenSettings();
    }
  }

  /// قبل أول حجب: إذن العرض فوق التطبيقات ثم (في نسخة الـAPK المباشر) خدمة إمكانية الوصول.
  Future<bool> ensureBlockingPerms() async {
    final p = context.read<PlatformFeatures>();
    await t.refresh();
    if (!t.usageGranted) {
      final go = await _explain(
        title: 'محتاجين إذن واحد',
        does: 'عشان نعرف التطبيق اللي وصل لحده، محتاجين إذن الوصول للاستخدام.',
        doesNot: 'مش بنقرا رسايلك ولا بنشوف صورك ومفيش حاجة بتطلع من الجهاز.',
        openLabel: 'افتح الإعدادات',
      );
      if (!go) return false;
      await p.usageOpenSettings();
      return false;
    }
    if (!t.overlayGranted && !t.a11yEnabled) {
      final go = await _explain(
        title: 'خطوة أخيرة',
        does: 'عشان نقدر نقفل التطبيق لما يوصل حده، محتاجين نعرض شاشة فوقه.',
        doesNot: 'الشاشة دي بتظهر بس لما توصل للحد اللي حددته بنفسك، وتقدر توقفها في أي لحظة.',
        openLabel: 'افتح الإعدادات',
      );
      if (!go) return false;
      await p.request('overlay');
      return false;
    }
    if (t.a11yAvailable && !t.a11yEnabled) {
      final go = await _explain(
        title: 'تقوية الحجب (اختياري)',
        does: 'خدمة إمكانية الوصول بتستخدمها تطبيقات كتير لقراءة الشاشة. إحنا بنستخدمها لحاجة واحدة بس: نعرف اسم التطبيق اللي مفتوح قدامك عشان نطبّق الحد اللي إنت حددته.',
        doesNot: 'مفيش قراءة لمحتوى الشاشة، مفيش تسجيل كلام، مفيش إرسال لأي مكان. وتقدر تقفلها في أي وقت من إعدادات الجهاز. لو رفضت، الحجب بيفضل شغال بطريقة أضعف.',
        openLabel: 'افتح الإعدادات',
        restricted: true,
      );
      if (go) await p.openAccessibility();
    }
    return true;
  }

  Future<void> _addRule() async {
    if (!await ensureBlockingPerms() && !t.usageGranted) return;
    if (!mounted) return;
    await t.loadApps();
    if (!mounted) return;
    final r = await Navigator.push<BlockRule>(context, MaterialPageRoute(builder: (_) => RuleEditor(apps: t.apps)));
    if (r != null) {
      await t.upsertRule(r);
      await ensureBlockingPerms();
    }
  }

  Future<void> _lockNow() async {
    final cats = <String>{};
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('اقفل حاجة دلوقتي (ساعة)'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final k in kBlockableCats)
              CheckboxListTile(key: Key('lock_$k'), title: Text(kCatNames[k]!), value: cats.contains(k), onChanged: (v) => set(() => v == true ? cats.add(k) : cats.remove(k))),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')), FilledButton(key: const Key('lock_go'), onPressed: cats.isEmpty ? null : () => Navigator.pop(c, true), child: const Text('اقفل'))],
        ),
      ),
    );
    if (ok == true) {
      await ensureBlockingPerms();
      await t.startTimedBlock(cats.toList(), 60);
    }
  }

  Future<void> _stopBlocking() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('أوقف الحجب؟'),
        content: const Text('كل القواعد هتفضل محفوظة، بس مش هتتطبق لحد ما ترجّع تشغّلها.'),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لا')), FilledButton(key: const Key('stop_ok'), onPressed: () => Navigator.pop(c, true), child: const Text('أوقف'))],
      ),
    );
    if (ok == true) await t.setBlocking(false);
  }

  Future<void> _pickRestDay() async {
    final names = ['بدون', 'الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
    final r = await showDialog<int>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('يوم راحة من الحجب (مرة في الأسبوع)'),
        children: [for (var i = 0; i < names.length; i++) SimpleDialogOption(key: Key('rest_$i'), onPressed: () => Navigator.pop(c, i == 0 ? -1 : i), child: Text(names[i]))],
      ),
    );
    if (r != null) await t.updateSettings(t.settings.copyWith(graceDow: r));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<TimeService>();
    final tr = s.settings;
    final total = s.todayTotalMs;
    final limit = tr.dailyLimitMin * 60000;
    final activeRules = s.rules.where((r) => r.on).length;
    return Scaffold(
      backgroundColor: context.pal.bg,
      appBar: gradientAppBar(context, 'وقتك'),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 32), children: [
        if (_afterReturn != null) Panel(child: Text(_afterReturn!, key: const Key('after_return'), style: TextStyle(color: doneGreen, fontWeight: FontWeight.w700))),
        // ---- تفعيل التتبّع ----
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SwitchListTile(
              key: const Key('track_switch'),
              contentPadding: EdgeInsets.zero,
              title: Text('تتبّع وقت الشاشة', style: TextStyle(fontWeight: FontWeight.w800, color: context.pal.tx)),
              subtitle: const Text('لو فعّلته، بند «تقليل الموبايل» هيتسجل لوحده. البيانات على جهازك فقط.'),
              value: tr.tracking,
              onChanged: _enableTracking,
            ),
            if (tr.tracking && !s.usageGranted)
              Row(children: [
                Expanded(child: Text('لسه محتاجين الإذن. تحب نفتحه تاني؟', key: const Key('need_perm'), style: TextStyle(color: context.pal.mu))),
                TextButton(key: const Key('open_usage'), onPressed: () => context.read<PlatformFeatures>().usageOpenSettings(), child: const Text('افتح')),
                TextButton(onPressed: () => s.setTracking(false), child: const Text('إكمال من غير تتبّع')),
              ]),
          ]),
        ),
        if (tr.tracking && s.usageGranted) ...[
          // ---- رقم النهارده ----
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('وقتك النهارده: ${humanDuration(total)}', key: const Key('today_total'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: context.pal.tx)),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: limit == 0 ? 0 : (total / limit).clamp(0, 1).toDouble(), minHeight: 8, borderRadius: BorderRadius.circular(6), backgroundColor: context.pal.bd, color: total <= limit ? context.pal.g : Colors.orange),
              const SizedBox(height: 6),
              muted(context, total <= limit ? 'تحت الحد اللي حددته (${humanDuration(limit)}).' : 'عدّيت الحد بـ${humanDuration(total - limit)}. بكرة يوم جديد.'),
            ]),
          ),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('أكتر 5 تطبيقات', style: TextStyle(fontWeight: FontWeight.w800, color: context.pal.tx)),
              if (s.today.isEmpty) muted(context, 'لسه مفيش استخدام مسجّل.'),
              for (final a in topApps(s.today))
                ListTile(
                  key: Key('top_${a.pkg}'),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(a.label),
                  subtitle: Text('${humanDuration(a.ms)} · ${a.opens} فتحة'),
                  trailing: TextButton(key: Key('limit_${a.pkg}'), onPressed: () => _setLimit(a), child: const Text('حدّد حد')),
                ),
            ]),
          ),
        ],
        // ---- الحجب ----
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('الحجب', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: context.pal.tx))),
              if (tr.blocking && activeRules > 0) TextButton(key: const Key('stop_blocking'), onPressed: _stopBlocking, child: const Text('أوقف الحجب')),
            ]),
            Text(_statusLine(s, activeRules), key: const Key('block_status'), style: TextStyle(color: context.pal.mu)),
            if (!tr.blocking && activeRules > 0) TextButton(key: const Key('resume_blocking'), onPressed: () => s.setBlocking(true), child: const Text('الحجب متوقف — دوس للتشغيل')),
            const SizedBox(height: 6),
            Wrap(spacing: 8, children: [
              FilledButton.icon(key: const Key('add_rule'), onPressed: _addRule, icon: const Icon(Icons.add), label: const Text('قاعدة حجب')),
              OutlinedButton(key: const Key('lock_now'), onPressed: _lockNow, child: const Text('اقفل حاجة دلوقتي')),
              OutlinedButton(key: const Key('rest_day'), onPressed: _pickRestDay, child: Text(tr.graceDow < 1 ? 'يوم راحة' : 'يوم الراحة: ${['', 'الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'][tr.graceDow]}')),
            ]),
            for (final r in s.rules)
              ListTile(
                key: Key('rule_${r.id}'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(r.name),
                subtitle: Text(_ruleText(r)),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Switch(value: r.on, onChanged: (v) => s.toggleRule(r.id, v)),
                  IconButton(key: Key('del_${r.id}'), icon: const Icon(Icons.delete_outline), onPressed: () => s.removeRule(r.id)),
                ]),
              ),
            if (s.a11yAvailable)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(children: [
                  Icon(s.a11yEnabled ? Icons.check_circle : Icons.info_outline, size: 18, color: s.a11yEnabled ? doneGreen : context.pal.mu),
                  const SizedBox(width: 6),
                  Expanded(child: Text(s.a11yEnabled ? 'الحجب القوي شغال ✓' : 'الحجب القوي متوقف', style: TextStyle(color: context.pal.mu, fontSize: 12))),
                  if (!s.a11yEnabled) TextButton(onPressed: ensureBlockingPerms, child: const Text('تشغيل')),
                ]),
              ),
          ]),
        ),
        // ---- الإعدادات ----
        if (tr.tracking) _limits(s),
        _exceptions(s),
        // ---- التقرير الأسبوعي ----
        if (tr.tracking) _weekly(s),
        if (tr.tracking && s.usageGranted && !(s.info['battery'] == true))
          Panel(
            child: Row(children: [
              Expanded(child: Text('عشان الحجب مايتوقفش لما الجهاز ينام، ممكن تسمح للتطبيق يشتغل بدون قيود بطارية. (اختياري)', style: TextStyle(color: context.pal.mu, fontSize: 13))),
              TextButton(onPressed: () => context.read<PlatformFeatures>().request('battery'), child: const Text('افتح')),
            ]),
          ),
      ]),
    );
  }

  String _statusLine(TimeService s, int active) {
    if (active == 0) return 'مفيش قواعد حجب. أنت اللي بتقرر.';
    if (!s.settings.blocking) return 'الحجب متوقف بقرارك.';
    if (!s.blockingReady) return 'الحجب محتاج إذن عشان يشتغل — دوس «قاعدة حجب» وكمّل الخطوات.';
    final base = 'الحجب شغال ✓ · $active ${active == 1 ? 'قاعدة' : 'قواعد'}';
    return s.snoozeUsed ? base : '$base · استثناء 5 دقايق متاح';
  }

  String _ruleText(BlockRule r) {
    String hm(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
    return switch (r.kind) {
      RuleKind.timeLimit => 'يقفل بعد ${humanDuration(r.limitMin * 60000)} في اليوم',
      RuleKind.schedule => 'من ${hm(r.from)} إلى ${hm(r.to)}',
      RuleKind.session => 'بعد ${r.sessionMin} دقيقة متواصلة، يقفل ${r.breakMin} دقايق',
      RuleKind.opens => 'أقصى ${r.maxOpens} فتحات في اليوم',
      RuleKind.category => r.from < 0 ? 'موقوف بقرارك' : 'من ${hm(r.from)} إلى ${hm(r.to)}',
      RuleKind.timed => 'مؤقت — بينتهي لوحده',
    };
  }

  Future<void> _setLimit(AppUsage a) async {
    final mins = [30, 60, 120];
    final r = await showDialog<int>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text('حد يومي لـ${a.label}'),
        children: [for (final m in mins) SimpleDialogOption(key: Key('lim_$m'), onPressed: () => Navigator.pop(c, m), child: Text(humanDuration(m * 60000)))],
      ),
    );
    if (r != null) await t.upsertLimit(LimitRule('lim_${a.pkg}', a.label, 'pkg:${a.pkg}', r));
  }

  Widget _limits(TimeService s) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('حدودك (تنبيه عند 50٪ و80٪ و100٪، من غير حجب)', style: TextStyle(fontWeight: FontWeight.w800, color: context.pal.tx)),
          _stepper('الحد اليومي لوقت الشاشة', s.settings.dailyLimitMin, 30, 720, (v) => s.updateSettings(s.settings.copyWith(dailyLimitMin: v)), key: 'daily'),
          _stepper('حد السوشيال', s.settings.socialLimitMin, 10, 480, (v) => s.updateSettings(s.settings.copyWith(socialLimitMin: v)), key: 'social'),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('وقت الراحة (بعد 11 بالليل)'), value: s.settings.quietOn, onChanged: (v) => s.updateSettings(s.settings.copyWith(quietOn: v))),
          for (final l in s.limits) ListTile(contentPadding: EdgeInsets.zero, dense: true, title: Text(l.name), subtitle: Text(humanDuration(l.limitMin * 60000)), trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => s.removeLimit(l.id))),
        ]),
      );

  Widget _stepper(String label, int v, int min, int max, ValueChanged<int> set, {required String key}) => Row(children: [
        Expanded(child: Text(label)),
        IconButton(key: Key('${key}_dec'), icon: const Icon(Icons.remove_circle_outline), onPressed: v <= min ? null : () => set(v - 15 < min ? min : v - 15)),
        SizedBox(width: 78, child: Text(humanDuration(v * 60000), key: Key('${key}_val'), textAlign: TextAlign.center)),
        IconButton(key: Key('${key}_inc'), icon: const Icon(Icons.add_circle_outline), onPressed: v >= max ? null : () => set(v + 15 > max ? max : v + 15)),
      ]);

  Widget _exceptions(TimeService s) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('الاستثناءات', style: TextStyle(fontWeight: FontWeight.w800, color: context.pal.tx)),
          const SizedBox(height: 4),
          muted(context, 'الهاتف والرسائل وجهات الاتصال والكاميرا والمنبه والإعدادات والمتجر والطوارئ والتطبيقات الطبية والبنكية وتطبيق المحاسبة نفسه: مش بتتحجب أبدًا، وده استثناء أساسي — الحجب من غيره يبقى خطر.', size: 12),
          for (final p in s.settings.exempt)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(s.apps.where((a) => a['pkg'] == p).map((a) => '${a['label']}').firstOrNull ?? p),
              trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => s.updateSettings(s.settings.copyWith(exempt: [for (final e in s.settings.exempt) if (e != p) e]))),
            ),
          TextButton.icon(
            key: const Key('add_exempt'),
            onPressed: () async {
              await s.loadApps();
              if (!mounted) return;
              final pkg = await showDialog<String>(
                context: context,
                builder: (c) => SimpleDialog(
                  title: const Text('تطبيق مهم لشغلك'),
                  children: [
                    SizedBox(
                      width: double.maxFinite, height: 360,
                      child: ListView(children: [for (final a in s.apps.where((a) => a['exempt'] != true)) ListTile(title: Text('${a['label']}'), onTap: () => Navigator.pop(c, '${a['pkg']}'))]),
                    ),
                  ],
                ),
              );
              if (pkg != null) await s.updateSettings(s.settings.copyWith(exempt: {...s.settings.exempt, pkg}.toList()));
            },
            icon: const Icon(Icons.add),
            label: const Text('أضف استثناء'),
          ),
        ]),
      );

  Widget _weekly(TimeService s) {
    final w = week;
    if (w == null) return const SizedBox.shrink();
    final mx = w.days.fold<int>(1, (a, b) => b > a ? b : a);
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('تقرير الأسبوع', style: TextStyle(fontWeight: FontWeight.w800, color: context.pal.tx)),
        const SizedBox(height: 6),
        Text(w.sentence, key: const Key('week_sentence')),
        const SizedBox(height: 10),
        SizedBox(
          height: 80,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < w.days.length; i++)
              Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: Container(key: Key('wbar_$i'), height: (w.days[i] / mx * 72).clamp(2, 72).toDouble(), decoration: BoxDecoration(color: context.pal.g.withValues(alpha: .7), borderRadius: BorderRadius.circular(4))))),
          ]),
        ),
        const SizedBox(height: 8),
        for (final a in weekApps) Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Row(children: [Expanded(child: Text(a.label)), Text(humanDuration(a.ms), style: TextStyle(color: context.pal.mu))])),
      ]),
    );
  }
}
