import 'package:azkar/app/context_ext.dart';
import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/features/dhikr/presentation/items_view_model.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:azkar/core/audio/audio_service.dart';
import 'package:azkar/core/l10n/l10n.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/data/models/app_models.dart';
import 'package:azkar/core/ui/audio_widgets.dart';
import 'package:azkar/core/ui/ui.dart';

class ItemsTab extends StatelessWidget {
  const ItemsTab({super.key});

  Future<void> _edit(BuildContext context, [Item? it]) async {
    final t = TextEditingController(text: it?.text ?? '');
    final v = TextEditingController(text: it?.virtue ?? '');
    final n = TextEditingController(text: '${it?.target ?? 33}');
    final a = TextEditingController(text: it?.audio ?? '');
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(it == null ? 'إضافة ذكر' : 'تعديل الذكر'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: t, decoration: InputDecoration(labelText: context.tr('نص الذكر')), maxLines: null),
            TextField(controller: v, decoration: InputDecoration(labelText: context.tr('الفضل (اختياري)'))),
            TextField(controller: n, decoration: InputDecoration(labelText: context.tr('العدد المطلوب')), keyboardType: TextInputType.number),
            TextField(controller: a, decoration: InputDecoration(labelText: context.tr('رابط صوت (اختياري)')), keyboardType: TextInputType.url),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('اختيار من حصن المسلم (نص + صوت)'),
              onPressed: () async {
                final r = await pickHisnItem(c);
                if (r != null) { t.text = r.text; n.text = '${r.repeat}'; a.text = r.audio; }
              },
            ),
          ]),
        ),
        actions: [
          if (it != null)
            TextButton(
              onPressed: () { context.items.items.remove(it); context.items.change(); Navigator.pop(c); },
              child: const Text('حذف', style: TextStyle(color: Color(0xFFB3261E))),
            ),
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              final txt = t.text.trim();
              if (txt.isEmpty) return;
              final tg = (int.tryParse(n.text) ?? 1).clamp(1, 100000).toInt();
              if (it == null) {
                context.items.items.add(Item(id: DateTime.now().millisecondsSinceEpoch, text: txt, virtue: v.text.trim(), target: tg, audio: a.text.trim()));
              } else {
                it.text = txt; it.virtue = v.text.trim(); it.target = tg; it.audio = a.text.trim();
              }
              context.items.change();
              Navigator.pop(c);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    context.watch<ItemsViewModel>();
    return ListenableBuilder(
      listenable: context.items,
      builder: (context, _) => Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: FloatingActionButton(onPressed: () => _edit(context), child: const Icon(Icons.add)),
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 90), children: [
          _summary(context),
          Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: muted(context, 'الأذكار المفعّلة تظهر لك بشكل عشوائي كل مرة تفتح فيها الموبايل بالعدد اللي حددته.', size: 12)),
          for (final i in context.items.items)
            Panel(
              opacity: i.on ? 1 : .55,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(i.text, style: const TextStyle(fontSize: 20, height: 1.8, fontWeight: FontWeight.w600))),
                  Switch(value: i.on, onChanged: (v) { i.on = v; context.items.change(); }),
                ]),
                if (i.virtue.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 4), child: muted(context, i.virtue, size: 12)),
                Row(children: [
                  AudioButton(url: i.audio),
                  Expanded(child: muted(context, 'الهدف: ${i.target}', size: 12)),
                  TextButton.icon(onPressed: () => _edit(context, i), icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('تعديل')),
                ]),
              ]),
            ),
        ]),
      ),
    );
  }

  /// بطاقة أعلى القائمة: إجمالي تسبيح اليوم وعدد الأذكار المفعّلة.
  Widget _summary(BuildContext context) {
    final k = dayKey();
    var total = 0;
    for (final h in context.items.hist) {
      final d = DateTime.fromMillisecondsSinceEpoch(h.ts);
      if (dayKey(d) == k) total += h.count;
    }
    final on = context.items.items.where((e) => e.on).length;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(gradient: LinearGradient(colors: context.darkUi ? [context.pal.gm, context.pal.card] : [context.pal.g, context.pal.gd], begin: Alignment.topRight, end: Alignment.bottomLeft), borderRadius: BorderRadius.circular(22), border: context.darkUi ? Border.all(color: context.pal.gold.withValues(alpha: .5)) : null),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('تسبيح اليوم', style: TextStyle(color: (context.darkUi ? context.pal.tx : context.pal.on).withValues(alpha: .8))),
            Text('$total', style: TextStyle(color: context.darkUi ? context.pal.gold : context.pal.on, fontSize: 34, fontWeight: FontWeight.w800)),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('$on مفعّل', style: TextStyle(color: context.darkUi ? context.pal.tx : context.pal.on, fontWeight: FontWeight.bold)),
          Text('من ${context.items.items.length} ذكر', style: TextStyle(color: (context.darkUi ? context.pal.tx : context.pal.on).withValues(alpha: .75), fontSize: 12)),
        ]),
      ]),
    );
  }
}

// ---------------------------------------------------------------- الإحصائيات
