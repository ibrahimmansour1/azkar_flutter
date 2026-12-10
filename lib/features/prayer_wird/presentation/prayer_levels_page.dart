import 'package:provider/provider.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/features/prayer_times/domain/prayer_models.dart';
import 'package:azkar/features/prayer_times/presentation/prayer_view_model.dart';
import 'package:azkar/features/prayer_wird/data/prayer_levels_vm.dart';
import 'package:azkar/features/prayer_wird/data/prayer_wird_vm.dart';
import 'package:azkar/features/prayer_wird/domain/prayer_levels.dart';
import 'package:azkar/core/ui/ui.dart';

String _hm(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'ص' : 'م'}';
}

Widget _bar(BuildContext context, double v) => ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: v.clamp(0, 1), minHeight: 8, color: context.pal.gold, backgroundColor: context.pal.bd));

/// تبويب «الصلوات»: حالة كل صلاة، الفضل، والخشوع.
class LevelsTab extends StatelessWidget {
  const LevelsTab({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([context.read<PrayerLevelsVm>(), context.read<PrayerTimesViewModel>()]),
      builder: (context, _) {
        return ListView(padding: const EdgeInsets.all(12), children: [
          _hero(context, ),
          for (final p in wirdPrayers) _prayer(context, p.$1, p.$2, context.read<PrayerTimesViewModel>().today?.times[Prayer.values.byName(p.$1)]),
          const SizedBox(height: 60),
        ]);
      },
    );
  }

  Widget _hero(BuildContext context) {
    final kh = context.read<PrayerLevelsVm>().khushooAvg;
    Widget stat(String v, String l) => Expanded(child: Column(children: [
          Text(v, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20)),
          Text(l, style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ]));
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), gradient: LinearGradient(colors: [context.pal.g, context.pal.gd])),
      child: Row(children: [
        SizedBox(
          width: 88, height: 88,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox.expand(child: CircularProgressIndicator(value: context.read<PrayerLevelsVm>().prayedCount / 5, strokeWidth: 8, strokeCap: StrokeCap.round, color: context.pal.gold, backgroundColor: Colors.white24)),
            Text('${context.read<PrayerLevelsVm>().prayedCount}/5', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 22)),
          ]),
        ),
        const SizedBox(width: 16),
        stat('${context.read<PrayerLevelsVm>().jamaaCount}', 'في جماعة'),
        stat(kh == 0 ? '–' : kh.toStringAsFixed(1), 'متوسط الخشوع'),
        stat('${context.read<PrayerLevelsVm>().missedCount}', 'فاتتني'),
      ]),
    );
  }

  Widget _sec(BuildContext context, String t, [String? extra]) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 6),
        child: Row(children: [
          muted(context, t, size: 12),
          if (extra != null) Padding(padding: const EdgeInsetsDirectional.only(start: 8), child: Text(extra, style: TextStyle(color: context.pal.gold, fontWeight: FontWeight.bold, fontSize: 12))),
        ]),
      );

  Widget _prayer(BuildContext context, String id, String name, DateTime? at) {
    final st = context.read<PrayerLevelsVm>().status(id);
    final ok = context.read<PrayerLevelsVm>().prayed(id);
    final kv = context.read<PrayerLevelsVm>().khushoo(id);
    final cur = prayerStatuses.where((s) => s.$1 == st).firstOrNull;
    final accent = st == 0 ? context.pal.bd : ok ? context.pal.g : st == 3 ? const Color(0xFFD68910) : const Color(0xFFC0392B);
    final sun = rawatib.where((r) => r.$3 == id && r.$5).toList();
    final sd = sun.where((r) => context.read<PrayerLevelsVm>().v('rw.${r.$1}') > 0).length;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: context.pal.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.pal.bd),
        boxShadow: ok ? const [BoxShadow(color: Color(0x0F000000), blurRadius: 14, offset: Offset(0, 4))] : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        PositionedDirectional(start: 0, top: 0, bottom: 0, width: 5, child: ColoredBox(color: accent)),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(19, 14, 14, 14),
          child: _body(context, id, name, at, st, ok, kv, cur, accent, sun, sd),
        ),
      ]),
    );
  }

  Widget _body(BuildContext context, String id, String name, DateTime? at, int st, bool ok, int kv, (int, String, IconData)? cur, Color accent, List<(String, String, String, int, bool)> sun, int sd) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          const SizedBox(width: 10),
          if (at != null) muted(context, _hm(at), size: 12),
          const Spacer(),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: st == 0 ? context.pal.bg : accent, borderRadius: BorderRadius.circular(99), border: Border.all(color: accent)),
            child: Text(cur?.$2 ?? 'لم يُسجَّل', style: TextStyle(fontSize: 11.5, color: st == 0 ? context.pal.mu : Colors.white)),
          ),
        ]),
        _sec(context, 'الحالة'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in prayerStatuses)
            _chip(context, s.$2, st == s.$1, () => context.read<PrayerLevelsVm>().setStatus(id, s.$1), icon: s.$3, color: s.$1 == 2 ? const Color(0xFFC0392B) : s.$1 == 3 ? const Color(0xFFD68910) : null),
        ]),
        _sec(context, 'الفضل'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in prayerExtras) _chip(context, e.$2, context.read<PrayerLevelsVm>().v('$id.${e.$1}') > 0, () => context.read<PrayerLevelsVm>().toggleExtra(id, e.$1), icon: e.$1 == 'row1' ? Icons.looks_one_rounded : Icons.flare_rounded),
        ]),
        _sec(context, 'الخشوع', kv > 0 ? khushooLabels[kv - 1] : null),
        Opacity(
          opacity: ok ? 1 : .4,
          child: Row(children: [
            for (var n = 1; n <= 5; n++)
              Expanded(
                child: GestureDetector(
                  onTap: ok ? () => context.read<PrayerLevelsVm>().setKhushoo(id, n) : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 38,
                    margin: EdgeInsets.only(left: n == 5 ? 0 : 8),
                    decoration: BoxDecoration(
                      color: kv >= n ? context.pal.gold.withValues(alpha: .18) : context.pal.bg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: kv >= n ? context.pal.gold : context.pal.bd),
                    ),
                    alignment: Alignment.center,
                    child: AnimatedContainer(duration: const Duration(milliseconds: 200), width: kv >= n ? 15 : 12, height: kv >= n ? 15 : 12, decoration: BoxDecoration(shape: BoxShape.circle, color: kv >= n ? context.pal.gold : context.pal.bd)),
                  ),
                ),
              ),
          ]),
        ),
        if (st != 0 && !ok)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: muted(context, st == 3 ? 'القضاء عن عمدٍ يُخرجها من وقتها؛ تُب إلى الله وحافظ على الوقت بعد اليوم.' : 'صلِّها الآن ولا تؤجّلها — ثم اضغط «قضاء بدون عذر» بعد أن تؤديها.', size: 12),
          ),
        if (ok && sun.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 10), child: Text('السنن المؤكدة: $sd من ${sun.length}', style: TextStyle(color: context.pal.g, fontSize: 12))),
      ]);
  }

  Widget _chip(BuildContext context, String label, bool on, VoidCallback tap, {IconData? icon, Color? color}) {
    final c = color ?? context.pal.g;
    return GestureDetector(
      onTap: tap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(color: on ? c : context.pal.card, borderRadius: BorderRadius.circular(99), border: Border.all(color: on ? c : context.pal.bd)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 16, color: on ? Colors.white : context.pal.mu), const SizedBox(width: 6)],
          Text(label, style: TextStyle(fontSize: 13, color: on ? Colors.white : context.pal.tx)),
        ]),
      ),
    );
  }
}

/// تبويب «السنن»: الرواتب والضحى والوتر.
class SunnahTab extends StatelessWidget {
  const SunnahTab({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: context.read<PrayerLevelsVm>(),
      builder: (context, _) {
        final done = context.read<PrayerLevelsVm>().rawatibRak, total = context.read<PrayerLevelsVm>().rawatibTotal;
        return ListView(padding: const EdgeInsets.all(12), children: [
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('السنن الرواتب', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              muted(context, '«من صلّى اثنتي عشرة ركعة في يوم وليلة بُني له بيت في الجنة» — المؤكدة منها هي التي تُحسب في العادة.', size: 12),
              const SizedBox(height: 8),
              _bar(context, done / total),
              const SizedBox(height: 4),
              Text('$done من $total ركعة'),
              const SizedBox(height: 6),
              for (final r in rawatib)
                CheckboxListTile(
                  dense: true, contentPadding: EdgeInsets.zero,
                  value: context.read<PrayerLevelsVm>().v('rw.${r.$1}') > 0,
                  onChanged: (_) => context.read<PrayerLevelsVm>().toggle('rw.${r.$1}'),
                  title: Text(r.$2),
                  subtitle: r.$5 ? null : muted(context, 'نافلة غير مؤكدة', size: 11),
                ),
            ]),
          ),
          _count(context, 'صلاة الضحى', 'من ارتفاع الشمس قدر رمح حتى قبيل الظهر. اختر عدد الركعات:', 'duha', duhaOptions),
          _count(context, 'الوتر', 'آخر الليل أفضل، ولو خشيت ألا تقوم فأوتر قبل النوم. اختر ما أوترت به:', 'witr', witrOptions),
          const SizedBox(height: 60),
        ]);
      },
    );
  }

  Widget _count(BuildContext context, String title, String hint, String key, List<int> opts) {
    final cur = context.read<PrayerLevelsVm>().v(key);
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
          if (cur > 0) Icon(Icons.check_circle, color: context.pal.g),
        ]),
        muted(context, hint, size: 12),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final n in opts) ChoiceChip(label: Text('$n'), selected: cur == n, onSelected: (_) => context.read<PrayerLevelsVm>().set(key, cur == n ? 0 : n)),
        ]),
      ]),
    );
  }
}

/// تبويب «قيام الليل»: خطة قوية بخطواتها وتذكير قبل الفجر.
class QiyamTab extends StatelessWidget {
  const QiyamTab({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([context.read<PrayerLevelsVm>(), context.read<PrayerTimesViewModel>()]),
      builder: (context, _) {
        final pl = context.read<PrayerLevelsVm>().plan;
        final third = context.read<PrayerLevelsVm>().lastThird(context.read<PrayerTimesViewModel>().today, context.read<PrayerTimesViewModel>().tomorrow);
        return ListView(padding: const EdgeInsets.all(12), children: [
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('خطة قيام الليل', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                for (var i = 0; i < qiyamTiers.length; i++) ChoiceChip(label: Text(qiyamTiers[i].name), selected: context.read<PrayerLevelsVm>().tier == i, onSelected: (_) => context.read<PrayerLevelsVm>().setTier(i)),
              ]),
              const SizedBox(height: 6),
              muted(context, pl.desc, size: 12),
              if (third != null) ...[
                const SizedBox(height: 6),
                Row(children: [Icon(Icons.nightlight_round, size: 16, color: context.pal.gold), const SizedBox(width: 6), Text('الثلث الأخير يبدأ تقريبًا ${_hm(third)}')]),
              ],
              const SizedBox(height: 10),
              _bar(context, context.read<PrayerLevelsVm>().qiyamPercent / 100),
              const SizedBox(height: 4),
              Text('${context.read<PrayerLevelsVm>().qiyamPercent}%${context.read<PrayerLevelsVm>().qiyamDone ? ' — تقبّل الله قيامك ✓' : ''}'),
            ]),
          ),
          Panel(
            child: Column(children: [
              _step(context, 'الركعات', 'q.rak', pl.rak, 1),
              if (pl.pages > 0) _step(context, 'الصفحات المقروءة', 'q.pages', pl.pages, 1),
            ]),
          ),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('خطواتك', style: TextStyle(fontWeight: FontWeight.bold)),
              for (final i in pl.items)
                CheckboxListTile(dense: true, contentPadding: EdgeInsets.zero, value: context.read<PrayerLevelsVm>().v('q.i.${i.$1}') > 0, onChanged: (_) => context.read<PrayerLevelsVm>().toggle('q.i.${i.$1}'), title: Text(i.$2)),
            ]),
          ),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('ذكّرني بالقيام', style: TextStyle(fontWeight: FontWeight.bold)),
              muted(context, 'تنبيه قبل الفجر بـ ${pl.offset} دقيقة حسب خطة «${pl.name}» (يظهر في تبويب ربط الورد ويمكن تعديله).', size: 12),
              const SizedBox(height: 8),
              FilledButton.icon(
                icon: const Icon(Icons.alarm_add),
                label: const Text('فعّل التذكير'),
                onPressed: () async {
                  await context.read<PrayerLevelsVm>().addQiyamReminder();
                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم ضبط تذكير القيام')));
                },
              ),
            ]),
          ),
          const SizedBox(height: 60),
        ]);
      },
    );
  }

  Widget _step(BuildContext context, String label, String key, int target, int step) {
    final n = context.read<PrayerLevelsVm>().v(key);
    return Row(children: [
      Expanded(child: Text('$label ($n من $target)')),
      IconButton(icon: const Icon(Icons.remove_circle_outline), onPressed: n > 0 ? () => context.read<PrayerLevelsVm>().set(key, n - step) : null),
      IconButton(icon: Icon(Icons.add_circle, color: context.pal.g), onPressed: () => context.read<PrayerLevelsVm>().set(key, n + step)),
    ]);
  }
}
