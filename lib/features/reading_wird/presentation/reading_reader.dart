import 'package:provider/provider.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/data/models/quran_data.dart';
import 'package:azkar/data/models/static_data.dart';
import 'package:azkar/features/reading_wird/data/reading_content.dart';
import 'package:azkar/features/reading_wird/data/reading_vm.dart';
import 'package:azkar/core/ui/ui.dart';

/// قارئ ورد اليوم: صفحات التفسير أو أبواب رياض الصالحين، وشريط سفلي لإتمام الورد.
class ReadingReader extends StatefulWidget {
  final String kind;
  const ReadingReader(this.kind, {super.key});
  @override
  State<ReadingReader> createState() => _ReadingReaderState();
}

class _ReadingReaderState extends State<ReadingReader> {
  double fs = 18;
  int more = 0; // وحدات إضافية يقرؤها المستخدم فوق الهدف
  String get kind => widget.kind;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: context.read<ReadingVm>(),
      builder: (context, _) {
        final r = context.read<ReadingVm>().plans[kind];
        if (r == null) return Scaffold(appBar: gradientAppBar(context, readingKinds[kind]!), body: const Center(child: Text('لا توجد خطة')));
        final done = context.read<ReadingVm>().doneToday(kind);
        final base = (r.pos - done).round().clamp(1, r.total.round()).toInt();
        final n = (done > r.goal ? done : r.goal).round();
        final count = (r.total.round() - base + 1).clamp(0, n + more).toInt();
        final ok = done >= r.goal;
        return Scaffold(
          appBar: gradientAppBar(context, readingKinds[kind]!, actions: [
            PopupMenuButton<int>(
              icon: const Icon(Icons.text_fields),
              tooltip: 'حجم الخط',
              onSelected: (v) => setState(() => fs = v.toDouble()),
              itemBuilder: (_) => [for (final s in const [15, 18, 21, 25, 29]) PopupMenuItem(value: s, child: Text(s == 18 ? 'عادي' : s < 18 ? 'أصغر' : s == 21 ? 'كبير' : s == 25 ? 'أكبر' : 'ضخم'))],
            ),
          ]),
          body: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 24), children: [
            if (kind == 'tafsir')
              SizedBox(
                height: 44,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final b in tafsirBooks)
                    Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: ChoiceChip(label: Text(b.$2), selected: r.book == b.$1, onSelected: (_) => context.read<ReadingVm>().edit(kind, book: b.$1))),
                ]),
              ),
            if (kind == 'tafsir') _TafsirAyahs(base, count, r.book, fs) else _RiyadUnits(base, count, fs),
            const SizedBox(height: 14),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(kind == 'tafsir' ? 'تريد قراءة آيات إضافية؟' : 'تريد قراءة أحاديث إضافية؟', style: const TextStyle(fontWeight: FontWeight.bold)),
                muted(context, 'تُضاف لقراءتك اليوم وتُحسب في التقدّم.', size: 12),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  for (final m in kind == 'tafsir' ? const [3, 5, 10, 20] : const [1, 3, 5, 10])
                    ActionChip(label: Text('+ $m'), onPressed: () => setState(() => more += m)),
                  if (more > 0) ActionChip(avatar: const Icon(Icons.undo, size: 16), label: Text('إلغاء الإضافي ($more)'), onPressed: () => setState(() => more = 0)),
                ]),
              ]),
            ),
          ]),
          bottomNavigationBar: SafeArea(
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
              decoration: BoxDecoration(color: context.pal.card, border: Border(top: BorderSide(color: context.pal.bd))),
              child: Row(children: [
                Expanded(child: Text(ok ? (more > 0 ? 'أنجزتَ وردك + $more إضافية' : 'أنجزتَ وردك اليوم ✓') : 'وردك اليوم: ${fmtUnits(r.goal, kind)}${more > 0 ? ' + $more' : ''}', style: const TextStyle(fontWeight: FontWeight.bold))),
                FilledButton.icon(
                  icon: Icon(ok && more == 0 ? Icons.check_circle : Icons.done_all),
                  label: Text(ok ? (more > 0 ? 'سجّل الإضافي' : 'تم') : 'أتممتُ وردي'),
                  onPressed: () async {
                    if (ok && more == 0) { Navigator.pop(context); return; }
                    await context.read<ReadingVm>().read(kind, 1, ok ? more.toDouble() : r.goal + more);
                    if (context.mounted) Navigator.pop(context);
                  },
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

Widget _head(BuildContext context, String t, {String? sub}) => Container(
      width: double.infinity, margin: const EdgeInsets.only(top: 14, bottom: 8), padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(color: context.pal.g.withValues(alpha: .1), borderRadius: BorderRadius.circular(14), border: Border.all(color: context.pal.gold.withValues(alpha: .7))),
      child: Column(children: [
        Text(t, textAlign: TextAlign.center, style: TextStyle(color: context.pal.g, fontWeight: FontWeight.bold, fontSize: 16)),
        if (sub != null) Padding(padding: const EdgeInsets.only(top: 2), child: muted(context, sub, size: 12)),
      ]),
    );

Widget _badge(BuildContext context, String s) => Container(
      width: 30, height: 30, alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: context.pal.gold, width: 1.5)),
      child: Text(s, style: TextStyle(color: context.pal.gold, fontWeight: FontWeight.bold, fontSize: s.length > 2 ? 10 : 12)),
    );

class _TafsirAyahs extends StatelessWidget {
  final int start, count;
  final String book;
  final double fs;
  const _TafsirAyahs(this.start, this.count, this.book, this.fs);

  Future<List<(int, int, String?)>> _load(BuildContext context) async {
    final out = <(int, int, String?)>[];
    for (var i = 0; i < count; i++) {
      final (s, a) = ayahAt(start + i);
      out.add((s, a, await context.read<ReadingContent>().tafsirOf(book, s, a)));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final (s0, a0) = ayahAt(start);
    final (s1, a1) = ayahAt(start + (count < 1 ? 0 : count - 1));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _head(context, count <= 1 ? 'سورة ${surahNames[s0 - 1]} • آية $a0' : s0 == s1 ? 'سورة ${surahNames[s0 - 1]} • الآيات $a0–$a1' : '${surahNames[s0 - 1]} $a0 ← ${surahNames[s1 - 1]} $a1', sub: bookName('tafsir', book)),
      FutureBuilder<List<(int, int, String?)>>(
        key: ValueKey('$book/$start/$count'),
        future: _load(context, ),
        builder: (c, snap) {
          if (snap.hasError) return Panel(child: muted(context, 'تعذّر تحميل التفسير.'));
          if (!snap.hasData) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()));
          return Column(children: [
            for (final (s, a, t) in snap.data!) ...[
              if (a == 1 || (s, a) == (s0, a0) && s0 != s1)
                Padding(padding: const EdgeInsets.only(top: 10, bottom: 4), child: Center(child: Text('﴿ سورة ${surahNames[s - 1]} ﴾', style: TextStyle(color: context.pal.gold, fontWeight: FontWeight.bold, fontSize: fs + 2)))),
              Container(
                margin: const EdgeInsets.symmetric(vertical: 5),
                decoration: BoxDecoration(color: context.pal.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: context.pal.bd)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                    decoration: BoxDecoration(color: context.pal.g.withValues(alpha: .07), borderRadius: const BorderRadius.vertical(top: Radius.circular(16))),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _badge(context, '$a'),
                      const SizedBox(width: 10),
                      Expanded(child: SelectableText(Quran.text(s, a) ?? '', style: TextStyle(fontSize: fs + 4, height: 2.1, color: context.pal.tx))),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: t == null
                        ? muted(context, 'تفسيرها مع ما قبلها من الآيات.', size: 12)
                        : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('التفسير', style: TextStyle(color: context.pal.gold, fontWeight: FontWeight.bold, fontSize: 12)),
                            const SizedBox(height: 4),
                            for (final p in t.split(RegExp(r'\n\s*\n')))
                              if (p.trim().isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: SelectableText(p.trim(), style: TextStyle(fontSize: fs, height: 1.85, color: context.pal.tx.withValues(alpha: .92)))),
                          ]),
                  ),
                ]),
              ),
            ],
          ]);
        },
      ),
    ]);
  }
}

/// وحدات رياض الصالحين: رقم الحديث بشارة، والآيات {…} بلون مميز، وعنوان الباب عند بدايته.
class _RiyadUnits extends StatelessWidget {
  final int start, count;
  final double fs;
  const _RiyadUnits(this.start, this.count, this.fs);

  static final _verse = RegExp(r'\{[^}]*\}');

  TextSpan _spans(BuildContext context, String t) {
    final out = <InlineSpan>[];
    var i = 0;
    for (final m in _verse.allMatches(t)) {
      if (m.start > i) out.add(TextSpan(text: t.substring(i, m.start)));
      out.add(TextSpan(text: m.group(0), style: TextStyle(color: context.pal.g, fontWeight: FontWeight.w600)));
      i = m.end;
    }
    if (i < t.length) out.add(TextSpan(text: t.substring(i)));
    return TextSpan(children: out);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<RiyadData>(
      future: context.read<ReadingContent>().riyad(),
      builder: (c, snap) {
        if (snap.hasError) return Panel(child: muted(context, 'تعذّر تحميل الكتاب.'));
        if (!snap.hasData) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()));
        final d = snap.data!;
        final style = TextStyle(fontSize: fs, height: 2, color: context.pal.tx);
        final sub = style.copyWith(fontSize: fs - 1, color: context.pal.tx.withValues(alpha: .8));
        final out = <Widget>[];
        for (var k = 0; k < count; k++) {
          final ui = start + k - 1;
          if (ui >= d.units.length) break;
          final u = d.units[ui];
          final ci = (u['c'] as num).toInt();
          final ch = d.chapters[ci];
          final first = (ch['u'] as num).toInt() == ui;
          if (first || k == 0) out.add(_head(context, (ch['t'] ?? '') as String, sub: '${((ch['b'] ?? '') as String).isEmpty ? '' : '${ch['b']} • '}الباب ${ci + 1} من ${d.chapters.length}'));
          for (final p in ((u['i'] ?? const []) as List).cast<String>()) {
            out.add(Container(
              margin: const EdgeInsets.symmetric(vertical: 4), padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: context.pal.g.withValues(alpha: .06), borderRadius: BorderRadius.circular(14), border: Border.all(color: context.pal.bd)),
              child: SelectableText.rich(_spans(context, p), style: sub),
            ));
          }
          final paras = (u['p'] as List).cast<String>();
          final n = (u['n'] as num).toInt();
          out.add(Container(
            margin: const EdgeInsets.symmetric(vertical: 5), padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: context.pal.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: context.pal.bd)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _badge(context, n > 0 ? '$n' : '${ui + 1}'),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var j = 0; j < paras.length; j++)
                    Padding(padding: EdgeInsets.only(bottom: j == paras.length - 1 ? 0 : 8), child: SelectableText.rich(_spans(context, paras[j]), style: j == 0 ? style : sub)),
                ]),
              ),
            ]),
          ));
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: out);
      },
    );
  }
}
