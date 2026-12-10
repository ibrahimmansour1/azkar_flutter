import 'package:azkar/app/context_ext.dart';
import 'package:azkar/features/dhikr/presentation/items_view_model.dart';
import 'package:azkar/features/habits/presentation/habits_view_model.dart';
import 'package:azkar/features/settings/presentation/settings_view_model.dart';
import 'package:azkar/features/wird/presentation/dua_wird_view_model.dart';
import 'package:azkar/features/wird/presentation/quran_wird_view_model.dart';
import 'package:provider/provider.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:azkar/core/audio/audio_service.dart';
import 'package:azkar/core/l10n/l10n.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/data/models/library_data.dart';
import 'package:azkar/data/models/static_data.dart';
import 'package:azkar/features/library/presentation/library_tab.dart';
import 'package:azkar/core/ui/audio_widgets.dart';
import 'package:azkar/core/ui/ui.dart';
import 'package:azkar/features/wird/presentation/wird_view.dart';

class HabitsTab extends StatefulWidget {
  const HabitsTab({super.key});
  @override
  State<HabitsTab> createState() => _HabitsTabState();
}

class _HabitsTabState extends State<HabitsTab> {
  String group = 'azkar';
  int back = 0; // عدد الأيام للخلف (0 = النهاردة)
  String hq = ''; // بحث في أقسام حصن المسلم

  DateTime get day {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day).subtract(Duration(days: back));
  }

  String get dayLabel {
    if (back == 0) return 'اليوم';
    if (back == 1) return 'أمس';
    return '${day.day}/${day.month}';
  }

  double _ratio(DateTime d) {
    final hs = context.habits.habitsOf(group)
            .where((h) => h.appliesOn(d) && (group != 'hisn' || hq.trim().isEmpty || stripAr(h.name).contains(stripAr(hq.trim()))))
            .toList();
    if (hs.isEmpty) return 0;
    return hs.where((h) => context.habits.hDone(h.id, d)).length / hs.length;
  }

  void _open(Habit h) {
    if (h.id == 'quran') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const WirdPage()));
      return;
    }
    if (h.routine != null) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => RoutinePage(cat: h.routine!)));
    } else if (h.hisn != null) {
      final c = Library.hisnById[h.hisn!];
      if (c != null) Navigator.push(context, MaterialPageRoute(builder: (_) => HisnCategoryPage(cat: c, habitId: h.id)));
    } else {
      HapticFeedback.selectionClick();
      context.habits.toggleHabit(h.id, day);
    }
  }

  @override
  Widget build(BuildContext context) {
    context.watch<DuaWirdViewModel>();
    context.watch<HabitsViewModel>();
    context.watch<ItemsViewModel>();
    context.watch<QuranWirdViewModel>();
    context.watch<SettingsViewModel>();
    return ListenableBuilder(
      listenable: context.habits.log,
      builder: (context, _) {
        final d = day;
        final hs = context.habits.habitsOf(group).where((h) => h.appliesOn(d)).toList();
        final doneN = hs.where((h) => context.habits.hDone(h.id, d)).length;
        final week = [for (var i = 6; i >= 0; i--) d.subtract(Duration(days: i))];
        final duas = context.duaWird.duasOn(d);

        return ListView(padding: const EdgeInsets.all(12), children: [
          Row(children: [
            for (final e in [('azkar', 'أذكار اليوم'), ('hisn', 'حصن المسلم'), ('worship', 'العبادات')])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: ChoiceChip(
                    label: SizedBox(width: double.infinity, child: Text(e.$2, textAlign: TextAlign.center)),
                    selected: group == e.$1, selectedColor: context.pal.g, showCheckmark: false,
                    labelStyle: TextStyle(color: group == e.$1 ? context.pal.on : context.pal.tx),
                    onSelected: (_) => setState(() => group = e.$1),
                  ),
                ),
              ),
          ]),
          if (group == 'hisn')
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: TextField(
                decoration: InputDecoration(prefixIcon: Icon(Icons.search), labelText: context.tr('ابحث في أقسام حصن المسلم')),
                onChanged: (v) => setState(() => hq = v),
              ),
            ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(onPressed: back < 30 ? () => setState(() => back++) : null, icon: const Icon(Icons.chevron_right)),
            Text(dayLabel, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            IconButton(onPressed: back > 0 ? () => setState(() => back--) : null, icon: const Icon(Icons.chevron_left)),
          ]),
          Panel(
            child: Row(children: [
              SizedBox(
                width: 64, height: 64,
                child: Stack(alignment: Alignment.center, children: [
                  CircularProgressIndicator(
                    value: hs.isEmpty ? 0 : doneN / hs.length, strokeWidth: 7,
                    color: doneGreen, backgroundColor: context.pal.bd,
                  ),
                  Text(hs.isEmpty ? '–' : '${(doneN / hs.length * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.bold)),
                ]),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('أنجزت $doneN من ${hs.length}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 34,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      for (final w in week)
                        Expanded(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            height: 4 + _ratio(w) * 30,
                            decoration: BoxDecoration(
                              color: _ratio(w) >= 1 ? doneGreen : (_ratio(w) > 0 ? context.pal.gold : context.pal.bd),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                    ]),
                  ),
                ]),
              ),
            ]),
          ),
          if (group == 'azkar')
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.auto_awesome, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text('الأدعية المقروءة: $duas من ${context.settings.duaGoal}', style: const TextStyle(fontWeight: FontWeight.bold))),
                  if (duas >= context.settings.duaGoal) const Icon(Icons.check_circle, color: doneGreen),
                ]),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: (duas / context.settings.duaGoal).clamp(0, 1).toDouble(), minHeight: 8, borderRadius: BorderRadius.circular(8),
                  color: duas >= context.settings.duaGoal ? doneGreen : context.pal.gold, backgroundColor: context.pal.bd,
                ),
              ]),
            ),
          if (group == 'worship')
            Panel(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WirdPage())),
              child: Row(children: [
                const Text('📖', style: TextStyle(fontSize: 26)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('ورد القرآن', style: TextStyle(fontWeight: FontWeight.bold)),
                    muted(context, 'اليوم: ${context.quran.wToday()} من ${context.quran.wGoal} • صفحة ${context.quran.wPos} • ختمات ${context.quran.wKhatmas}', size: 12),
                  ]),
                ),
                Icon(context.quran.wToday() >= context.quran.wGoal ? Icons.check_circle : Icons.chevron_left, color: context.quran.wToday() >= context.quran.wGoal ? doneGreen : context.pal.mu),
              ]),
            ),
          const SizedBox(height: 4),
          GridView.count(
            crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: .86,
            children: [for (final h in hs) _tile(h, d)],
          ),
          const SizedBox(height: 10),
          if (group != 'hisn')
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: () => _manage(context), icon: const Icon(Icons.tune), label: const Text('إدارة العادات'))),
            const SizedBox(width: 8),
            Expanded(child: FilledButton.icon(onPressed: () => _add(context), icon: const Icon(Icons.add), label: const Text('عادة جديدة'))),
          ]),
          if (group == 'azkar') ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(onPressed: () => _hisnPicker(context), icon: const Icon(Icons.menu_book), label: const Text('إضافة من حصن المسلم')),
            ),
          ],
          const SizedBox(height: 20),
        ]);
      },
    );
  }

  Widget _tile(Habit h, DateTime d) {
    final done = context.habits.hDone(h.id, d);
    final color = done ? doneGreen : context.pal.gold;
    final st = context.habits.streak(h);
    return GestureDetector(
      onTap: () => _open(h),
      onLongPress: () => context.habits.toggleHabit(h.id, d),
      child: Container(
        decoration: BoxDecoration(
          color: done ? doneGreen.withValues(alpha: .14) : context.pal.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color, width: done ? 2 : 1.5),
        ),
        padding: const EdgeInsets.all(6),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Stack(clipBehavior: Clip.none, children: [
            Container(
              width: 54, height: 54,
              decoration: BoxDecoration(color: done ? doneGreen : color.withValues(alpha: .16), borderRadius: BorderRadius.circular(16)),
              child: Center(child: habitIcon(context.habits.iconFor(h), size: 28, color: done ? Colors.white : color)),
            ),
            PositionedDirectional(
              top: -6, end: -6,
              child: GestureDetector(
                onTap: () { HapticFeedback.selectionClick(); context.habits.toggleHabit(h.id, d); },
                child: Container(
                  width: 24, height: 24,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: done ? doneGreen : context.pal.card, border: Border.all(color: done ? Colors.white : color, width: 1.5)),
                  child: Icon(Icons.check, size: 15, color: done ? Colors.white : color),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          Text(h.name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, height: 1.3)),
          if (st > 0) Text('🔥 $st', style: TextStyle(fontSize: 11, color: context.pal.mu)),
        ]),
      ),
    );
  }

  Future<void> _add(BuildContext context) async {
    final name = TextEditingController();
    var icon = 'star';
    await showDialog(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(group == 'azkar' ? 'ذكر/عادة جديدة' : 'عبادة جديدة'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('✨ أفكار جاهزة (اضغط لإضافتها)', style: TextStyle(fontSize: 14)),
                children: [
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    for (final i in habitIdeas.where((e) => e.$3 == group))
                      ActionChip(
                        label: Text('${i.$2} ${i.$1}', style: const TextStyle(fontSize: 12)),
                        onPressed: () { context.habits.addCustomHabit(i.$1, i.$2, group); Navigator.pop(c); },
                      ),
                  ]),
                ],
              ),
              TextField(controller: name, decoration: InputDecoration(labelText: context.tr('الاسم'))),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final k = await pickIcon(context, icon);
                  if (k != null) set(() => icon = k);
                },
                icon: habitIcon(icon, size: 22),
                label: const Text('تغيير الأيقونة'),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                final n = name.text.trim();
                if (n.isEmpty) return;
                context.habits.addCustomHabit(n, icon, group);
                Navigator.pop(c);
              },
              child: const Text('إضافة'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _hisnPicker(BuildContext context) async {
    var q = '';
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) {
          final list = Library.hisn.where((x) => q.isEmpty || stripAr(x.name).contains(stripAr(q))).toList();
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .8),
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: TextField(
                      decoration: InputDecoration(prefixIcon: Icon(Icons.search), labelText: context.tr('ابحث في أقسام حصن المسلم')),
                      onChanged: (v) => set(() => q = v),
                    ),
                  ),
                  Expanded(
                    child: ListenableBuilder(
                      listenable: context.habits.log,
                      builder: (c, _) => ListView(children: [
                        for (final x in list)
                          ListTile(
                            leading: Text(hisnIconFor(x.name), style: const TextStyle(fontSize: 22)),
                            title: Text(x.name),
                            subtitle: Text('${x.items.length} ${x.items.length == 1 ? 'ذكر' : 'أذكار'}'),
                            trailing: context.habits.hasHisnHabit(x.id)
                                ? const Icon(Icons.check_circle, color: doneGreen)
                                : const Icon(Icons.add_circle_outline),
                            onTap: context.habits.hasHisnHabit(x.id) ? null : () => context.habits.addHisnHabit(x.id, x.name),
                          ),
                      ]),
                    ),
                  ),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _manage(BuildContext context) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) => ListenableBuilder(
        listenable: context.habits.log,
        builder: (c, _) {
          final all = [...(group == 'azkar' ? azkarHabits : worshipHabits), ...context.habits.custom.where((h) => h.group == group)];
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .75),
              child: ListView(padding: const EdgeInsets.all(12), children: [
                const Text('إظهار / إخفاء العادات', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                for (final h in all)
                  Row(children: [
                    GestureDetector(
                      onTap: () async {
                        final k = await pickIcon(context, context.habits.iconFor(h));
                        if (k != null) context.habits.setIcon(h.id, k);
                      },
                      child: Container(
                        width: 40, height: 40, alignment: Alignment.center,
                        decoration: BoxDecoration(border: Border.all(color: context.pal.bd), borderRadius: BorderRadius.circular(10)),
                        child: habitIcon(context.habits.iconFor(h), size: 22),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(h.name)),
                    if (h.custom) IconButton(icon: const Icon(Icons.delete_outline, color: Color(0xFFB3261E)), onPressed: () => context.habits.removeCustomHabit(h.id)),
                    Switch(value: !context.habits.hidden.contains(h.id), onChanged: (v) => context.habits.setHidden(h.id, !v)),
                  ]),
              ]),
            ),
          );
        },
      ),
    );
  }
}

/// صفحة عدّ أذكار الصباح/المساء/النوم (من تايل العادات).
class RoutinePage extends StatelessWidget {
  final Cat cat;
  const RoutinePage({super.key, required this.cat});
  @override
  Widget build(BuildContext context) {
    context.watch<DuaWirdViewModel>();
    context.watch<HabitsViewModel>();
    context.watch<ItemsViewModel>();
    context.watch<QuranWirdViewModel>();
    context.watch<SettingsViewModel>();
    return Scaffold(
      appBar: gradientAppBar(context, cat.title),
      body: RoutineBody(cat: cat),
    );
  }
}

class RoutineBody extends StatelessWidget {
  final Cat cat;
  const RoutineBody({super.key, required this.cat});
  @override
  Widget build(BuildContext context) {
    context.watch<DuaWirdViewModel>();
    context.watch<HabitsViewModel>();
    context.watch<ItemsViewModel>();
    context.watch<QuranWirdViewModel>();
    context.watch<SettingsViewModel>();
    return ListenableBuilder(
      listenable: context.habits.log,
      builder: (context, _) {
        final list = routines[cat]!;
        var fin = 0;
        for (var i = 0; i < list.length; i++) {
          if (context.items.done(cat, i) >= list[i].count) fin++;
        }
        return ListView(padding: const EdgeInsets.all(12), children: [
          Panel(
            child: Column(children: [
              Row(children: [
                Expanded(child: Text('أنجزت $fin من ${list.length}', style: const TextStyle(fontWeight: FontWeight.bold))),
                OutlinedButton(onPressed: () => context.items.resetDay(cat), child: const Text('إعادة')),
              ]),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: fin / list.length, color: fin == list.length ? doneGreen : context.pal.gold, backgroundColor: context.pal.bd, minHeight: 8, borderRadius: BorderRadius.circular(8)),
            ]),
          ),
          AudioBar(url: _sectionAudio()),
          for (var i = 0; i < list.length; i++) _row(context, list[i], i),
        ]);
      },
    );
  }

  /// صوت قسم حصن المسلم المقابل (تسجيل الصباح والمساء واحد في المصدر).
  String _sectionAudio() {
    final key = switch (cat) { Cat.morning || Cat.evening => 'أذكار الصباح', Cat.sleep => 'أذكار النوم' };
    for (final c in Library.hisn) {
      if (c.name.trim() == key && c.audio.isNotEmpty) return c.audio;
    }
    return '';
  }

  Widget _row(BuildContext context, RItem r, int i) {
    final n = context.items.done(cat, i);
    final ok = n >= r.count;
    return Panel(
      opacity: ok ? .55 : 1,
      onTap: ok ? null : () { HapticFeedback.selectionClick(); context.items.bump(cat, i); },
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(r.text, style: const TextStyle(fontSize: 20, height: 1.8)),
        if (r.note.isNotEmpty) muted(context, r.note),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: LinearProgressIndicator(value: (n / r.count).clamp(0, 1).toDouble(), color: ok ? doneGreen : context.pal.gold, backgroundColor: context.pal.bd, minHeight: 8, borderRadius: BorderRadius.circular(8))),
          const SizedBox(width: 10),
          Text(ok ? '✓' : '$n / ${r.count}', style: const TextStyle(fontWeight: FontWeight.bold)),
        ]),
      ]),
    );
  }
}
