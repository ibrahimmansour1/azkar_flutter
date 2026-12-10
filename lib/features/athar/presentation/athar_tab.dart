import 'package:azkar/app/context_ext.dart';
import 'package:azkar/features/athar/presentation/athar_view_model.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:azkar/core/l10n/l10n.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/data/models/app_models.dart';
import 'package:azkar/data/models/library_data.dart';
import 'package:azkar/data/models/quran_data.dart';
import 'package:azkar/data/models/static_data.dart';
import 'package:azkar/features/athar/presentation/ayah_info.dart';
import 'package:azkar/core/ui/ui.dart';

class AtharTab extends StatefulWidget {
  const AtharTab({super.key});
  @override
  State<AtharTab> createState() => _AtharTabState();
}

class _AtharTabState extends State<AtharTab> {
  String q = '';
  String kindFilter = '';

  @override
  Widget build(BuildContext context) {
    context.watch<AtharViewModel>();
    return ListenableBuilder(
      listenable: context.athar,
      builder: (context, _) {
        final nq = stripAr(q.trim());
        final list = context.athar.refl.where((r) {
          if (kindFilter.isNotEmpty && r.kind != kindFilter) return false;
          if (nq.isEmpty) return true;
          return stripAr('${r.title} ${r.text} ${r.note} ${refLabel(r)}').contains(nq);
        }).toList()
          ..sort((a, b) => b.ts.compareTo(a.ts));

        return Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AtharEditPage())),
            icon: const Icon(Icons.add),
            label: const Text('أثر استوقفني'),
          ),
          body: ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 90), children: [
            TextField(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search), hintText: context.tr('بحث في ما استوقفني…'), isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onChanged: (v) => setState(() => q = v),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final k in ['', ...kinds])
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      label: Text(k.isEmpty ? 'الكل' : k), selected: kindFilter == k, selectedColor: context.pal.g, showCheckmark: false,
                      labelStyle: TextStyle(color: kindFilter == k ? context.pal.on : context.pal.tx),
                      onSelected: (_) => setState(() => kindFilter = k),
                    ),
                  ),
              ]),
            ),
            if (context.athar.refl.isEmpty)
              Padding(padding: const EdgeInsets.only(top: 30), child: Center(child: muted(context, 'سجّل الآية أو الحديث أو الأثر اللي استوقفك، واكتب ليه استوقفك.'))),
            for (final r in list)
              Panel(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AtharEditPage(item: r))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: context.pal.gold.withValues(alpha: .2), borderRadius: BorderRadius.circular(10)),
                      child: Text(r.kind, style: TextStyle(fontSize: 12, color: context.pal.tx)),
                    ),
                    const Spacer(),
                    muted(context, dateLabel(r.ts), size: 11),
                  ]),
                  if (r.title.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(r.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
                  if (refLabel(r).isNotEmpty) Text(refLabel(r), style: TextStyle(color: context.pal.gold, fontSize: 13)),
                  if (r.text.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(r.text, style: const TextStyle(fontSize: 19, height: 1.9))),
                  if (r.note.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: context.pal.g.withValues(alpha: .1), borderRadius: BorderRadius.circular(12)),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Icon(Icons.lightbulb_outline, size: 18, color: context.pal.gold),
                        const SizedBox(width: 6),
                        Expanded(child: Text(r.note, style: const TextStyle(height: 1.6))),
                      ]),
                    ),
                ]),
              ),
          ]),
        );
      },
    );
  }
}

class AtharEditPage extends StatefulWidget {
  final Reflection? item;
  const AtharEditPage({super.key, this.item});
  @override
  State<AtharEditPage> createState() => _AtharEditPageState();
}

class _AtharEditPageState extends State<AtharEditPage> {
  late String kind;
  late int surah, ayah;
  late final TextEditingController title, text, note;

  @override
  void initState() {
    super.initState();
    final r = widget.item;
    kind = r?.kind ?? 'آية';
    surah = r?.surah ?? 0;
    ayah = r?.ayah ?? 0;
    title = TextEditingController(text: r?.title ?? '');
    text = TextEditingController(text: r?.text ?? '');
    note = TextEditingController(text: r?.note ?? '');
  }

  void _fillFromQuran() {
    if (surah > 0 && ayah > 0) {
      final t = Quran.text(surah, ayah);
      if (t != null) text.text = t;
    }
  }

  void _save() {
    final r = widget.item;
    if (title.text.trim().isEmpty && text.text.trim().isEmpty && note.text.trim().isEmpty && surah == 0) return;
    if (r == null) {
      context.athar.refl.add(Reflection(
        id: DateTime.now().millisecondsSinceEpoch, kind: kind, title: title.text.trim(),
        surah: kind == 'آية' ? surah : 0, ayah: kind == 'آية' ? ayah : 0,
        text: text.text.trim(), note: note.text.trim(), ts: DateTime.now().millisecondsSinceEpoch,
      ));
    } else {
      r.kind = kind; r.title = title.text.trim();
      r.surah = kind == 'آية' ? surah : 0; r.ayah = kind == 'آية' ? ayah : 0;
      r.text = text.text.trim(); r.note = note.text.trim();
    }
    context.athar.change();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AtharViewModel>();
    final isAyah = kind == 'آية';
    return Scaffold(
      appBar: gradientAppBar(context, widget.item == null ? 'أثر استوقفني' : 'تعديل', actions: [
        if (widget.item != null)
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('حذف هذا الأثر؟'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
                    FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف')),
                  ],
                ),
              );
              if (ok == true) {
                context.athar.refl.remove(widget.item);
                await context.athar.change();
                if (context.mounted) Navigator.pop(context);
              }
            },
          ),
      ]),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Wrap(spacing: 6, children: [
          for (final k in kinds)
            ChoiceChip(
              label: Text(k), selected: kind == k, selectedColor: context.pal.g, showCheckmark: false,
              labelStyle: TextStyle(color: kind == k ? context.pal.on : context.pal.tx),
              onSelected: (_) => setState(() => kind = k),
            ),
        ]),
        const SizedBox(height: 12),
        TextField(controller: title, decoration: InputDecoration(labelText: isAyah ? 'اسم الآية (مثال: آية الكرسي)' : 'العنوان / المصدر')),
        if (isAyah) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            value: surah,
            decoration: InputDecoration(labelText: context.tr('السورة')),
            isExpanded: true,
            items: [
              const DropdownMenuItem(value: 0, child: Text('— بدون —')),
              for (var i = 0; i < 114; i++) DropdownMenuItem(value: i + 1, child: Text('${i + 1}. ${surahNames[i]}')),
            ],
            onChanged: (v) => setState(() {
              surah = v ?? 0;
              if (surah == 0 || ayah > surahAyahs[surah - 1]) ayah = 0;
              _fillFromQuran();
            }),
          ),
          if (surah > 0) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              value: ayah,
              decoration: InputDecoration(labelText: context.tr('رقم الآية (1 – ${surahAyahs[surah - 1]})')),
              isExpanded: true,
              items: [
                const DropdownMenuItem(value: 0, child: Text('— اختر —')),
                for (var i = 1; i <= surahAyahs[surah - 1]; i++) DropdownMenuItem(value: i, child: Text('$i')),
              ],
              onChanged: (v) => setState(() {
                ayah = v ?? 0;
                _fillFromQuran();
              }),
            ),
          ],
        ],
        if (isAyah && surah > 0)
          AyahInfo(
            key: ValueKey('$surah:$ayah'), surah: surah, ayah: ayah,
            onPick: (s, a) => setState(() { surah = s; ayah = a; _fillFromQuran(); }),
          ),
        const SizedBox(height: 12),
        TextField(
          controller: text, minLines: 2, maxLines: 8,
          decoration: InputDecoration(
            labelText: isAyah ? (Quran.available ? 'نص الآية (يتعبّى تلقائيًا)' : 'نص الآية (اكتبه أو الصقه)') : 'النص',
            alignLabelWithHint: true,
            helperText: isAyah && Quran.available ? 'النص: الموسوعة القرآنية quranpedia.net — مصحف حفص (مجمع الملك فهد)' : null,
          ),
          style: const TextStyle(fontSize: 19, height: 1.8),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: note, minLines: 3, maxLines: 10,
          decoration: InputDecoration(labelText: context.tr('ما الذي استوقفني؟'), alignLabelWithHint: true),
        ),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(child: FilledButton(onPressed: _save, child: const Text('حفظ'))),
          if (text.text.isNotEmpty) ...[
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: () => Clipboard.setData(ClipboardData(text: '${text.text}\n${note.text}')),
              icon: const Icon(Icons.copy, size: 18), label: const Text('نسخ'),
            ),
          ],
        ]),
      ]),
    );
  }
}
