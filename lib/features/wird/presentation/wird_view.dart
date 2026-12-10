import 'package:azkar/core/platform/platform_features.dart';
import 'package:azkar/app/context_ext.dart';
import 'package:azkar/features/settings/presentation/settings_view_model.dart';
import 'package:azkar/features/wird/presentation/quran_wird_view_model.dart';
import 'package:provider/provider.dart';
import 'package:azkar/data/models/quran_data.dart';
import 'dart:convert';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:azkar/core/l10n/l10n.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/data/models/pages.dart';
import 'package:azkar/data/models/static_data.dart';
import 'package:azkar/core/ui/ui.dart';

class WirdPage extends StatefulWidget {
  final bool embedded; // true لما تكون تبويبًا في الشاشة الرئيسية (بدون AppBar)
  const WirdPage({super.key, this.embedded = false});
  @override
  State<WirdPage> createState() => _WirdPageState();
}

class _WirdPageState extends State<WirdPage> {
  bool ready = false;

  @override
  void initState() {
    super.initState();
    Pages.load().then((_) {
      if (mounted) setState(() => ready = true);
    });
  }

  int _wrap(int p) => ((p - 1) % 604 + 604) % 604 + 1;

  Future<void> _setPos() async {
    var s = Pages.start(context.quran.wPos)[0];
    var a = Pages.start(context.quran.wPos)[1];
    await showDialog(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('أين وصلت؟'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<int>(
                value: s, isExpanded: true, decoration: InputDecoration(labelText: context.tr('السورة')),
                items: [for (var i = 0; i < 114; i++) DropdownMenuItem(value: i + 1, child: Text('${i + 1}. ${surahNames[i]}'))],
                onChanged: (v) => set(() { s = v ?? 1; a = 1; }),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                key: ValueKey(s), value: a, isExpanded: true, decoration: InputDecoration(labelText: context.tr('الآية')),
                items: [for (var i = 1; i <= surahAyahs[s - 1]; i++) DropdownMenuItem(value: i, child: Text('$i'))],
                onChanged: (v) => set(() => a = v ?? 1),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
            FilledButton(onPressed: () { context.quran.wSetPos(Pages.pageOf(s, a)); Navigator.pop(c); }, child: const Text('حفظ')),
          ],
        ),
      ),
    );
  }

  Future<void> _customGoal() async {
    final t = TextEditingController(text: '${context.quran.wGoal}');
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('الورد اليومي (صفحات)'),
        content: TextField(controller: t, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.tr('عدد الصفحات'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          FilledButton(onPressed: () { final n = int.tryParse(t.text); if (n != null) context.quran.wSetGoal(n); Navigator.pop(c); }, child: const Text('حفظ')),
        ],
      ),
    );
  }

  String _fmt(int m) => TimeOfDay(hour: m ~/ 60, minute: m % 60).format(context);

  Widget _title(String t) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(t, style: TextStyle(color: context.pal.g, fontWeight: FontWeight.bold, fontSize: 16)));

  @override
  Widget build(BuildContext context) {
    context.watch<QuranWirdViewModel>();
    context.watch<SettingsViewModel>();
    return ListenableBuilder(
      listenable: context.quran,
      builder: (context, _) {
        if (!ready || !Pages.ok) {
          const spin = Center(child: CircularProgressIndicator());
          return widget.embedded ? spin : Scaffold(appBar: gradientAppBar(context, 'ورد القرآن'), body: spin);
        }
        final today = context.quran.wToday(), goal = context.quran.wGoal, pos = context.quran.wPos;
        final done = today >= goal;
        final startToday = _wrap(pos - today);
        final endToday = _wrap(startToday + goal - 1);
        final daysLeft = ((604 - (pos - 1)) / goal).ceil();
        final week = [for (var i = 6; i >= 0; i--) DateTime.now().subtract(Duration(days: i))];
        final maxW = week.map((d) => context.quran.wToday(d)).fold<int>(goal, (m, e) => e > m ? e : m);

        final list = ListView(padding: const EdgeInsets.all(12), children: [
            Panel(
              child: Column(children: [
                Row(children: [
                  SizedBox(
                    width: 74, height: 74,
                    child: Stack(alignment: Alignment.center, children: [
                      CircularProgressIndicator(
                        value: (today / goal).clamp(0, 1).toDouble(), strokeWidth: 8,
                        color: done ? doneGreen : context.pal.gold, backgroundColor: context.pal.bd,
                      ),
                      Text(done ? '✓' : '$today/$goal', style: TextStyle(fontWeight: FontWeight.bold, fontSize: done ? 26 : 16, color: done ? doneGreen : context.pal.tx)),
                    ]),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(done ? 'أتممت ورد اليوم، تقبّل الله' : 'ورد اليوم: $goal ${goal == 1 ? 'صفحة' : 'صفحات'}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 4),
                      muted(context, 'من صفحة $startToday (${Pages.startLabel(startToday)})\nإلى صفحة $endToday'),
                    ]),
                  ),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  IconButton.outlined(onPressed: today > 0 ? () => context.quran.wAdd(-1) : null, icon: const Icon(Icons.remove)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: done ? null : () { HapticFeedback.mediumImpact(); context.quran.wAdd(goal - today); },
                      icon: const Icon(Icons.check), label: const Text('قرأت ورد اليوم'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(onPressed: () { HapticFeedback.selectionClick(); context.quran.wAdd(1); }, icon: const Icon(Icons.add)),
                ]),
                const SizedBox(height: 6),
                muted(context, '+ تضيف صفحة، و − تطرح صفحة. يتحرك موضعك تلقائيًا.', size: 12),
              ]),
            ),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _title('موضعك في المصحف'),
                Row(children: [
                  Expanded(child: Text('صفحة $pos • الجزء ${Pages.juz(pos)}\n${Pages.startLabel(pos)}', style: const TextStyle(height: 1.6))),
                  FilledButton.tonal(onPressed: _setPos, child: const Text('تغيير')),
                ]),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(value: (pos - 1) / 604, minHeight: 8, color: context.pal.gold, backgroundColor: context.pal.bd),
                ),
                const SizedBox(height: 6),
                muted(context, 'الختمة الحالية: ${((pos - 1) / 604 * 100).round()}%  •  ختمات مكتملة: ${context.quran.wKhatmas}'),
                muted(context, 'تنتهي الختمة بعد نحو $daysLeft يوم بهذا الورد.'),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WirdReader())),
                    icon: const Icon(Icons.menu_book), label: Text('اقرأ صفحة $pos'),
                  ),
                ),
              ]),
            ),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _title('الورد اليومي'),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  for (final g in [1, 2, 4, 5, 10, 20])
                    ChoiceChip(
                      label: Text('$g ${g == 1 ? 'صفحة' : 'صفحات'}'), selected: goal == g, selectedColor: context.pal.g, showCheckmark: false,
                      labelStyle: TextStyle(color: goal == g ? context.pal.on : context.pal.tx), onSelected: (_) => context.quran.wSetGoal(g),
                    ),
                  ActionChip(label: const Text('غير ذلك'), onPressed: _customGoal),
                ]),
                const SizedBox(height: 10),
                muted(context, 'أو احسبه من مدة الختمة:'),
                const SizedBox(height: 4),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  for (final d in [7, 15, 30, 60, 90, 180])
                    ActionChip(label: Text('ختمة في $d يوم'), onPressed: () => context.quran.wSetGoal((604 / d).ceil())),
                ]),
              ]),
            ),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: _title('قفل الشاشة وقت الورد')),
                  Switch(value: context.quran.wLock, onChanged: (v) { context.quran.wLock = v; context.settings.settingsChanged(); }),
                ]),
                muted(context, 'في الوقت المحدد تظهر شاشة المصحف فوق كل شيء (بعد فتح القفل)، ولا تُغلق حتى تُنهي ورد اليوم.', size: 12),
                if (context.quran.wLock) ...[
                  const SizedBox(height: 10),
                  Row(children: [
                    const Text('يبدأ الساعة: '),
                    OutlinedButton(
                      onPressed: () async {
                        final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: context.quran.wStart ~/ 60, minute: context.quran.wStart % 60));
                        if (t != null) { context.quran.wStart = t.hour * 60 + t.minute; context.settings.settingsChanged(); }
                      },
                      child: Text(_fmt(context.quran.wStart)),
                    ),
                    const SizedBox(width: 8),
                    muted(context, 'إلى ${_fmt((context.quran.wStart + context.quran.wDur) % 1440)}'),
                  ]),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    for (final m in [5, 10, 15, 20, 30, 45])
                      ChoiceChip(
                        label: Text('$m د'), selected: context.quran.wDur == m, selectedColor: context.pal.g, showCheckmark: false,
                        labelStyle: TextStyle(color: context.quran.wDur == m ? context.pal.on : context.pal.tx),
                        onSelected: (_) { context.quran.wDur = m; context.settings.settingsChanged(); },
                      ),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: Text(context.quran.wUntil ? 'يبقى القفل حتى أُنهي الورد (حتى بعد انتهاء الفترة)' : 'ينتهي القفل بنهاية الفترة', style: const TextStyle(fontSize: 13))),
                    Switch(value: context.quran.wUntil, onChanged: (v) { context.quran.wUntil = v; context.settings.settingsChanged(); }),
                  ]),
                  Row(children: [
                    const Expanded(child: Text('السماح بزر «تخطي اليوم»', style: TextStyle(fontSize: 13))),
                    Switch(value: context.quran.wSkip, onChanged: (v) { context.quran.wSkip = v; context.settings.settingsChanged(); }),
                  ]),
                  muted(context, 'زر «أتممت الصفحة» يتفعّل بعد النزول لآخر الصفحة. ولأمانك: يُرفع القفل تلقائيًا بعد ساعة كحد أقصى.', size: 12),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final ok = await context.read<PlatformFeatures>().testWird();
                      if (!ok && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('امنح صلاحية «الظهور فوق التطبيقات» من الإعدادات أولًا')));
                      }
                    },
                    icon: const Icon(Icons.play_arrow), label: const Text('جرّب شاشة الورد الآن'),
                  ),
                ],
              ]),
            ),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _title('آخر 7 أيام'),
                SizedBox(
                  height: 90,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    for (final d in week)
                      Expanded(
                        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                          Text('${context.quran.wToday(d)}', style: const TextStyle(fontSize: 11)),
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            height: 4 + 56.0 * context.quran.wToday(d) / maxW,
                            decoration: BoxDecoration(color: context.quran.wToday(d) >= goal ? doneGreen : context.pal.gold, borderRadius: BorderRadius.circular(4)),
                          ),
                          const SizedBox(height: 2),
                          Text('${d.day}', style: TextStyle(fontSize: 11, color: context.pal.mu)),
                        ]),
                      ),
                  ]),
                ),
              ]),
            ),
        ]);
        return widget.embedded ? list : Scaffold(appBar: gradientAppBar(context, 'ورد القرآن'), body: list);
      },
    );
  }
}

/// قارئ صفحة المصحف الحالية (من نص assets/quran.json).
class WirdReader extends StatefulWidget {
  final int? startPage;
  const WirdReader({super.key, this.startPage});
  @override
  State<WirdReader> createState() => _WirdReaderState();
}

class _WirdReaderState extends State<WirdReader> {
  late int page = widget.startPage ?? context.quran.wPos;

  @override
  Widget build(BuildContext context) {
    context.watch<QuranWirdViewModel>();
    context.watch<SettingsViewModel>();
    final ay = Pages.ayahs(page);
    final spans = <InlineSpan>[];
    int? cur;
    for (final (s, a) in ay) {
      if (cur != s && a == 1) {
        spans.add(WidgetSpan(
          child: Container(
            width: double.infinity, margin: const EdgeInsets.symmetric(vertical: 8), padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: context.pal.g.withValues(alpha: .12), borderRadius: BorderRadius.circular(8), border: Border.all(color: context.pal.gold)),
            child: Text('سورة ${surahNames[s - 1]}', textAlign: TextAlign.center, style: TextStyle(color: context.pal.g, fontWeight: FontWeight.bold, fontSize: 18)),
          ),
        ));
      }
      cur = s;
      spans.add(TextSpan(text: '${Quran.text(s, a) ?? ''} '));
      spans.add(TextSpan(text: '﴿$a﴾ ', style: TextStyle(color: context.pal.gold, fontSize: 18)));
    }
    return Scaffold(
      appBar: gradientAppBar(context, 'صفحة $page • الجزء ${Pages.juz(page)}'),
      body: Column(children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Text.rich(TextSpan(children: spans), textAlign: TextAlign.justify, style: TextStyle(fontSize: 24, height: 2.2, color: context.pal.tx)),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              IconButton.outlined(onPressed: page > 1 ? () => setState(() => page--) : null, icon: const Icon(Icons.chevron_right)),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    if (page == context.quran.wPos) context.quran.wAdd(1);
                    setState(() => page = page >= 604 ? 1 : page + 1);
                  },
                  icon: const Icon(Icons.check), label: const Text('أتممت الصفحة'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(onPressed: page < 604 ? () => setState(() => page++) : null, icon: const Icon(Icons.chevron_left)),
            ]),
          ),
        ),
      ]),
    );
  }
}
