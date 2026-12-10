import 'package:provider/provider.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/data/models/static_data.dart';
import 'package:azkar/features/prayer_wird/data/prayer_wird_vm.dart';
import 'package:azkar/features/prayer_wird/domain/prayer_task.dart';
import 'package:azkar/features/reading_wird/data/reading_content.dart';
import 'package:azkar/features/reading_wird/data/reading_vm.dart';
import 'package:azkar/features/reading_wird/presentation/reading_reader.dart';
import 'package:azkar/core/ui/ui.dart';

/// شاشة مستقلة لكل ورد: kind = 'tafsir' أو 'riyad'.
class ReadingWirdPage extends StatelessWidget {
  final String kind;
  const ReadingWirdPage(this.kind, {super.key});

  bool get tafsir => kind == 'tafsir';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: gradientAppBar(context, readingKinds[kind]!),
      body: ListenableBuilder(
        listenable: Listenable.merge([context.read<ReadingVm>(), context.read<PrayerWirdVm>()]),
        builder: (context, _) {
          final r = context.read<ReadingVm>().plans[kind];
          return ListView(padding: const EdgeInsets.fromLTRB(14, 10, 14, 80), children: [r == null ? _Setup(kind) : _Dashboard(kind, r)]);
        },
      ),
    );
  }
}

// ───────────────────────── إنشاء الخطة ─────────────────────────
class _Setup extends StatefulWidget {
  final String kind;
  const _Setup(this.kind);
  @override
  State<_Setup> createState() => _SetupState();
}

class _SetupState extends State<_Setup> {
  String book = tafsirBooks.first.$1;
  double goal = 5;
  int surah = 1;
  final ayah = TextEditingController(text: '1');
  final start = TextEditingController(text: '1');

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind, tafsir = kind == 'tafsir';
    return Column(children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(gradient: LinearGradient(colors: [context.pal.gm, context.pal.gd], begin: Alignment.topRight, end: Alignment.bottomLeft), borderRadius: BorderRadius.circular(20)),
        child: Row(children: [
          Icon(tafsir ? Icons.menu_book : Icons.auto_stories, size: 40, color: Colors.white),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tafsir ? 'ورد التفسير' : 'ورد رياض الصالحين', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20)),
              const SizedBox(height: 4),
              Text(tafsir ? 'اقرأ تفسير القرآن صفحةً صفحة، مع نص الآيات داخل التطبيق.' : 'اقرأ كتاب النووي بابًا بابًا (362 بابًا) داخل التطبيق.', style: TextStyle(color: Colors.white.withValues(alpha: .85), fontSize: 13)),
            ]),
          ),
        ]),
      ),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (tafsir) ...[
            const Text('اختر التفسير', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 4, children: [for (final b in tafsirBooks) ChoiceChip(label: Text(b.$2), selected: book == b.$1, onSelected: (_) => setState(() => book = b.$1))]),
            const SizedBox(height: 14),
          ],
          Text('كم ${tafsir ? 'آية' : 'حديثًا'} في اليوم؟', style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          GoalChips(kind: kind, goal: goal, onPick: (g) => setState(() => goal = g)),
          const SizedBox(height: 6),
          muted(context, _eta(kind, goal), size: 12),
          const SizedBox(height: 10),
          if (tafsir) ...[
            DropdownButtonFormField<int>(
              value: surah, isExpanded: true, decoration: const InputDecoration(labelText: 'أبدأ من سورة'),
              items: [for (var i = 0; i < 114; i++) DropdownMenuItem(value: i + 1, child: Text('${i + 1}. ${surahNames[i]}'))],
              onChanged: (v) => setState(() => surah = v!),
            ),
            TextField(controller: ayah, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'من الآية (1–${surahAyahs[surah - 1]})')),
          ] else
            TextField(controller: start, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'أبدأ من حديث رقم (1–1774)')),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => context.read<ReadingVm>().create(kind, tafsir ? book : 'riyad', goal, tafsir ? ayahIndex(surah, int.tryParse(ayah.text) ?? 1).toDouble() : (double.tryParse(start.text) ?? 1), readingTotals[kind]!),
              child: const Text('ابدأ الخطة'),
            ),
          ),
        ]),
      ),
    ]);
  }

  String _eta(String kind, double g) {
    final days = (readingTotals[kind]! / g).ceil().clamp(1, 99999);
    final m = days >= 60 ? '≈ ${(days / 30).round()} شهرًا' : '$days يومًا';
    return 'تُتمّه خلال $m بهذا المعدّل';
  }
}

/// اختيار الهدف اليومي: أرقام جاهزة + «غير ذلك» لعدد حر.
class GoalChips extends StatelessWidget {
  final String kind;
  final double goal;
  final void Function(double) onPick;
  const GoalChips({super.key, required this.kind, required this.goal, required this.onPick});
  @override
  Widget build(BuildContext context) {
    final preset = readingGoals[kind]!;
    final custom = !preset.contains(goal);
    return Wrap(spacing: 8, children: [
      for (final g in preset) ChoiceChip(label: Text(fmtUnits(g, kind)), selected: goal == g, onSelected: (_) => onPick(g)),
      ChoiceChip(label: Text(custom ? fmtUnits(goal, kind) : 'غير ذلك…'), selected: custom, onSelected: (_) => _ask(context)),
    ]);
  }

  Future<void> _ask(BuildContext context) async {
    final c = TextEditingController(text: goal.round().toString());
    await showDialog(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('عدد ${kind == 'tafsir' ? 'الآيات' : 'الأحاديث'} يوميًا'),
        content: TextField(controller: c, autofocus: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'من 1 إلى 200')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(onPressed: () { final v = int.tryParse(c.text.trim()); Navigator.pop(d); if (v != null && v >= 1) onPick(v.clamp(1, 200).toDouble()); }, child: const Text('حفظ')),
        ],
      ),
    );
  }
}

// ───────────────────────── لوحة الورد ─────────────────────────
class _Dashboard extends StatelessWidget {
  final String kind;
  final ReadingPlan r;
  const _Dashboard(this.kind, this.r);

  bool get tafsir => kind == 'tafsir';

  String _where() {
    if (tafsir) {
      final (s, a) = ayahAt(r.pos.round());
      return 'سورة ${surahNames[s - 1]} • آية $a';
    }
    return 'حديث ${r.pos.round()} من ${r.total.round()}';
  }

  @override
  Widget build(BuildContext context) {
    final d = context.read<ReadingVm>().doneToday(kind), ok = d >= r.goal;
    final pct = ((r.pos - 1) / r.total).clamp(0.0, 1.0);
    final links = context.read<PrayerWirdVm>().tasks.where((t) => t.kind == kind).toList();
    return Column(children: [
      // بطاقة رئيسية
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(gradient: LinearGradient(colors: [context.pal.gm, context.pal.gd], begin: Alignment.topRight, end: Alignment.bottomLeft), borderRadius: BorderRadius.circular(22)),
        child: Column(children: [
          Row(children: [
            SizedBox(
              width: 84, height: 84,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox.expand(child: CircularProgressIndicator(value: pct, strokeWidth: 7, color: context.pal.gold, backgroundColor: Colors.white.withValues(alpha: .2))),
                Text('${(pct * 100).round()}%', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
              ]),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(bookName(kind, r.book), style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17)),
                const SizedBox(height: 4),
                Text(_where(), style: TextStyle(color: Colors.white.withValues(alpha: .9))),
                Text('يتبقى نحو ${context.read<ReadingVm>().daysLeft(kind)} يومًا${r.cyc > 0 ? ' • ختمتَه ${r.cyc} مرة' : ''}', style: TextStyle(color: Colors.white.withValues(alpha: .75), fontSize: 12)),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            for (final (n, on) in context.read<ReadingVm>().last7(kind))
              Expanded(
                child: Column(children: [
                  Container(width: 22, height: 22, decoration: BoxDecoration(shape: BoxShape.circle, color: on ? context.pal.gold : Colors.white.withValues(alpha: .15)), child: on ? Icon(Icons.check, size: 15, color: context.pal.gd) : null),
                  const SizedBox(height: 3),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(n, style: TextStyle(color: Colors.white.withValues(alpha: .75), fontSize: 10))),
                ]),
              ),
          ]),
        ]),
      ),
      const SizedBox(height: 10),
      // ورد اليوم
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(ok ? Icons.check_circle : Icons.today, color: ok ? context.pal.g : context.pal.gold),
            const SizedBox(width: 8),
            Expanded(child: Text(ok ? 'أنجزتَ وردك اليوم، تقبّل الله' : 'وردك اليوم: ${fmtUnits(r.goal, kind)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: FilledButton.icon(icon: const Icon(Icons.menu_book), label: Text(ok ? 'اقرأ مرة أخرى' : 'اقرأ الآن'), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReadingReader(kind))))),
            const SizedBox(width: 8),
            OutlinedButton(onPressed: ok ? () => context.read<ReadingVm>().read(kind, -1) : () => context.read<ReadingVm>().read(kind, 1), child: Text(ok ? 'تراجع' : 'قرأتها')),
          ]),
        ]),
      ),
      // الإجراءات
      Panel(
        margin: const EdgeInsets.symmetric(vertical: 5),
        child: Column(children: [
          _tile(context, Icons.alarm, 'اربطه بصلاة', links.isEmpty ? 'تذكير بعد الصلاة التي تختارها' : links.map((t) => wirdPrayers.firstWhere((p) => p.$1 == t.prayer).$2).join(' • '), () => _link(context, links)),
          _tile(context, Icons.travel_explore, tafsir ? 'اذهب إلى سورة' : 'فهرس الأبواب', tafsir ? 'اختر سورة وآية وابدأ منها' : 'ابحث عن باب وابدأ منه', () => tafsir ? _gotoSurah(context) : _gotoChapter(context)),
          _tile(context, Icons.flag, 'الهدف اليومي', fmtUnits(r.goal, kind), () => _goal(context)),
          if (tafsir) _tile(context, Icons.auto_stories, 'التفسير المعتمد', bookName(kind, r.book), () => _book(context)),
          _tile(context, Icons.delete_outline, 'حذف الخطة', 'يمسح التقدّم المسجَّل', () => _confirmDelete(context), danger: true),
        ]),
      ),
    ]);
  }

  Widget _tile(BuildContext context, IconData i, String t, String sub, VoidCallback f, {bool danger = false}) => ListTile(
        dense: true, contentPadding: EdgeInsets.zero,
        leading: Icon(i, color: danger ? const Color(0xFFB3261E) : context.pal.g),
        title: Text(t, style: TextStyle(fontWeight: FontWeight.w600, color: danger ? const Color(0xFFB3261E) : null)),
        subtitle: muted(context, sub, size: 12),
        trailing: const Icon(Icons.chevron_left, size: 18),
        onTap: f,
      );

  void _sheet(BuildContext context, Widget Function(BuildContext) b) => showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: context.pal.bg, builder: b);

  void _goal(BuildContext context) => _sheet(context, (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('الهدف اليومي', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 10),
            GoalChips(kind: kind, goal: r.goal, onPick: (g) { Navigator.pop(c); context.read<ReadingVm>().edit(kind, goal: g); }),
          ]),
        ),
      ));

  void _book(BuildContext context) => _sheet(context, (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final b in tafsirBooks) RadioListTile<String>(value: b.$1, groupValue: r.book, title: Text(b.$2), onChanged: (_) { Navigator.pop(c); context.read<ReadingVm>().edit(kind, book: b.$1); }),
        ]),
      ));

  void _link(BuildContext context, List<PrayerTask> links) => _sheet(context, (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('اربطه بصلاة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            muted(context, 'يذكّرك بعد الصلاة بـ 10 دقائق، وتأشير المهمة يحسب ورد اليوم.', size: 12),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final p in wirdPrayers)
                FilterChip(
                  label: Text(p.$2),
                  selected: links.any((t) => t.prayer == p.$1),
                  onSelected: (on) {
                    Navigator.pop(c);
                    if (on) {
                      context.read<PrayerWirdVm>().add(PrayerTask(id: context.read<PrayerWirdVm>().nextId(), prayer: p.$1, kind: kind, offset: 10, title: readingKinds[kind]!));
                    } else {
                      for (final t in links.where((t) => t.prayer == p.$1)) { context.read<PrayerWirdVm>().remove(t); }
                    }
                  },
                ),
            ]),
          ]),
        ),
      ));

  void _gotoSurah(BuildContext context) => _sheet(context, (c) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * .7,
          child: ListView.builder(
            itemCount: 114,
            itemBuilder: (_, i) => ListTile(
              dense: true,
              leading: CircleAvatar(radius: 14, backgroundColor: context.pal.g.withValues(alpha: .12), child: Text('${i + 1}', style: TextStyle(fontSize: 11, color: context.pal.g))),
              title: Text(surahNames[i]),
              trailing: muted(context, '${surahAyahs[i]} آية', size: 12),
              onTap: () { Navigator.pop(c); _askAyah(context, i + 1); },
            ),
          ),
        ),
      ));

  Future<void> _askAyah(BuildContext context, int surah) async {
    final c = TextEditingController(text: '1');
    await showDialog(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('سورة ${surahNames[surah - 1]}'),
        content: TextField(controller: c, autofocus: true, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'من الآية (1–${surahAyahs[surah - 1]})')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(onPressed: () { final a = int.tryParse(c.text.trim()) ?? 1; Navigator.pop(d); context.read<ReadingVm>().setPos(kind, ayahIndex(surah, a).toDouble()); }, child: const Text('انتقل')),
        ],
      ),
    );
  }

  void _gotoChapter(BuildContext context) => _sheet(context, (c) => _ChapterIndex(onPick: (u) { Navigator.pop(c); context.read<ReadingVm>().setPos(kind, u.toDouble()); }));

  void _confirmDelete(BuildContext context) => showDialog(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('حذف الخطة؟'),
          content: const Text('سيُمسح موضعك وسجلّ القراءة لهذا الورد.'),
          actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')), FilledButton(onPressed: () { Navigator.pop(d); context.read<ReadingVm>().delete(kind); }, child: const Text('حذف'))],
        ),
      );
}

class _ChapterIndex extends StatefulWidget {
  final void Function(int) onPick;
  const _ChapterIndex({required this.onPick});
  @override
  State<_ChapterIndex> createState() => _ChapterIndexState();
}

class _ChapterIndexState extends State<_ChapterIndex> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * .75,
          child: FutureBuilder<RiyadData>(
            future: context.read<ReadingContent>().riyad(),
            builder: (c, snap) {
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final l = snap.data!.chapters;
              final idx = [for (var i = 0; i < l.length; i++) if (q.isEmpty || ((l[i]['t'] ?? '') as String).contains(q)) i];
              return Column(children: [
                Padding(padding: const EdgeInsets.all(12), child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'ابحث في الأبواب'), onChanged: (v) => setState(() => q = v.trim()))),
                Expanded(
                  child: ListView.builder(
                    itemCount: idx.length,
                    itemBuilder: (_, k) {
                      final i = idx[k];
                      return ListTile(
                        dense: true,
                        leading: CircleAvatar(radius: 14, backgroundColor: context.pal.g.withValues(alpha: .12), child: Text('${i + 1}', style: TextStyle(fontSize: 10, color: context.pal.g))),
                        title: Text((l[i]['t'] ?? '') as String),
                        subtitle: muted(context, (l[i]['b'] ?? '') as String, size: 11),
                        onTap: () => widget.onPick((l[i]['u'] as num).toInt() + 1),
                      );
                    },
                  ),
                ),
              ]);
            },
          ),
        ),
      ),
    );
  }
}
