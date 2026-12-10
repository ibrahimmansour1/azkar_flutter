import 'package:azkar/app/context_ext.dart';
import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/features/dhikr/presentation/items_view_model.dart';
import 'package:azkar/features/habits/presentation/habits_view_model.dart';
import 'package:azkar/features/wird/presentation/dua_wird_view_model.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:azkar/core/audio/audio_service.dart';
import 'package:azkar/core/l10n/l10n.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/data/models/library_data.dart';
import 'package:azkar/core/ui/audio_widgets.dart';
import 'package:azkar/core/ui/ui.dart';

class LibraryTab extends StatefulWidget {
  const LibraryTab({super.key});
  @override
  State<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<LibraryTab> {
  int mode = 0; // 0 حصن المسلم، 1 الأدعية
  String q = '';

  @override
  Widget build(BuildContext context) {
    context.watch<DuaWirdViewModel>();
    context.watch<HabitsViewModel>();
    context.watch<ItemsViewModel>();
    final nq = stripAr(q.trim());
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        child: Row(children: [
          for (final e in [(0, 'حصن المسلم'), (1, 'الأدعية')])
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
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: TextField(
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search), hintText: context.tr('بحث…'), isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onChanged: (v) => setState(() => q = v),
        ),
      ),
      Expanded(child: mode == 0 ? _hisn(nq) : _duas(nq)),
    ]);
  }

  Widget _hisn(String nq) {
    final list = Library.hisn.where((c) {
      if (nq.isEmpty) return true;
      if (stripAr(c.name).contains(nq)) return true;
      return nq.length >= 3 && c.items.any((i) => stripAr(i.text).contains(nq));
    }).toList();
    return ListView(padding: const EdgeInsets.all(12), children: [
      if (list.isEmpty) muted(context, 'لا نتائج.'),
      for (final c in list)
        Panel(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HisnCategoryPage(cat: c))),
          child: Row(children: [
            Expanded(child: Text(c.name, style: const TextStyle(fontSize: 17, height: 1.6))),
            muted(context, '${c.items.length}'),
            const SizedBox(width: 6),
            Icon(Icons.chevron_left, color: context.pal.mu),
          ]),
        ),
    ]);
  }

  Widget _duas(String nq) {
    final randomPool = [for (final s in Library.duas) if (s.popup) ...s.items];
    final res = <(DuaSec, DuaItem)>[];
    if (nq.isNotEmpty) {
      for (final s in Library.duas) {
        for (final i in s.items) {
          if (stripAr(i.text).contains(nq)) res.add((s, i));
        }
      }
    }
    return ListView(padding: const EdgeInsets.all(12), children: [
      if (nq.isEmpty) ...[
        FilledButton.icon(
          onPressed: () {
            if (randomPool.isEmpty) return;
            final d = randomPool[DateTime.now().microsecondsSinceEpoch % randomPool.length];
            showDialog(context: context, builder: (_) => Dialog(child: Padding(padding: const EdgeInsets.all(14), child: DuaCard(item: d, inDialog: true))));
          },
          icon: const Icon(Icons.auto_awesome),
          label: const Text('دعاء عشوائي'),
        ),
        for (final s in Library.duas)
          Panel(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DuaSectionPage(sec: s))),
            child: Row(children: [
              Expanded(child: Text(s.title, style: const TextStyle(fontSize: 17, height: 1.6))),
              muted(context, '${s.items.length}'),
              const SizedBox(width: 6),
              Icon(Icons.chevron_left, color: context.pal.mu),
            ]),
          ),
      ] else ...[
        if (res.isEmpty) muted(context, 'لا نتائج.'),
        for (final r in res) DuaCard(item: r.$2, header: r.$1.title),
      ],
    ]);
  }
}

// ---------------------------------------------------------------- صفحة قسم من حصن المسلم
class HisnCategoryPage extends StatefulWidget {
  final HisnCat cat;
  final String? habitId;
  const HisnCategoryPage({super.key, required this.cat, this.habitId});
  @override
  State<HisnCategoryPage> createState() => _HisnCategoryPageState();
}

class _HisnCategoryPageState extends State<HisnCategoryPage> {
  double fs = 20;
  late final AudioService _audio;

  @override
  void initState() {
    super.initState();
    _audio = context.read<AudioService>();
  }

  @override
  void dispose() {
    _audio.stop();
    super.dispose();
  }

  String _k(HisnItem i) => '${dayKey()}|hisn_${widget.cat.id}_${i.id}';
  int _n(HisnItem i) => context.items.prog[_k(i)] ?? 0;

  Future<void> _bump(HisnItem i) async {
    final n = _n(i);
    if (n >= i.repeat) return;
    HapticFeedback.selectionClick();
    context.items.prog[_k(i)] = n + 1;
    setState(() {});
    final allDone = widget.cat.items.every((x) => _n(x) >= x.repeat);
    if (allDone && widget.habitId != null) {
      (context.habits.hdays[widget.habitId!] ??= <String>{}).add(dayKey());
    }
    await context.habits.log.commit();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<DuaWirdViewModel>();
    context.watch<HabitsViewModel>();
    context.watch<ItemsViewModel>();
    final c = widget.cat;
    return Scaffold(
      appBar: gradientAppBar(context, c.name, actions: [
        IconButton(icon: const Icon(Icons.text_decrease), onPressed: () => setState(() => fs = (fs - 2).clamp(14, 34).toDouble())),
        IconButton(icon: const Icon(Icons.text_increase), onPressed: () => setState(() => fs = (fs + 2).clamp(14, 34).toDouble())),
      ]),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        AudioBar(url: c.audio),
        muted(context, 'اضغط على الذكر لتعدّه.'),
        for (final i in c.items)
          Builder(builder: (_) {
            final n = _n(i), ok = n >= i.repeat;
            return Panel(
              opacity: ok ? .6 : 1,
              onTap: ok ? null : () => _bump(i),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(i.text, style: TextStyle(fontSize: fs, height: 1.9)),
                const SizedBox(height: 8),
                Row(children: [
                  AudioButton(url: i.audio),
                  if (i.repeat > 1) Expanded(child: LinearProgressIndicator(value: n / i.repeat, color: ok ? doneGreen : context.pal.gold, backgroundColor: context.pal.bd, minHeight: 8, borderRadius: BorderRadius.circular(8))) else const Spacer(),
                  const SizedBox(width: 10),
                  ok
                      ? const Icon(Icons.check_circle, color: doneGreen)
                      : Text(i.repeat > 1 ? '$n / ${i.repeat}' : 'اضغط للإتمام', style: TextStyle(color: context.pal.mu, fontSize: 12)),
                ]),
              ]),
            );
          }),
        if (widget.habitId != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: doneGreen, foregroundColor: Colors.white),
              onPressed: () async {
                await context.habits.setHabit(widget.habitId!, true);
                if (context.mounted) Navigator.pop(context);
              },
              icon: const Icon(Icons.check),
              label: const Text('تم'),
            ),
          ),
        const SizedBox(height: 20),
      ]),
    );
  }
}

// ---------------------------------------------------------------- صفحة قسم أدعية
class DuaSectionPage extends StatelessWidget {
  final DuaSec sec;
  const DuaSectionPage({super.key, required this.sec});
  @override
  Widget build(BuildContext context) {
    context.watch<DuaWirdViewModel>();
    context.watch<HabitsViewModel>();
    context.watch<ItemsViewModel>();
    return Scaffold(
      appBar: gradientAppBar(context, sec.title),
      body: ListenableBuilder(
        listenable: context.habits.log,
        builder: (_, __) => ListView(padding: const EdgeInsets.all(12), children: [
          for (final i in sec.items) DuaCard(item: i),
        ]),
      ),
    );
  }
}

/// كارت دعاء: نص + مرجع + ملاحظة + زر "قرأته" (بيتحسب في هدف اليوم) + نسخ.
class DuaCard extends StatelessWidget {
  final DuaItem item;
  final String? header;
  final bool inDialog;
  const DuaCard({super.key, required this.item, this.header, this.inDialog = false});

  @override
  Widget build(BuildContext context) {
    context.watch<DuaWirdViewModel>();
    context.watch<HabitsViewModel>();
    context.watch<ItemsViewModel>();
    return ListenableBuilder(
      listenable: context.habits.log,
      builder: (context, _) {
        final read = context.duaWird.duaReadToday(item.id);
        final body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (header != null) Text(header!, style: TextStyle(color: context.pal.mu, fontSize: 12)),
          Text(item.text, style: const TextStyle(fontSize: 20, height: 1.9)),
          if (item.ref.isNotEmpty) Text('[${item.ref}]', style: TextStyle(color: context.pal.gold, fontSize: 13)),
          if (item.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: muted(context, item.note, size: 12)),
          const SizedBox(height: 8),
          Row(children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: read ? doneGreen : null, foregroundColor: read ? Colors.white : null),
              onPressed: read ? null : () => context.duaWird.recordDua(item.id, item.text),
              icon: Icon(read ? Icons.check_circle : Icons.check, size: 18),
              label: Text(read ? 'قرأته اليوم' : 'قرأته ✓'),
            ),
            const Spacer(),
            IconButton(
              icon: const Icon(Icons.copy, size: 20),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: item.text));
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم النسخ')));
              },
            ),
          ]),
        ]);
        return inDialog ? body : Panel(child: body);
      },
    );
  }
}
