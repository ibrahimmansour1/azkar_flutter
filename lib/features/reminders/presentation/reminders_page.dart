import 'package:azkar/core/platform/platform_features.dart';
import 'package:azkar/features/reminders/presentation/reminders_view_model.dart';
import 'package:provider/provider.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/features/prayer_times/domain/prayer_models.dart';
import 'package:azkar/features/prayer_times/domain/prayer_prefs.dart';
import 'package:azkar/features/prayer_times/presentation/prayer_view_model.dart';
import 'package:azkar/features/reminders/data/prayer_alerts_scheduler.dart';
import 'package:azkar/features/reminders/domain/reminder_policy.dart';
import 'package:azkar/core/ui/ui.dart';

/// تذكيرات قبل/بعد الأذان + وضع الصمت بعد الأذان.
class PrayerRemindersPage extends StatefulWidget {
  const PrayerRemindersPage({super.key});
  @override
  State<PrayerRemindersPage> createState() => _PrayerRemindersPageState();
}

class _PrayerRemindersPageState extends State<PrayerRemindersPage> with WidgetsBindingObserver {
  Map<String, dynamic> dnd = {'granted': false, 'active': false, 'end': 0};
  bool exactOk = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _dnd();
    _exact();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _exact();
  }

  /// بعد العودة من شاشة «المنبهات والتذكيرات»: نعيد الفحص ونعيد الجدولة بالدقة الجديدة.
  Future<void> _exact() async {
    final sch = context.read<PrayerAlertsScheduler>();
    final ok = await sch.canExact();
    if (!mounted) return;
    if (ok && !exactOk) sch.reschedule();
    setState(() => exactOk = ok);
  }

  Future<void> _dnd() async {
    final s = await context.read<PlatformFeatures>().dndStatus();
    if (mounted) setState(() => dnd = s);
  }

  Future<void> _save() async {
    await context.read<PrayerPrefs>().save();
    await context.read<PrayerAlertsScheduler>().reschedule();
  }

  /// أصغر فاصل ممكن حول أي صلاة اليوم (للتحقق من الإزاحة العامة).
  Duration _minGap() {
    final t = context.read<PrayerTimesViewModel>().today;
    if (t == null) return const Duration(hours: 1);
    final l = [for (final p in fivePrayers) t.times[p]!]..sort();
    var g = const Duration(hours: 24);
    for (var i = 1; i < l.length; i++) { final d = l[i].difference(l[i - 1]); if (d < g) g = d; }
    return g;
  }

  Future<int?> _askMinutes(String title, int cur, Duration gap) {
    final ctl = TextEditingController(text: '$cur');
    String? err;
    return showDialog<int>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(title),
          content: TextField(
            controller: ctl, keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: 'بالدقائق', errorText: err),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                final v = int.tryParse(ctl.text.trim()) ?? 0;
                final e = ReminderPolicy.validate(v, gap);
                if (e != null) { set(() => err = e); return; }
                Navigator.pop(c, v);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _block({required String title, required String sub, required bool on, required ValueChanged<bool> onOn, required int min, required Map<String, int> over, required bool pre}) {
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text(sub), value: on, onChanged: onOn),
        if (on) ...[
          ListTile(
            contentPadding: EdgeInsets.zero, dense: true,
            title: Text('المدة لكل الصلوات: $min دقيقة'),
            trailing: const Icon(Icons.edit),
            onTap: () async {
              final v = await _askMinutes(title, min, _minGap());
              if (v != null) { if (pre) { context.read<PrayerPrefs>().preMin = v; } else { context.read<PrayerPrefs>().postMin = v; } await _save(); }
            },
          ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('تخصيص لكل صلاة', style: TextStyle(fontSize: 14)),
            children: [
              for (final p in fivePrayers)
                ListTile(
                  dense: true,
                  title: Text(p.ar),
                  subtitle: over.containsKey(p.key) ? null : muted(context, 'الافتراضي', size: 11),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('${over[p.key] ?? min} د'),
                    if (over.containsKey(p.key)) IconButton(tooltip: 'إلغاء التخصيص', icon: const Icon(Icons.close, size: 18), onPressed: () async { over.remove(p.key); await _save(); }),
                  ]),
                  onTap: () async {
                    final v = await _askMinutes('${p.ar}', over[p.key] ?? min, _gapFor(p, pre));
                    if (v != null) { over[p.key] = v; await _save(); }
                  },
                ),
            ],
          ),
          muted(context, 'تُقلَّص تلقائيًا لو تجاوزت الفاصل مع الصلاة المجاورة.', size: 11),
        ],
      ]),
    );
  }

  /// الفاصل مع الصلاة السابقة (قبل الأذان) أو التالية (بعده) ليوم اليوم.
  Duration _gapFor(Prayer p, bool pre) {
    final t = context.read<PrayerTimesViewModel>().today;
    if (t == null) return const Duration(hours: 1);
    final i = fivePrayers.indexOf(p);
    if (pre) return i == 0 ? const Duration(hours: 3) : t.times[p]!.difference(t.times[fivePrayers[i - 1]]!);
    return i == 4 ? const Duration(hours: 3) : t.times[fivePrayers[i + 1]]!.difference(t.times[p]!);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: gradientAppBar(context, 'التذكيرات والصمت'),
      body: ListenableBuilder(
        listenable: context.read<PrayerPrefs>(),
        builder: (context, _) => ListView(padding: const EdgeInsets.all(12), children: [
          if (!exactOk)
            Panel(
              child: Row(children: [
                const Expanded(child: Text('عشان الأذان والتذكيرات تيجي في ثانيتها فعّل «المنبهات والتذكيرات» للتطبيق. من غيرها ممكن تتأخر دقايق وصوت الأذان ممكن ما يشتغلش.', style: TextStyle(fontSize: 13))),
                TextButton(onPressed: () async { await context.read<PrayerAlertsScheduler>().ensurePermissions(); }, child: const Text('تفعيل')),
              ]),
            ),
          _block(title: 'تذكير قبل الأذان', sub: 'مثال: «الصلاة بعد ١٥ دقيقة»', on: context.read<PrayerPrefs>().preOn, onOn: (v) { context.read<PrayerPrefs>().preOn = v; _save(); }, min: context.read<PrayerPrefs>().preMin, over: context.read<PrayerPrefs>().preOver, pre: true),
          _block(title: 'تذكير بعد الأذان', sub: 'للتنبيه لمن لم يصلِّ بعد', on: context.read<PrayerPrefs>().postOn, onOn: (v) { context.read<PrayerPrefs>().postOn = v; _save(); }, min: context.read<PrayerPrefs>().postMin, over: context.read<PrayerPrefs>().postOver, pre: false),
          _silent(),
        ]),
      ),
    );
  }

  Widget _silent() {
    final isDnd = context.read<PrayerPrefs>().silentKind == 'dnd';
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('وضع الصمت بعد الأذان', style: TextStyle(fontWeight: FontWeight.bold)),
          subtitle: const Text('يكتم بعد الأذان بتأخير ومدة تختارهما'),
          value: context.read<PrayerPrefs>().silentOn,
          onChanged: (v) { context.read<PrayerPrefs>().silentOn = v; _save(); },
        ),
        if (context.read<PrayerPrefs>().silentOn) ...[
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [ButtonSegment(value: 'app', label: Text('داخل التطبيق فقط')), ButtonSegment(value: 'dnd', label: Text('الهاتف كله'))],
            selected: {context.read<PrayerPrefs>().silentKind},
            onSelectionChanged: (v) { context.read<PrayerPrefs>().silentKind = v.first; _save(); },
          ),
          const SizedBox(height: 6),
          muted(context, isDnd
              ? 'يفعّل «عدم الإزعاج» للهاتف كله ثم يعيد الوضع السابق تلقائيًا. يحتاج إذن «الوصول إلى عدم الإزعاج».'
              : 'يكتم أذان وإشعارات هذا التطبيق فقط. لا يحتاج أي إذن (الافتراضي).', size: 12),
          if (isDnd && dnd['granted'] != true)
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('الإذن غير ممنوح — حتى تمنحه يعمل الكتم داخل التطبيق فقط.', style: TextStyle(color: Color(0xFFB3261E), fontSize: 13)),
                TextButton(onPressed: () async { await context.read<PlatformFeatures>().dndOpenSettings(); }, child: const Text('فتح إعدادات الإذن')),
                TextButton(onPressed: _dnd, child: const Text('تحقق من الإذن')),
              ]),
            ),
          ListTile(
            contentPadding: EdgeInsets.zero, dense: true,
            title: Text('البدء بعد الأذان بـ ${context.read<PrayerPrefs>().silentDelay} دقيقة'),
            trailing: const Icon(Icons.edit),
            onTap: () async {
              final v = await _askMinutes('التأخير بعد الأذان', context.read<PrayerPrefs>().silentDelay == 0 ? 1 : context.read<PrayerPrefs>().silentDelay, const Duration(minutes: 120));
              if (v != null) { context.read<PrayerPrefs>().silentDelay = v; await _save(); }
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero, dense: true,
            title: Text('مدة الصمت ${context.read<PrayerPrefs>().silentDur} دقيقة'),
            trailing: const Icon(Icons.edit),
            onTap: () async {
              final v = await _askMinutes('مدة الصمت', context.read<PrayerPrefs>().silentDur, const Duration(minutes: 181));
              if (v != null) { context.read<PrayerPrefs>().silentDur = v; await _save(); }
            },
          ),
          if (dnd['active'] == true) muted(context, '«عدم الإزعاج» مفعّل الآن من التطبيق.', size: 12),
        ],
        if (dnd['granted'] == true || dnd['active'] == true)
          OutlinedButton.icon(
            onPressed: () async { dnd = await context.read<PlatformFeatures>().dndRestore(); if (mounted) setState(() {}); },
            icon: const Icon(Icons.volume_up),
            label: const Text('استعادة الصوت'),
          ),
      ]),
    );
  }
}
