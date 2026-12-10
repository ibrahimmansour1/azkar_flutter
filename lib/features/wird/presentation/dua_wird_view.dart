import 'package:azkar/app/context_ext.dart';
import 'package:azkar/features/wird/presentation/dua_wird_view_model.dart';
import 'package:provider/provider.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:azkar/core/l10n/l10n.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/data/models/library_data.dart';
import 'package:azkar/core/ui/ui.dart';
import 'package:azkar/features/wird/presentation/plans_view.dart';

/// ورد الأدعية: كل أدعية الملف (146 دعاء) بالترتيب، بهدف يومي وموضع وختمات.
class DuaWirdView extends StatelessWidget {
  const DuaWirdView({super.key});

  static List<(DuaSec, DuaItem)> get all => [
        for (final s in Library.duas) for (final i in s.items) (s, i),
      ];

  Widget _title(BuildContext context, String t) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(t, style: TextStyle(color: context.pal.g, fontWeight: FontWeight.bold, fontSize: 16)));

  @override
  Widget build(BuildContext context) {
    context.watch<DuaWirdViewModel>();
    return ListenableBuilder(
      listenable: context.duaWird,
      builder: (context, _) {
        context.duaWird.dwEnsureDeck();
        final list = all;
        final total = list.length;
        if (total == 0) return const Center(child: Text('لا توجد أدعية'));
        final byId = {for (final e in list) e.$2.id: e};
        final cur = byId[context.duaWird.dwDeck.first] ?? list.first;
        final remaining = context.duaWird.dwDeck.length;
        final readN = total - remaining;
        final today = context.duaWird.dwToday(), goal = context.duaWird.dwGoal;
        final done = today >= goal;
        final left = (remaining / goal).ceil();
        final week = [for (var i = 6; i >= 0; i--) DateTime.now().subtract(Duration(days: i))];
        final mx = week.map((d) => context.duaWird.dwToday(d)).fold<int>(goal, (m, e) => e > m ? e : m);

        return ListView(padding: const EdgeInsets.all(12), children: [
          Panel(
            child: Row(children: [
              SizedBox(
                width: 74, height: 74,
                child: Stack(alignment: Alignment.center, children: [
                  CircularProgressIndicator(value: (today / goal).clamp(0, 1).toDouble(), strokeWidth: 8, color: done ? doneGreen : context.pal.gold, backgroundColor: context.pal.bd),
                  Text(done ? '✓' : '$today/$goal', style: TextStyle(fontWeight: FontWeight.bold, fontSize: done ? 26 : 16, color: done ? doneGreen : context.pal.tx)),
                ]),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(done ? 'أتممت ورد الأدعية اليوم، تقبّل الله' : 'ورد اليوم: $goal ${goal == 1 ? 'دعاء' : 'أدعية'}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  muted(context, 'إجمالي الأدعية: $total  •  ختمات: ${context.duaWird.dwKhatmas}'),
                ]),
              ),
            ]),
          ),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Chip(label: Text(cur.$1.title)),
                const Spacer(),
                muted(context, '🎲 عشوائي • متبقي $remaining'),
              ]),
              const SizedBox(height: 8),
              Text(cur.$2.text, style: const TextStyle(fontSize: 21, height: 2)),
              if (cur.$2.ref.isNotEmpty) Text('[${cur.$2.ref}]', style: TextStyle(color: context.pal.gold, fontSize: 13)),
              if (cur.$2.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: muted(context, cur.$2.note, size: 12)),
              const SizedBox(height: 12),
              Row(children: [
                IconButton.outlined(onPressed: () => context.duaWird.dwSkip(), icon: const Icon(Icons.shuffle), tooltip: context.tr('دعاء آخر')),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () { HapticFeedback.mediumImpact(); context.duaWird.dwRead(cur.$2); },
                    icon: const Icon(Icons.check), label: const Text('قرأته ✓ والتالي'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  onPressed: () => Clipboard.setData(ClipboardData(text: cur.$2.text)),
                  icon: const Icon(Icons.copy, size: 18), tooltip: context.tr('نسخ'),
                ),
              ]),
            ]),
          ),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _title(context, 'تقدمك في الدورة'),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(value: readN / total, minHeight: 8, color: context.pal.gold, backgroundColor: context.pal.bd),
              ),
              const SizedBox(height: 6),
              muted(context, 'قرأت $readN من $total في هذه الدورة • تنتهي بعد نحو $left يوم بهذا الورد'),
              const SizedBox(height: 8),
              muted(context, 'الأدعية تُختار عشوائيًا بدون تكرار حتى تنتهي كلها، ثم تبدأ دورة جديدة. والبوب أب الدوري يختار من نفس الأدعية المتبقية، وأي دعاء تضغط عليه «قرأته» فيه يُحسب هنا تلقائيًا.', size: 12),
            ]),
          ),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _title(context, 'الورد اليومي (عدد الأدعية)'),
              Wrap(spacing: 6, runSpacing: 4, children: [
                for (final g in [3, 5, 10, 15, 20])
                  ChoiceChip(
                    label: Text('$g'), selected: goal == g, selectedColor: context.pal.g, showCheckmark: false,
                    labelStyle: TextStyle(color: goal == g ? context.pal.on : context.pal.tx), onSelected: (_) => context.duaWird.dwSetGoal(g),
                  ),
              ]),
              const SizedBox(height: 10),
              muted(context, 'أو احسبه من مدة الختمة:'),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, children: [
                for (final d in [7, 15, 30, 60, 90])
                  ActionChip(label: Text('ختمة في $d يوم'), onPressed: () => context.duaWird.dwSetGoal((total / d).ceil())),
              ]),
            ]),
          ),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _title(context, 'آخر 7 أيام'),
              SizedBox(
                height: 90,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (final d in week)
                    Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                        Text('${context.duaWird.dwToday(d)}', style: const TextStyle(fontSize: 11)),
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          height: 4 + 56.0 * context.duaWird.dwToday(d) / mx,
                          decoration: BoxDecoration(color: context.duaWird.dwToday(d) >= goal ? doneGreen : context.pal.gold, borderRadius: BorderRadius.circular(4)),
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
      },
    );
  }
}

/// تبويب "الورد": قرآن | أدعية.
class WirdHub extends StatefulWidget {
  final Widget quran;
  const WirdHub({super.key, required this.quran});
  @override
  State<WirdHub> createState() => _WirdHubState();
}

class _WirdHubState extends State<WirdHub> {
  int mode = 0;
  @override
  Widget build(BuildContext context) {
    context.watch<DuaWirdViewModel>();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        child: Row(children: [
          for (final e in [(0, 'القرآن'), (1, 'الأدعية'), (2, 'الخطط')])
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: ChoiceChip(
                  label: SizedBox(width: double.infinity, child: Text(e.$2, textAlign: TextAlign.center)),
                  selected: mode == e.$1, selectedColor: context.pal.g, showCheckmark: false,
                  labelStyle: TextStyle(color: mode == e.$1 ? context.pal.on : context.pal.tx),
                  onSelected: (_) => setState(() => mode = e.$1),
                ),
              ),
            ),
        ]),
      ),
      Expanded(child: mode == 0 ? widget.quran : mode == 1 ? const DuaWirdView() : const PlansView()),
    ]);
  }
}
