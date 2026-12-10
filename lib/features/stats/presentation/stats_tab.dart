import 'package:azkar/app/context_ext.dart';
import 'package:azkar/features/dhikr/presentation/items_view_model.dart';
import 'package:azkar/features/habits/presentation/habits_view_model.dart';
import 'package:azkar/features/wird/presentation/dua_wird_view_model.dart';
import 'package:azkar/features/wird/presentation/quran_wird_view_model.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:azkar/core/l10n/l10n.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/core/ui/ui.dart';

class StatsTab extends StatelessWidget {
  const StatsTab({super.key});
  static const wd = ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];

  Future<void> _manual(BuildContext context) async {
    final t = TextEditingController(text: context.items.items.isNotEmpty ? context.items.items.first.text : '');
    final n = TextEditingController(text: '100');
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('إضافة تسبيح يدوي'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: 6, children: [
              for (final i in context.items.items.take(8))
                ActionChip(label: Text(i.text.length > 18 ? '${i.text.substring(0, 18)}…' : i.text), onPressed: () => t.text = i.text),
            ]),
            TextField(controller: t, decoration: InputDecoration(labelText: context.tr('الذكر')), maxLines: null),
            TextField(controller: n, decoration: InputDecoration(labelText: context.tr('العدد')), keyboardType: TextInputType.number),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              final k = int.tryParse(n.text) ?? 0;
              if (k > 0) context.items.record(t.text.trim().isEmpty ? 'ذكر' : t.text.trim(), k, 'manual');
              Navigator.pop(c);
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  static final ValueNotifier<int> range = ValueNotifier(7);

  Widget _bars(BuildContext context, List<num> v, num mx, int n, List<DateTime> days, Color Function(num, int) col, {bool nums = true}) {
    return SizedBox(
      height: 120,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < n; i++)
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              SizedBox(height: 14, child: Text(nums && n <= 7 && v[i] > 0 ? '${v[i].round()}' : '', style: const TextStyle(fontSize: 10), overflow: TextOverflow.clip)),
              Container(
                margin: EdgeInsets.symmetric(horizontal: n > 7 ? 1 : 4),
                height: v[i] > 0 ? (4 + v[i] / mx * 76).toDouble() : 2,
                decoration: BoxDecoration(borderRadius: const BorderRadius.vertical(top: Radius.circular(4)), color: col(v[i], i)),
              ),
              SizedBox(
                height: 14,
                child: Text(
                  n <= 7 ? wd[days[i].weekday - 1] : (days[i].day % 5 == 0 || days[i].day == 1 ? '${days[i].day}' : ''),
                  style: TextStyle(fontSize: 10, color: context.pal.mu), overflow: TextOverflow.clip,
                ),
              ),
            ]),
          ),
      ]),
    );
  }

  Widget _box(BuildContext context, String t, String v, String s) => Expanded(
        child: Panel(
          margin: const EdgeInsets.all(3),
          child: Column(children: [
            muted(context, t, size: 12),
            Text(v, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: context.pal.g)),
            muted(context, s, size: 11),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    context.watch<DuaWirdViewModel>();
    context.watch<HabitsViewModel>();
    context.watch<ItemsViewModel>();
    context.watch<QuranWirdViewModel>();
    return ListenableBuilder(
      listenable: Listenable.merge([context.items.log, range]),
      builder: (context, _) {
        final n = range.value;
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final days = [for (var i = n - 1; i >= 0; i--) today.subtract(Duration(days: i))];
        final since = days.first.millisecondsSinceEpoch;
        final until = today.add(const Duration(days: 1)).millisecondsSinceEpoch;
        final inR = context.items.hist.where((h) => h.ts >= since && h.ts < until && h.src != 'dua').toList();
        final sums = <num>[
          for (final d in days)
            inR.where((h) => h.ts >= d.millisecondsSinceEpoch && h.ts < d.add(const Duration(days: 1)).millisecondsSinceEpoch).fold(0, (s, h) => s + h.count)
        ];
        final total = sums.fold<num>(0, (a, b) => a + b);
        final by = <String, int>{};
        for (final h in inR) {
          by[h.text] = (by[h.text] ?? 0) + h.count;
        }
        final rows = (by.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(8).toList();
        final wp = <num>[for (final d in days) context.quran.wToday(d)];
        final wsum = wp.fold<num>(0, (a, b) => a + b);
        final duas = days.fold<int>(0, (s, d) => s + context.duaWird.duasOn(d));
        double ratio(DateTime d) {
          var t = 0, k = 0;
          for (final g in ['azkar', 'worship']) {
            for (final h in context.habits.habitsOf(g)) {
              if (h.appliesOn(d)) {
                t++;
                if (context.habits.hDone(h.id, d)) k++;
              }
            }
          }
          return t == 0 ? 0 : k / t;
        }
        final hr = <num>[for (final d in days) (ratio(d) * 100).round()];
        final havg = (hr.fold<num>(0, (a, b) => a + b) / n).round();
        final top = <(String, int)>[
          for (final g in ['azkar', 'worship']) for (final h in context.habits.habitsOf(g)) (h.name, context.habits.streak(h)),
        ].where((e) => e.$2 > 0).toList()..sort((a, b) => b.$2.compareTo(a.$2));

        return ListView(padding: const EdgeInsets.all(12), children: [
          Row(children: [
            for (final e in [(7, 'آخر 7 أيام'), (30, 'آخر 30 يوم')])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: ChoiceChip(
                    label: SizedBox(width: double.infinity, child: Text(e.$2, textAlign: TextAlign.center)),
                    selected: n == e.$1, selectedColor: context.pal.g, showCheckmark: false,
                    labelStyle: TextStyle(color: n == e.$1 ? context.pal.on : context.pal.tx),
                    onSelected: (_) => range.value = e.$1,
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            _box(context, 'التسبيح', '${total.round()}', 'متوسط ${(total / n).round()} يوميًا'),
            _box(context, 'صفحات الورد', '${wsum.round()}', 'ختمات: ${context.quran.wKhatmas}'),
          ]),
          Row(children: [
            _box(context, 'إنجاز العادات', '$havg%', 'متوسط يومي'),
            _box(context, 'أدعية مقروءة', '$duas', ''),
          ]),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('التسبيح يوميًا', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              _bars(context, sums, sums.fold<num>(1, (m, v) => v > m ? v : m), n, days, (v, i) => context.pal.g),
            ]),
          ),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('ورد القرآن (صفحات)', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              _bars(context, wp, wp.fold<num>(context.quran.wGoal, (m, v) => v > m ? v : m), n, days, (v, i) => v >= context.quran.wGoal ? doneGreen : context.pal.gold),
              muted(context, 'الأخضر = تحقق الهدف (${context.quran.wGoal} صفحة)', size: 12),
            ]),
          ),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('إنجاز العادات يوميًا', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              _bars(context, hr, 100, n, days, (v, i) => v >= 100 ? doneGreen : (v > 0 ? context.pal.gold : context.pal.bd), nums: false),
            ]),
          ),
          if (top.isNotEmpty)
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('أطول سلاسل 🔥', style: TextStyle(fontWeight: FontWeight.bold)),
                for (final t in top.take(5))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(children: [Expanded(child: Text(t.$1)), Text('${t.$2} يوم', style: const TextStyle(fontWeight: FontWeight.bold))]),
                  ),
              ]),
            ),
          FilledButton.icon(onPressed: () => _manual(context), icon: const Icon(Icons.add), label: const Text('إضافة تسبيح من خارج التطبيق')),
          const Padding(padding: EdgeInsets.only(top: 14, bottom: 4), child: Text('أكثر الأذكار تكرارًا', style: TextStyle(fontWeight: FontWeight.bold))),
          if (rows.isEmpty) muted(context, 'لا توجد بيانات بعد.'),
          for (final r in rows)
            Panel(child: Row(children: [
              Expanded(child: Text(r.key, style: const TextStyle(fontSize: 16, height: 1.6))),
              Text('${r.value}', style: const TextStyle(fontWeight: FontWeight.bold)),
            ])),
          const SizedBox(height: 10),
          OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFB3261E)),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('مسح إحصائيات التسبيح؟'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
                    FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('مسح')),
                  ],
                ),
              );
              if (ok == true) { context.items.hist.clear(); context.items.change(); }
            },
            child: const Text('مسح إحصائيات التسبيح'),
          ),
        ]);
      },
    );
  }
}

// ---------------------------------------------------------------- الإعدادات
