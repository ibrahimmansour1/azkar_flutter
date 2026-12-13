import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/core/ui/ui.dart';
import 'package:azkar/features/muhasaba/domain/library.dart';
import 'package:azkar/features/muhasaba/domain/models.dart';
import 'package:azkar/features/muhasaba/domain/scoring.dart';

/// خطوة الزيادة المناسبة لهدف العدّاد.
int stepFor(VItem it) => it.target >= 5000 ? 500 : it.target >= 100 ? 10 : it.target >= 20 ? 5 : 1;

/// عناصر التحكم حسب نوع البند. [locked] = تلقائي بحت (لا تعديل يدوي).
class ItemControl extends StatelessWidget {
  final VItem item;
  final Entry? entry;
  final bool locked;
  final ValueChanged<Entry> onChanged;
  const ItemControl({super.key, required this.item, required this.entry, required this.locked, required this.onChanged});

  Entry get e => entry ?? const Entry();

  @override
  Widget build(BuildContext context) {
    switch (item.type) {
      case ItemType.yesNo:
        return _check(context, e.v >= 1, (v) => onChanged(e.copyWith(v: v ? 1 : 0)));
      case ItemType.amount:
        return Row(mainAxisSize: MainAxisSize.min, children: [
          if (e.v >= 1 && !locked)
            TextButton(
              key: Key('amt_${item.id}'),
              onPressed: () async {
                final a = await _askAmount(context, e.amount);
                if (a != null) onChanged(e.copyWith(amount: a));
              },
              child: Text(e.amount == null ? 'المبلغ؟' : '${e.amount!.toStringAsFixed(e.amount! % 1 == 0 ? 0 : 2)}'),
            ),
          _check(context, e.v >= 1, (v) => onChanged(e.copyWith(v: v ? 1 : 0))),
        ]);
      case ItemType.count:
      case ItemType.duration:
        final st = stepFor(item);
        final unit = item.type == ItemType.duration ? 'د' : '';
        return Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(key: Key('dec_${item.id}'), visualDensity: VisualDensity.compact, icon: const Icon(Icons.remove_circle_outline), onPressed: locked || e.v <= 0 ? null : () => onChanged(e.copyWith(v: (e.v - st).clamp(0, item.target * 3).toDouble()))),
          Text('${e.v.round()}/${item.target}$unit', key: Key('val_${item.id}'), style: TextStyle(fontWeight: FontWeight.w800, color: e.v >= item.target ? doneGreen : context.pal.tx)),
          IconButton(key: Key('inc_${item.id}'), visualDensity: VisualDensity.compact, icon: Icon(Icons.add_circle, color: context.pal.g), onPressed: locked ? null : () => onChanged(e.copyWith(v: (e.v + st).clamp(0, item.target * 3).toDouble()))),
        ]);
      case ItemType.selfRating:
        final labels = item.sensitive ? const ['التزمت', 'غلطت مرة', 'غلطت أكتر'] : const ['كويس', 'متوسط', 'ضعيف'];
        final vals = const [kRateFull, kRateMid, kRateLow];
        return Wrap(spacing: 6, children: [
          for (var i = 0; i < 3; i++)
            ChoiceChip(
              key: Key('rate_${item.id}_$i'),
              label: Text(labels[i], style: const TextStyle(fontSize: 12)),
              selected: entry != null && (e.v - vals[i]).abs() < 1e-9,
              onSelected: locked ? null : (_) => onChanged(e.copyWith(v: vals[i])),
              visualDensity: VisualDensity.compact,
            ),
        ]);
    }
  }

  Widget _check(BuildContext context, bool on, ValueChanged<bool> set) => InkWell(
        key: Key('chk_${item.id}'),
        borderRadius: BorderRadius.circular(20),
        onTap: locked ? null : () => set(!on),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(on ? Icons.check_circle : Icons.radio_button_unchecked, size: 30, color: on ? doneGreen : context.pal.mu),
        ),
      );

  static Future<double?> _askAmount(BuildContext context, double? cur) {
    final c = TextEditingController(text: cur?.toString() ?? '');
    return showDialog<double>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('المبلغ (للسياق فقط)'),
        content: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true), autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, double.tryParse(c.text.trim())), child: const Text('حفظ')),
        ],
      ),
    );
  }
}

/// عدّاد ترقية (مثلًا: كم فرضًا في المسجد من 5).
class UpgradeRow extends StatelessWidget {
  final VItem up;
  final VItem parent;
  final double value;
  final ValueChanged<double> onChanged;
  const UpgradeRow({super.key, required this.up, required this.parent, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final isCount = parent.type == ItemType.count;
    return Row(children: [
      const SizedBox(width: 8),
      Icon(Icons.subdirectory_arrow_left, size: 16, color: context.pal.mu),
      const SizedBox(width: 6),
      Expanded(child: Text(up.name, style: TextStyle(fontSize: 13, color: context.pal.tx))),
      if (isCount) ...[
        IconButton(key: Key('udec_${up.id}'), visualDensity: VisualDensity.compact, icon: const Icon(Icons.remove_circle_outline, size: 20), onPressed: value <= 0 ? null : () => onChanged(value - 1)),
        Text('${value.round()}/${parent.target}', key: Key('uval_${up.id}')),
        IconButton(key: Key('uinc_${up.id}'), visualDensity: VisualDensity.compact, icon: Icon(Icons.add_circle, size: 20, color: context.pal.g), onPressed: value >= parent.target ? null : () => onChanged(value + 1)),
      ] else
        Switch(key: Key('usw_${up.id}'), value: value >= 1, onChanged: (v) => onChanged(v ? 1 : 0)),
    ]);
  }
}
