import 'package:azkar/app/context_ext.dart';
import 'package:azkar/features/wird/presentation/quran_wird_view_model.dart';
import 'package:provider/provider.dart';
import 'package:azkar/data/models/static_data.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/data/models/pages.dart';
import 'package:azkar/data/models/productivity_models.dart';
import 'package:azkar/features/prayer_wird/presentation/prayer_wird_page.dart';
import 'package:azkar/features/reading_wird/data/reading_vm.dart';
import 'package:azkar/features/reading_wird/presentation/reading_wird_page.dart';
import 'package:azkar/features/tasks/presentation/productivity_view_model.dart';
import 'package:azkar/core/ui/ui.dart';
import 'package:azkar/features/wird/presentation/wird_view.dart';

/// تبويب "الخطط" داخل الورد: خطة ختمة، توزيع على الصلوات، حفظ ومراجعة، أوراد ثابتة، وخريطة 28 يومًا.
String _readingSub(BuildContext context, String k) {
  final r = context.read<ReadingVm>().plans[k];
  if (r == null) return k == 'tafsir' ? 'اقرأ تفسير القرآن عددًا من الآيات كل يوم' : 'اقرأ رياض الصالحين عددًا من الأحاديث كل يوم';
  if (k == 'tafsir') {
    final (s, a) = ayahAt(r.pos.round());
    return 'سورة ${surahNames[s - 1]} • آية $a';
  }
  return 'حديث ${r.pos.round()} من ${r.total.round()}';
}

class PlansView extends StatefulWidget {
  const PlansView({super.key});
  @override
  State<PlansView> createState() => _PlansViewState();
}

class _PlansViewState extends State<PlansView> {
  final days = TextEditingController();
  @override
  void dispose() {
    days.dispose();
    super.dispose();
  }

  Widget _title(String t) => Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(t, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)));

  Widget _check(bool on, VoidCallback f, Color c) => GestureDetector(
        onTap: f,
        child: Container(
          width: 26, height: 26,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c, width: 2), color: on ? c : null),
          child: on ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    context.watch<QuranWirdViewModel>();
    return ListenableBuilder(
      listenable: Listenable.merge([context.quran, context.read<Prod>(), context.read<ReadingVm>()]),
      builder: (context, _) {
        final T = todayK(), g = context.quran.wGoal, st = context.read<Prod>().planStat();
        final por = context.read<Prod>().portions();
        var off = 0;
        final before = context.quran.wPos - context.quran.wToday();
        final dow = jsDay(DateTime.now());
        final fx = fixedWird.where((f) => context.read<Prod>().fixedOn.contains(f.$1) && (f.$4 == null || f.$4!.contains(dow))).toList();
        return ListView(padding: const EdgeInsets.all(12), children: [
          // ---- خطة الختمة ----
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _title('🎯 خطة الختمة'),
              if (st != null) ...[
                muted(context, st['done'] == true ? '🎉 أتممت الخطة! تقبّل الله' : 'ختمة في ${context.read<Prod>().plan!['days']} يوم • ${context.read<Prod>().plan!['g']} صفحة يوميًا (~${((context.read<Prod>().plan!['g'] as num) / 20).toStringAsFixed(1)} جزء)'),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: ((st['tot'] as int) / 604).clamp(0.0, 1.0).toDouble(), minHeight: 8, color: st['done'] == true ? doneGreen : context.pal.gold, backgroundColor: context.pal.bd),
                const SizedBox(height: 6),
                muted(context, 'قرأت ${(st['tot'] as int).clamp(0, 604)} من 604 • ينتهي ${dueLabel(st['end'] as String)}'),
                if (st['done'] != true)
                  Container(
                    margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: context.pal.g.withValues(alpha: .10), borderRadius: BorderRadius.circular(12)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text((st['diff'] as int) >= 0 ? '✅ أنت متقدّم أو مطابق للخطة (${st['diff']} صفحة زيادة).' : '⚠️ متأخر ${-(st['diff'] as int)} صفحة عن الخطة. لتلحق: ${st['need']} صفحة يوميًا خلال ${st['left']} يوم.'),
                      if (st['need'] != g) TextButton(onPressed: () => context.quran.wSetGoal((st['need'] as int).clamp(1, 604).toInt()), child: Text('اعتمد ${st['need']} هدفًا لليوم')),
                    ]),
                  ),
                TextButton(onPressed: context.read<Prod>().planCancel, child: const Text('إلغاء الخطة')),
              ] else
                muted(context, 'اختر مدة الختمة وسأحسب لك الورد اليومي.'),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final p in planPresets)
                  SizedBox(
                    width: (MediaQuery.of(context).size.width - 70) / 2,
                    child: OutlinedButton(onPressed: () => context.read<Prod>().planSet(p.$2), child: Column(children: [Text(p.$1, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)), muted(context, '${(604 / p.$2).ceil()} ص/يوم', size: 11)])),
                  ),
              ]),
              Row(children: [
                Expanded(child: TextField(controller: days, keyboardType: TextInputType.number, decoration: InputDecoration(hintText: context.tr('أو عدد الأيام'), isDense: true))),
                const SizedBox(width: 8),
                OutlinedButton(onPressed: () { final n = int.tryParse(days.text) ?? 0; if (n > 0) context.read<Prod>().planSet(n); }, child: const Text('حدّد')),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () async {
                    final d = await showDatePicker(context: context, initialDate: DateTime.now().add(const Duration(days: 30)), firstDate: DateTime.now().add(const Duration(days: 1)), lastDate: DateTime(2100));
                    if (d != null) context.read<Prod>().planSet(d.difference(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day)).inDays);
                  },
                  child: const Text('حتى تاريخ'),
                ),
              ]),
              const SizedBox(height: 4),
              muted(context, 'الصفحة ≈ 2.5 دقيقة بقراءة مرتّلة، فورد $g صفحة ≈ ${(g * 2.5).round()} دقيقة.', size: 11),
            ]),
          ),
          Panel(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Text('🕌', style: TextStyle(fontSize: 28)),
              title: const Text('ورد الصلوات (مراجعة آيات • حفظ • أذكار)', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('اربط أي ورد أو مراجعة أو عادة بوقت صلاة، قبلها أو بعدها، مع تذكير'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrayerWirdPage())),
            ),
          ),
          for (final k in const ['tafsir', 'riyad'])
            Panel(
              child: ListTile(
                leading: Icon(k == 'tafsir' ? Icons.menu_book : Icons.auto_stories, color: context.pal.g),
                title: Text(readingKinds[k]!, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(_readingSub(context, k)),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReadingWirdPage(k))),
              ),
            ),
          // ---- التوزيع على الصلوات ----
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: _title('🕌 توزيع الورد على الصلوات')), Switch(value: context.read<Prod>().splitOn, onChanged: (v) { context.read<Prod>().splitOn = v; context.read<Prod>().change(); })]),
              if (!context.read<Prod>().splitOn)
                muted(context, 'قسّم ورد اليوم على الصلوات التي تختارها، مع تحديد الصفحات لكل وقت.')
              else ...[
                Wrap(spacing: 6, children: [for (final s in prayerSlots) FilterChip(label: Text(s.$2), selected: context.read<Prod>().splitSlots.contains(s.$1), onSelected: (_) => context.read<Prod>().splitSlot(s.$1))]),
                for (final p in por)
                  Builder(builder: (_) {
                    final dn = (context.read<Prod>().splitDone[T] ?? const []).contains(p.$1);
                    final s0 = ((before + off - 1) % 604 + 604) % 604 + 1, e0 = ((before + off + p.$2 - 2) % 604 + 604) % 604 + 1;
                    off += p.$2;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(children: [
                        _check(dn, () => context.read<Prod>().splitToggle(p.$1, p.$2), context.pal.gold),
                        const SizedBox(width: 10),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('بعد ${prayerSlots.firstWhere((x) => x.$1 == p.$1).$2}', style: const TextStyle(fontWeight: FontWeight.bold)), muted(context, '${p.$2} ص • من $s0${p.$2 > 1 ? ' إلى $e0' : ''}', size: 12)])),
                      ]),
                    );
                  }),
                muted(context, 'الاختيار يضيف الصفحات لورد اليوم تلقائيًا (الورد اليومي $g ص).', size: 11),
              ],
            ]),
          ),
          // ---- الحفظ والمراجعة ----
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _title('📚 أوراد الحفظ والمراجعة'),
              if (context.read<Prod>().tracks.isEmpty) muted(context, 'أضف خطة حفظ (جديد) أو مراجعة (المحفوظ) بمقدار يومي، وسيتحرك المقطع تلقائيًا.'),
              for (final k in context.read<Prod>().tracks) _trackCard(k, T),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: () => _addTrack('hifz'), child: const Text('+ خطة حفظ'))),
                const SizedBox(width: 8),
                Expanded(child: OutlinedButton(onPressed: () => _addTrack('review'), child: const Text('+ خطة مراجعة'))),
              ]),
            ]),
          ),
          // ---- أوراد ثابتة ----
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _title('🌙 أوراد ثابتة (سنن وأذكار قرآنية)'),
              if (fx.isEmpty) muted(context, 'لا أوراد لليوم.'),
              for (final f in fx)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    _check((context.read<Prod>().fixedDone[T] ?? const []).contains(f.$1), () => context.read<Prod>().fixedToggle(f.$1), doneGreen),
                    const SizedBox(width: 8),
                    Text(f.$5, style: const TextStyle(fontSize: 20)),
                    const SizedBox(width: 8),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(f.$2, style: const TextStyle(fontWeight: FontWeight.bold)), muted(context, '${f.$3} • 🔥 ${context.read<Prod>().fixedStreak(f.$1, f.$4)}', size: 12)])),
                    if (f.$6 > 0) OutlinedButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WirdReader(startPage: Pages.pageOf(f.$6, 1)))), child: const Text('اقرأ')),
                  ]),
                ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero, title: muted(context, 'اختيار الأوراد المعروضة'),
                children: [for (final f in fixedWird) SwitchListTile(contentPadding: EdgeInsets.zero, title: Text('${f.$5} ${f.$2}'), subtitle: Text(f.$3), value: context.read<Prod>().fixedOn.contains(f.$1), onChanged: (_) => context.read<Prod>().fixedSet(f.$1))],
              ),
            ]),
          ),
          // ---- خريطة 28 يومًا ----
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _title('آخر 28 يومًا'),
              GridView.count(
                crossAxisCount: 14, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 4, crossAxisSpacing: 4,
                children: [
                  for (var i = 0; i < 28; i++)
                    Builder(builder: (_) {
                      final v = context.quran.wDays[addK(T, i - 27)] ?? 0;
                      return Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(5), color: v >= g ? doneGreen : v > 0 ? Color.lerp(context.pal.bd, context.pal.gold, .55) : context.pal.bd));
                    }),
                ],
              ),
              const SizedBox(height: 6),
              muted(context, 'أخضر = تحقق هدف اليوم • ذهبي = قرأت جزءًا', size: 11),
            ]),
          ),
        ]);
      },
    );
  }

  Widget _trackCard(Track k, String T) {
    final dn = (k.days[T] ?? 0) >= k.goal;
    final pr = ((k.pos - k.from) / (k.to - k.from + 1) * 100).clamp(0.0, 100.0).toDouble();
    final left = ((k.to + 1 - k.pos) / k.goal).ceil();
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6), padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(border: Border.all(color: context.pal.bd), borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Chip(label: Text(k.kind == 'hifz' ? 'حفظ' : 'مراجعة')),
          const SizedBox(width: 8),
          Expanded(child: Text(k.name, style: const TextStyle(fontWeight: FontWeight.bold))),
          IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => context.read<Prod>().deleteTrack(k)),
        ]),
        muted(context, '${gLabel(k.goal)} يوميًا • ${k.from}–${k.to}${k.kind == 'review' ? ' • دورات: ${k.cyc}' : ''}', size: 12),
        const SizedBox(height: 6),
        LinearProgressIndicator(value: pr / 100, minHeight: 7, color: pr >= 100 ? doneGreen : context.pal.gold, backgroundColor: context.pal.bd),
        const SizedBox(height: 6),
        Text(context.read<Prod>().trackRange(k)),
        if (k.kind == 'hifz' && k.pos <= k.to) muted(context, 'يكتمل بعد نحو $left يوم', size: 12),
        const SizedBox(height: 6),
        Row(children: [
          IconButton.outlined(onPressed: () => context.read<Prod>().trackStep(k, -1), icon: const Icon(Icons.remove)),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              style: dn ? FilledButton.styleFrom(backgroundColor: doneGreen) : null,
              onPressed: k.kind == 'hifz' && k.pos > k.to ? null : () => context.read<Prod>().trackStep(k, 1),
              icon: const Icon(Icons.check), label: Text(dn ? 'تم ورد اليوم (+ المزيد)' : 'تم ورد اليوم'),
            ),
          ),
        ]),
      ]),
    );
  }

  Future<void> _addTrack(String kind) async {
    final name = TextEditingController();
    var a = kind == 'hifz' ? 78 : 1, b = 114;
    var goal = kind == 'hifz' ? .25 : 1.0;
    final goals = kind == 'hifz' ? [.25, .5, 1.0, 2.0] : [1.0, 2.0, 5.0, 10.0, 20.0];
    await showDialog(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, set) {
        List<DropdownMenuItem<int>> surahs() => [for (var i = 0; i < 114; i++) DropdownMenuItem(value: i + 1, child: Text('${i + 1}. ${surahNames[i]}'))];
        return AlertDialog(
          title: Text(kind == 'hifz' ? 'خطة حفظ جديدة' : 'خطة مراجعة جديدة'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, decoration: InputDecoration(labelText: context.tr('الاسم'), hintText: kind == 'hifz' ? 'حفظ جزء عمّ' : 'مراجعة المحفوظ')),
              DropdownButtonFormField<int>(value: a, isExpanded: true, decoration: InputDecoration(labelText: context.tr('من سورة')), items: surahs(), onChanged: (v) => set(() => a = v ?? a)),
              DropdownButtonFormField<int>(value: b, isExpanded: true, decoration: InputDecoration(labelText: context.tr('إلى سورة')), items: surahs(), onChanged: (v) => set(() => b = v ?? b)),
              DropdownButtonFormField<double>(value: goal, decoration: InputDecoration(labelText: context.tr('المقدار اليومي')), items: [for (final g in goals) DropdownMenuItem(value: g, child: Text(gLabel(g)))], onChanged: (v) => set(() => goal = v ?? goal)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () async {
                if (b < a) return;
                await context.read<Prod>().addTrack(kind, name.text.trim(), a, b, goal);
                if (c.mounted) Navigator.pop(c);
              },
              child: const Text('إضافة'),
            ),
          ],
        );
      }),
    );
  }
}
