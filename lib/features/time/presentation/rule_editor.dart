import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/core/ui/ui.dart';
import 'package:azkar/features/time/domain/time_models.dart';

/// إضافة قاعدة حجب: الطرق الأربع (حد زمني، جدول، بالاستخدام، بالتصنيف) + الهدف (تطبيق أو تصنيف).
class RuleEditor extends StatefulWidget {
  final List<Map<String, dynamic>> apps;
  const RuleEditor({super.key, required this.apps});
  @override
  State<RuleEditor> createState() => _RuleEditorState();
}

class _RuleEditorState extends State<RuleEditor> {
  RuleKind kind = RuleKind.timeLimit;
  String? pkg;
  String? cat = 'social';
  bool byCat = true;
  int limit = 45, session = 10, brk = 5, opens = 5;
  int from = 22 * 60, to = 6 * 60;
  final days = <int>{};

  String _hm(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  String get _target => byCat ? 'cat:${cat ?? 'social'}' : 'pkg:${pkg ?? ''}';

  String get _label {
    if (byCat) return kCatNames[cat] ?? '';
    final a = widget.apps.where((x) => x['pkg'] == pkg).firstOrNull;
    return a == null ? '' : '${a['label']}';
  }

  Future<void> _time(bool isFrom) async {
    final cur = isFrom ? from : to;
    final r = await showTimePicker(context: context, initialTime: TimeOfDay(hour: cur ~/ 60, minute: cur % 60));
    if (r != null) setState(() => isFrom ? from = r.hour * 60 + r.minute : to = r.hour * 60 + r.minute);
  }

  @override
  Widget build(BuildContext context) {
    final needsTarget = kind != RuleKind.category;
    final canSave = byCat ? cat != null : pkg != null;
    return Scaffold(
      backgroundColor: context.pal.bg,
      appBar: gradientAppBar(context, 'قاعدة حجب'),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Text('بتتفعّل بقرارك، وتقدر توقفها في أي لحظة.', style: TextStyle(color: context.pal.mu)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, children: [
          for (final k in RuleKind.values.where((k) => k != RuleKind.timed))
            ChoiceChip(key: Key('kind_${k.wire}'), label: Text(k.title), selected: kind == k, onSelected: (_) => setState(() { kind = k; if (k == RuleKind.category) byCat = true; })),
        ]),
        const SizedBox(height: 14),
        if (needsTarget)
          SegmentedButton<bool>(
            segments: const [ButtonSegment(value: true, label: Text('تصنيف')), ButtonSegment(value: false, label: Text('تطبيق'))],
            selected: {byCat},
            onSelectionChanged: (v) => setState(() => byCat = v.first),
          ),
        if (byCat)
          Wrap(spacing: 8, children: [for (final c in kBlockableCats) ChoiceChip(key: Key('cat_$c'), label: Text(kCatNames[c]!), selected: cat == c, onSelected: (_) => setState(() => cat = c))])
        else
          SizedBox(
            height: 220,
            child: ListView(children: [
              for (final a in widget.apps.where((a) => a['exempt'] != true))
                RadioListTile<String>(key: Key('app_${a['pkg']}'), dense: true, title: Text('${a['label']}'), value: '${a['pkg']}', groupValue: pkg, onChanged: (v) => setState(() => pkg = v)),
            ]),
          ),
        const Divider(),
        if (kind == RuleKind.timeLimit) _num('اقفله بعد (دقيقة في اليوم)', limit, 5, 600, (v) => limit = v, 'limit'),
        if (kind == RuleKind.session) ...[_num('بعد كام دقيقة متواصلة', session, 1, 120, (v) => session = v, 'session'), _num('اقفله كام دقيقة', brk, 1, 60, (v) => brk = v, 'break')],
        if (kind == RuleKind.opens) _num('أقصى عدد فتحات في اليوم', opens, 1, 50, (v) => opens = v, 'opens'),
        if (kind == RuleKind.schedule || kind == RuleKind.category) ...[
          if (kind == RuleKind.category) muted(context, 'من غير ميعاد: التصنيف موقوف طول الوقت لحد ما توقفه.'),
          ListTile(title: const Text('من'), trailing: Text(_hm(from)), onTap: () => _time(true)),
          ListTile(title: const Text('إلى'), trailing: Text(_hm(to)), onTap: () => _time(false)),
          if (kind == RuleKind.schedule)
            Wrap(spacing: 6, children: [
              for (var i = 1; i <= 7; i++)
                FilterChip(label: Text(const ['', 'أحد', 'إثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت'][i]), selected: days.contains(i), onSelected: (v) => setState(() => v ? days.add(i) : days.remove(i))),
            ]),
        ],
        const SizedBox(height: 18),
        FilledButton(
          key: const Key('rule_save'),
          onPressed: !canSave ? null : () {
            final noWindow = kind == RuleKind.category && from == to;
            Navigator.pop(
              context,
              BlockRule(
                id: 'r_${DateTime.now().microsecondsSinceEpoch}',
                name: '${kind.title} · ${_label.isEmpty ? 'الكل' : _label}',
                target: needsTarget ? _target : 'cat:${cat ?? 'social'}',
                kind: kind,
                limitMin: limit,
                from: kind == RuleKind.schedule || (kind == RuleKind.category && !noWindow && from != to) ? from : -1,
                to: kind == RuleKind.schedule || (kind == RuleKind.category && !noWindow && from != to) ? to : -1,
                sessionMin: session,
                breakMin: brk,
                maxOpens: opens,
                days: days.toList(),
              ),
            );
          },
          child: const Text('أضف القاعدة'),
        ),
      ]),
    );
  }

  Widget _num(String label, int v, int min, int max, ValueChanged<int> set, String key) => Row(children: [
        Expanded(child: Text(label)),
        IconButton(key: Key('${key}_dec'), icon: const Icon(Icons.remove_circle_outline), onPressed: v <= min ? null : () => setState(() => set(v - (max > 100 ? 5 : 1)))),
        Text('$v', key: Key('${key}_val')),
        IconButton(key: Key('${key}_inc'), icon: const Icon(Icons.add_circle_outline), onPressed: v >= max ? null : () => setState(() => set(v + (max > 100 ? 5 : 1)))),
      ]);
}
