import 'package:azkar/data/models/static_data.dart';
import 'dart:convert';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/data/models/quran_data.dart';
import 'package:azkar/data/models/quran_extra.dart';
import 'package:azkar/core/ui/ui.dart';

/// لوحة المعلومات تحت اختيار الآية: نبذة السورة + معاني الكلمات + الموضوعات.
class AyahInfo extends StatefulWidget {
  final int surah, ayah;
  final void Function(int surah, int ayah) onPick;
  const AyahInfo({super.key, required this.surah, required this.ayah, required this.onPick});
  @override
  State<AyahInfo> createState() => _AyahInfoState();
}

class _AyahInfoState extends State<AyahInfo> {
  bool ready = false;

  @override
  void initState() {
    super.initState();
    QuranExtra.ensure().then((_) {
      if (mounted) setState(() => ready = true);
    });
  }

  Widget _block(String title, List<Widget> children, {bool open = false}) => Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: open,
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 8),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          title: Text(title, style: TextStyle(color: context.pal.g, fontWeight: FontWeight.bold)),
          children: children,
        ),
      );

  Widget _para(String t, {double size = 15}) =>
      Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(t, style: TextStyle(fontSize: size, height: 1.7)));

  @override
  Widget build(BuildContext context) {
    if (!ready) return const SizedBox.shrink();
    final s = widget.surah, a = widget.ayah;
    final info = QuranExtra.surah(s);
    final means = a > 0 ? QuranExtra.meanings(s, a) : <(String, List<List<String>>)>[];
    final tops = a > 0 ? QuranExtra.topics(s, a) : <(String, String, String, String)>[];
    if (info == null && means.isEmpty && tops.isEmpty) return const SizedBox.shrink();

    return Panel(
      margin: const EdgeInsets.only(top: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (info != null)
          _block('نبذة عن سورة ${surahNames[s - 1]}', [
            Wrap(spacing: 6, children: [
              if ('${info['type']}'.isNotEmpty) Chip(label: Text('${info['type']}')),
              if ('${info['order']}'.isNotEmpty) Chip(label: Text('ترتيب نزولها ${info['order']}')),
              if ('${info['words']}'.isNotEmpty) Chip(label: Text('${info['words']} كلمة')),
            ]),
            if ('${info['intro']}'.isNotEmpty) _para('${info['intro']}'),
            if ('${info['purposes']}'.isNotEmpty) ...[
              Text('مقاصدها', style: TextStyle(color: context.pal.gold, fontWeight: FontWeight.bold)),
              _para('${info['purposes']}'),
            ],
            if ('${info['grace']}'.isNotEmpty) ...[
              Text('فضلها', style: TextStyle(color: context.pal.gold, fontWeight: FontWeight.bold)),
              _para('${info['grace']}'),
            ],
          ]),
        if (means.isNotEmpty)
          _block('معاني كلمات الآية', [
            for (final b in means) ...[
              muted(context, b.$1, size: 12),
              for (final w in b.$2)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: '${w[0]}: ', style: TextStyle(color: context.pal.g, fontWeight: FontWeight.bold, fontSize: 16)),
                    TextSpan(text: w[1], style: const TextStyle(fontSize: 15)),
                  ]), style: const TextStyle(height: 1.7)),
                ),
              const SizedBox(height: 6),
            ]
          ], open: true),
        if (tops.isNotEmpty)
          _block('موضوعات الآية', [
            Wrap(spacing: 6, runSpacing: 4, children: [
              for (final t in tops)
                ActionChip(label: Text(t.$2), onPressed: () => _topic(t)),
            ]),
          ]),
        muted(context, 'المصدر: الموسوعة القرآنية quranpedia.net (نسخة 2026-11-24). معاني الكلمات من كتب غريب القرآن.', size: 11),
      ]),
    );
  }

  void _topic((String, String, String, String) t) {
    final refs = <(int, int)>[];
    for (final r in t.$4.split(',')) {
      final p = r.split(':');
      if (p.length == 2) {
        final s = int.tryParse(p[0]), a = int.tryParse(p[1]);
        if (s != null && a != null && s >= 1 && s <= 114) refs.add((s, a));
      }
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.pal.bg,
      builder: (c) => DraggableScrollableSheet(
        expand: false, initialChildSize: .7, maxChildSize: .95,
        builder: (_, sc) => ListView(controller: sc, padding: const EdgeInsets.all(16), children: [
          Text(t.$2, style: TextStyle(color: context.pal.g, fontWeight: FontWeight.bold, fontSize: 18)),
          if (t.$3.isNotEmpty) muted(context, 'ضمن: ${t.$3}'),
          const SizedBox(height: 8),
          if (refs.isEmpty) muted(context, 'لا آيات مرتبطة.'),
          for (final r in refs.take(40))
            Panel(
              onTap: () {
                Navigator.pop(c);
                widget.onPick(r.$1, r.$2);
              },
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('سورة ${surahNames[r.$1 - 1]} • آية ${r.$2}', style: TextStyle(color: context.pal.gold, fontWeight: FontWeight.bold)),
                if (Quran.text(r.$1, r.$2) != null)
                  Padding(padding: const EdgeInsets.only(top: 4), child: Text(Quran.text(r.$1, r.$2)!, style: const TextStyle(fontSize: 18, height: 1.8))),
              ]),
            ),
          if (refs.length > 40) muted(context, 'و${refs.length - 40} آية أخرى'),
          const SizedBox(height: 6),
          muted(context, 'اضغط على آية لاختيارها في الأثر.', size: 12),
        ]),
      ),
    );
  }
}
