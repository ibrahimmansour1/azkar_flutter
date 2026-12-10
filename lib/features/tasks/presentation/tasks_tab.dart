import 'package:provider/provider.dart';
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/data/models/productivity_models.dart';
import 'package:azkar/data/models/reminder.dart';
import 'package:azkar/features/tasks/presentation/productivity_view_model.dart';
import 'package:azkar/features/reminders/presentation/reminders_view_model.dart';
import 'package:azkar/core/ui/ui.dart';

String mmss(int ms) {
  final s = (ms / 1000).ceil();
  return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
}

class TasksTab extends StatefulWidget {
  const TasksTab({super.key});
  @override
  State<TasksTab> createState() => _TasksTabState();
}

class _TasksTabState extends State<TasksTab> {
  int tv = 0, wkOff = 0;
  String prj = '', q = '';
  bool showDone = false;
  final qa = TextEditingController();

  @override
  void dispose() {
    qa.dispose();
    super.dispose();
  }

  Widget _head(String t, {Color? color, Widget? trailing}) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 2),
        child: Row(children: [Expanded(child: Text(t, style: TextStyle(fontWeight: FontWeight.bold, color: color ?? context.pal.tx))), if (trailing != null) trailing]),
      );

  Widget _quick(TextEditingController c, String due) => TextField(
        controller: c,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          hintText: context.tr('أضف مهمة… مثال: راجع التقرير !1 #عمل غدا 14:30 ~2'),
          prefixIcon: const Icon(Icons.add), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), isDense: true,
        ),
        onSubmitted: (v) async {
          await context.read<Prod>().quickAdd(v, due);
          c.clear();
        },
      );

  Widget row(Task t, {bool virt = false}) {
    final od = !t.done && t.due.isNotEmpty && t.due.compareTo(todayK()) < 0;
    final col = priColors[t.pri.clamp(1, 4).toInt()];
    final subs = t.sub.isEmpty ? '' : '${t.sub.where((s) => s.d).length}/${t.sub.length}';
    return Opacity(
      opacity: virt ? .55 : (t.done ? .6 : 1),
      child: Panel(
        margin: const EdgeInsets.symmetric(vertical: 4),
        onTap: virt ? null : () => editTask(context, t),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GestureDetector(
            onTap: virt ? null : () => context.read<Prod>().toggle(t),
            child: Container(
              width: 26, height: 26, margin: const EdgeInsets.only(left: 10, top: 2),
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: col, width: 2), color: t.done ? col : null),
              child: t.done ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
            ),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.title, style: TextStyle(fontSize: 15, decoration: t.done ? TextDecoration.lineThrough : null)),
              const SizedBox(height: 3),
              Wrap(spacing: 10, runSpacing: 2, children: [
                if (t.due.isNotEmpty) Text('📅 ${dueLabel(t.due)}${t.time.isNotEmpty ? ' • ${t.time}' : ''}', style: TextStyle(fontSize: 11, color: od ? const Color(0xFFD1453B) : context.pal.mu, fontWeight: od ? FontWeight.bold : null)),
                if (t.proj.isNotEmpty) muted(context, '#${t.proj}', size: 11),
                for (final g in t.tags) muted(context, '@$g', size: 11),
                if (subs.isNotEmpty) muted(context, '☑ $subs', size: 11),
                if (t.est > 0 || t.pos > 0) muted(context, '🍅 ${t.pos}${t.est > 0 ? '/${t.est}' : ''}', size: 11),
                if (t.rep.isNotEmpty) muted(context, '🔁 ${repNames[t.rep]}', size: 11),
              ]),
            ]),
          ),
          if (!t.done && !virt)
            InkWell(
              onTap: () {
                context.read<Prod>().pmTask = t.id;
                context.read<Prod>().change();
                setState(() => tv = 4);
              },
              child: const Padding(padding: EdgeInsets.all(4), child: Text('🍅', style: TextStyle(fontSize: 20))),
            ),
        ]),
      ),
    );
  }

  Widget _banner() {
    if (!context.read<Prod>().pmRun || tv == 4) return const SizedBox.shrink();
    return Panel(
      onTap: () => setState(() => tv = 4),
      child: Row(children: [
        const Text('🍅', style: TextStyle(fontSize: 22)),
        const SizedBox(width: 10),
        Expanded(child: Text('${context.read<Prod>().pmMode == 'f' ? 'تركيز' : 'استراحة'} ${mmss(context.read<Prod>().leftMs)}', style: const TextStyle(fontWeight: FontWeight.bold))),
        muted(context, 'فتح'),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: context.read<Prod>(),
      builder: (context, _) {
        final body = switch (tv) { 0 => _today(), 1 => _week(), 2 => _all(), 3 => _matrix(), _ => _pomo() };
        return Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton: tv == 4 ? null : FloatingActionButton.extended(onPressed: () => editTask(context, null), icon: const Icon(Icons.add), label: const Text('مهمة')),
          body: Column(children: [
            SizedBox(
              height: 52,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(12, 8, 12, 0), children: [
                for (final e in [(0, 'اليوم'), (1, 'الأسبوع'), (2, 'الكل'), (3, 'مصفوفة'), (4, '🍅 بومودورو')])
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      label: Text(e.$2), selected: tv == e.$1, selectedColor: context.pal.g, showCheckmark: false,
                      labelStyle: TextStyle(color: tv == e.$1 ? context.pal.on : context.pal.tx),
                      onSelected: (_) => setState(() => tv = e.$1),
                    ),
                  ),
              ]),
            ),
            Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 90), children: [_banner(), ...body])),
          ]),
        );
      },
    );
  }

  // ---------- اليوم ----------
  List<Widget> _today() {
    final T = todayK();
    final od = context.read<Prod>().sorted(context.read<Prod>().open.where((t) => t.due.isNotEmpty && t.due.compareTo(T) < 0));
    final td = context.read<Prod>().sorted(context.read<Prod>().open.where((t) => t.due == T));
    final nd = context.read<Prod>().open.where((t) => t.due.isEmpty).toList()..sort((a, b) => a.pri - b.pri);
    final dn = context.read<Prod>().tasks.where((t) => t.done && dkey(DateTime.fromMillisecondsSinceEpoch(t.doneTs)) == T).toList();
    final dc = context.read<Prod>().doneOn(T), tot = dc + od.length + td.length;
    final pct = tot == 0 ? 0.0 : dc / tot;
    return [
      Panel(
        child: Row(children: [
          SizedBox(
            width: 64, height: 64,
            child: Stack(alignment: Alignment.center, children: [
              CircularProgressIndicator(value: pct, strokeWidth: 7, color: pct >= 1 ? doneGreen : context.pal.gold, backgroundColor: context.pal.bd),
              Text('${(pct * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.bold)),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('أنجزت $dc من $tot', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              muted(context, '🔥 ${context.read<Prod>().streak} يوم متتابع  •  🍅 ${context.read<Prod>().pomosOn(T)} جلسة اليوم'),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 6),
      _quick(qa, T),
      const Padding(padding: EdgeInsets.only(top: 4), child: Text('!1 عاجل • #مشروع • @وسم • غدا / السبت • 14:30 • ~2 بومودورو • كل يوم / كل أسبوع', style: TextStyle(fontSize: 11, color: Colors.grey))),
      if (od.isNotEmpty) ...[
        _head('متأخرة (${od.length})', color: const Color(0xFFD1453B), trailing: TextButton(onPressed: context.read<Prod>().moveOverdueToToday, child: const Text('ترحيل لليوم'))),
        for (final t in od) row(t),
      ],
      if (td.isNotEmpty) ...[_head('اليوم (${td.length})'), for (final t in td) row(t)],
      if (tot == 0 && nd.isEmpty) Padding(padding: const EdgeInsets.only(top: 40), child: Center(child: muted(context, 'لا مهام اليوم 🎉 أضف مهمة من الأعلى.'))),
      if (nd.isNotEmpty) ...[_head('بدون تاريخ (${nd.length})'), for (final t in nd.take(8)) row(t)],
      if (dn.isNotEmpty) ExpansionTile(title: muted(context, 'أنجزت اليوم (${dn.length})'), children: [for (final t in dn) row(t)]),
    ];
  }

  // ---------- الكل ----------
  List<Widget> _all() {
    final nq = q.trim();
    var l = context.read<Prod>().tasks.where((t) => (showDone ? t.done : !t.done) && (prj.isEmpty || t.proj == prj) && (nq.isEmpty || '${t.title} ${t.notes} ${t.tags.join(' ')}'.contains(nq))).toList();
    l = showDone ? (l..sort((a, b) => b.doneTs - a.doneTs)) : context.read<Prod>().sorted(l);
    final openN = context.read<Prod>().open.length, doneN = context.read<Prod>().tasks.where((t) => t.done).length;
    return [
      _quick(qa, ''),
      const SizedBox(height: 8),
      TextField(decoration: InputDecoration(hintText: context.tr('🔍 بحث في المهام'), isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))), onChanged: (v) => setState(() => q = v)),
      SizedBox(
        height: 46,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final p in ['', ...context.read<Prod>().projects])
            Padding(
              padding: const EdgeInsets.only(left: 6, top: 6),
              child: ChoiceChip(
                label: Text(p.isEmpty ? 'الكل' : '#$p'), selected: prj == p, selectedColor: context.pal.g, showCheckmark: false,
                labelStyle: TextStyle(color: prj == p ? context.pal.on : context.pal.tx), onSelected: (_) => setState(() => prj = p),
              ),
            ),
          Padding(padding: const EdgeInsets.only(top: 6), child: ActionChip(label: const Text('＋'), onPressed: _newProject)),
        ]),
      ),
      Row(children: [
        for (final e in [(false, 'المفتوحة ($openN)'), (true, 'المنجزة ($doneN)')])
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: ChoiceChip(
                label: SizedBox(width: double.infinity, child: Text(e.$2, textAlign: TextAlign.center)), selected: showDone == e.$1, selectedColor: context.pal.g, showCheckmark: false,
                labelStyle: TextStyle(color: showDone == e.$1 ? context.pal.on : context.pal.tx), onSelected: (_) => setState(() => showDone = e.$1),
              ),
            ),
          ),
      ]),
      if (l.isEmpty) Padding(padding: const EdgeInsets.only(top: 30), child: Center(child: muted(context, 'لا شيء هنا.'))),
      for (final t in l) row(t),
      if (showDone && l.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: OutlinedButton(onPressed: () { context.read<Prod>().tasks.removeWhere((t) => t.done); context.read<Prod>().change(); }, child: const Text('حذف المنجزة')),
        ),
    ];
  }

  Future<void> _newProject() async {
    final c = TextEditingController();
    final n = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('مشروع جديد'),
        content: TextField(controller: c, autofocus: true),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('إضافة'))],
      ),
    );
    if (n != null && n.isNotEmpty && !context.read<Prod>().projects.contains(n)) {
      context.read<Prod>().projects.add(n);
      context.read<Prod>().change();
    }
  }

  // ---------- مصفوفة أيزنهاور ----------
  List<Widget> _matrix() {
    final near = addK(todayK(), 2);
    final l = context.read<Prod>().open;
    bool imp(Task t) => t.pri <= 2;
    bool urg(Task t) => t.due.isNotEmpty && t.due.compareTo(near) <= 0;
    Widget quad(String h, String sub, Color c, bool Function(Task) f) {
      final x = context.read<Prod>().sorted(l.where(f));
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: context.pal.card, borderRadius: BorderRadius.circular(14), border: Border(top: BorderSide(color: c, width: 4), left: BorderSide(color: context.pal.bd), right: BorderSide(color: context.pal.bd), bottom: BorderSide(color: context.pal.bd))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Text(h, style: const TextStyle(fontWeight: FontWeight.bold)), const SizedBox(width: 6), muted(context, '$sub (${x.length})', size: 12)]),
          if (x.isEmpty) muted(context, '—'),
          for (final t in x) row(t),
        ]),
      );
    }

    return [
      muted(context, 'مصفوفة أيزنهاور: "مهم" = أولوية عاجل/مهم، و"مستعجل" = موعده خلال يومين أو متأخر.', size: 12),
      quad('١ افعلها الآن', 'مهم ومستعجل', const Color(0xFFD1453B), (t) => imp(t) && urg(t)),
      quad('٢ خطّط لها', 'مهم وغير مستعجل', const Color(0xFF246FE0), (t) => imp(t) && !urg(t)),
      quad('٣ فوّضها أو اختصرها', 'مستعجل وغير مهم', const Color(0xFFEB8909), (t) => !imp(t) && urg(t)),
      quad('٤ أجّلها', 'غير مهم وغير مستعجل', const Color(0xFF8A8A8A), (t) => !imp(t) && !urg(t)),
    ];
  }

  // ---------- الأسبوع ----------
  final Map<String, TextEditingController> _dq = {};
  final TextEditingController _wg = TextEditingController();
  TextEditingController _c(String k) => _dq.putIfAbsent(k, () => TextEditingController());

  List<Widget> _week() {
    final base = weekStart(DateTime.now());
    final s = DateTime(base.year, base.month, base.day + wkOff * 7);
    final days = [for (var i = 0; i < 7; i++) DateTime(s.year, s.month, s.day + i)];
    final key = dkey(s), end = dkey(days[6]), T = todayK();
    final goals = context.read<Prod>().wkGoals[key] ?? [];
    final notes = context.read<Prod>().wkNotes[key] ?? {'a': '', 'b': ''};
    final od = context.read<Prod>().open.where((t) => t.due.isNotEmpty && t.due.compareTo(T) < 0).length;
    int inWeek(List<Map<String, dynamic>> l) => l.where((x) {
          final k = dkey(DateTime.fromMillisecondsSinceEpoch((x['ts'] as num).toInt()));
          return k.compareTo(key) >= 0 && k.compareTo(end) <= 0;
        }).length;
    Widget stat(String t, String v, {Color? c}) => Expanded(child: Panel(margin: const EdgeInsets.all(3), child: Column(children: [muted(context, t, size: 12), Text(v, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: c ?? context.pal.g))])));
    final lbl = wkOff == 0 ? 'هذا الأسبوع' : wkOff == -1 ? 'الأسبوع الماضي' : wkOff == 1 ? 'الأسبوع القادم' : '${s.day}/${s.month} – ${days[6].day}/${days[6].month}';
    return [
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton(onPressed: () => setState(() => wkOff--), icon: const Icon(Icons.chevron_right)),
        SizedBox(width: 150, child: Text(lbl, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold))),
        IconButton(onPressed: () => setState(() => wkOff++), icon: const Icon(Icons.chevron_left)),
      ]),
      Row(children: [stat('منجز بالأسبوع', '${inWeek(context.read<Prod>().tlog)}'), stat('🍅 جلسات', '${inWeek(context.read<Prod>().plog)}'), stat('متأخرة', '$od', c: od > 0 ? const Color(0xFFD1453B) : null)]),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [const Expanded(child: Text('🎯 أهداف الأسبوع الكبرى', style: TextStyle(fontWeight: FontWeight.bold))), muted(context, '${goals.where((g) => g['d'] == true).length}/${goals.length}')]),
          for (var i = 0; i < goals.length; i++)
            Row(children: [
              Checkbox(value: goals[i]['d'] == true, activeColor: context.pal.gold, onChanged: (v) { goals[i]['d'] = v == true; context.read<Prod>().change(); }),
              Expanded(child: Text(goals[i]['t'] as String, style: TextStyle(decoration: goals[i]['d'] == true ? TextDecoration.lineThrough : null))),
              IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () { goals.removeAt(i); context.read<Prod>().change(); }),
            ]),
          TextField(
            controller: _wg, decoration: InputDecoration(hintText: context.tr('+ هدف للأسبوع (حتى 5)'), isDense: true),
            onSubmitted: (v) {
              final t = v.trim();
              if (t.isEmpty || goals.length >= 5) return;
              context.read<Prod>().wkGoals.putIfAbsent(key, () => []).add({'t': t, 'd': false});
              _wg.clear();
              context.read<Prod>().change();
            },
          ),
        ]),
      ),
      if (od > 0) OutlinedButton(onPressed: context.read<Prod>().moveOverdueToToday, child: Text('ترحيل $od متأخرة إلى اليوم')),
      for (final d in days) _dayCard(d, T),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('📝 مراجعة الأسبوع', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          TextFormField(key: ValueKey('wa$key'), initialValue: notes['a'], maxLines: 2, decoration: InputDecoration(labelText: context.tr('ما الذي أنجزته وأفرحك؟')), onChanged: (v) { context.read<Prod>().wkNotes.putIfAbsent(key, () => {'a': '', 'b': ''})['a'] = v; context.read<Prod>().change(); }),
          TextFormField(key: ValueKey('wb$key'), initialValue: notes['b'], maxLines: 2, decoration: InputDecoration(labelText: context.tr('ما الذي سأحسّنه الأسبوع القادم؟')), onChanged: (v) { context.read<Prod>().wkNotes.putIfAbsent(key, () => {'a': '', 'b': ''})['b'] = v; context.read<Prod>().change(); }),
        ]),
      ),
    ];
  }

  Widget _dayCard(DateTime d, String T) {
    final k = dkey(d);
    final real = context.read<Prod>().sorted(context.read<Prod>().tasks.where((t) => t.due == k && (t.rep.isEmpty || !t.done)));
    final virt = context.read<Prod>().tasks.where((t) => t.rep.isNotEmpty && t.due != k && context.read<Prod>().occurs(t, k) && k.compareTo(T) > 0).toList();
    final dd = real.where((t) => t.done).length;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: context.pal.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: k == T ? context.pal.gold : context.pal.bd, width: k == T ? 2 : 1)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: Text('${dayNames[jsDay(d)]}  ${d.day}/${d.month}', style: const TextStyle(fontWeight: FontWeight.bold))), muted(context, '$dd/${real.length}')]),
        for (final t in real) row(t),
        for (final t in virt) row(t, virt: true),
        TextField(
          controller: _c(k), style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(hintText: context.tr('+ مهمة ليوم ${dayNames[jsDay(d)]}'), isDense: true, border: InputBorder.none),
          onSubmitted: (v) async { await context.read<Prod>().quickAdd(v, k); _c(k).clear(); },
        ),
      ]),
    );
  }

  // ---------- بومودورو ----------
  List<Widget> _pomo() {
    final T = todayK();
    final left = context.read<Prod>().leftMs, tot = context.read<Prod>().totalMs;
    final focus = context.read<Prod>().pmMode == 'f';
    final Task? cur = context.read<Prod>().tasks.where((t) => t.id == context.read<Prod>().pmTask).firstOrNull;
    final wk = [for (var i = 6; i >= 0; i--) addK(T, -i)];
    final mx = wk.map(context.read<Prod>().pomosOn).fold<int>(4, (m, e) => e > m ? e : m);
    final filled = context.read<Prod>().pmCyc % context.read<Prod>().pmEvery != 0 ? context.read<Prod>().pmCyc % context.read<Prod>().pmEvery : (context.read<Prod>().pmMode == 'l' ? context.read<Prod>().pmEvery : 0);
    Widget numBox(String l, String v) => Expanded(child: Panel(margin: const EdgeInsets.all(3), child: Column(children: [muted(context, l, size: 12), Text(v, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: context.pal.g))])));
    Widget field(String l, int v, void Function(int) f) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: TextFormField(key: ValueKey('$l$v'), initialValue: '$v', keyboardType: TextInputType.number, decoration: InputDecoration(labelText: l, isDense: true), onFieldSubmitted: (s) => f(int.tryParse(s) ?? v)),
          ),
        );
    return [
      Row(children: [
        for (final e in [('f', 'تركيز'), ('s', 'قصيرة'), ('l', 'طويلة')])
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: ChoiceChip(
                label: SizedBox(width: double.infinity, child: Text(e.$2, textAlign: TextAlign.center)), selected: context.read<Prod>().pmMode == e.$1, selectedColor: context.pal.g, showCheckmark: false,
                labelStyle: TextStyle(color: context.read<Prod>().pmMode == e.$1 ? context.pal.on : context.pal.tx), onSelected: (_) => context.read<Prod>().pmSetMode(e.$1),
              ),
            ),
          ),
      ]),
      Panel(
        child: Column(children: [
          const SizedBox(height: 8),
          SizedBox(
            width: 220, height: 220,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox(width: 220, height: 220, child: CircularProgressIndicator(value: (1 - left / tot).clamp(0.0, 1.0).toDouble(), strokeWidth: 12, color: focus ? context.pal.gold : doneGreen, backgroundColor: context.pal.bd)),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text(mmss(left), style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, fontFeatures: [FontFeature.tabularFigures()])),
                muted(context, focus ? 'ركّز' : 'استرح'),
              ]),
            ]),
          ),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var i = 0; i < context.read<Prod>().pmEvery; i++) Container(width: 12, height: 12, margin: const EdgeInsets.symmetric(horizontal: 3), decoration: BoxDecoration(shape: BoxShape.circle, color: i < filled ? context.pal.gold : context.pal.bd))]),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            context.read<Prod>().pmRun
                ? FilledButton.icon(onPressed: context.read<Prod>().pmPause, icon: const Icon(Icons.pause), label: const Text('إيقاف مؤقت'))
                : FilledButton.icon(onPressed: context.read<Prod>().pmStart, icon: const Icon(Icons.play_arrow), label: const Text('ابدأ')),
            const SizedBox(width: 8),
            IconButton.outlined(onPressed: context.read<Prod>().pmReset, icon: const Icon(Icons.refresh)),
            const SizedBox(width: 8),
            OutlinedButton.icon(onPressed: () => context.read<Prod>().finish(true), icon: const Icon(Icons.skip_next), label: const Text('تخطّي')),
          ]),
        ]),
      ),
      if (!focus && context.read<Prod>().pmDh.isNotEmpty) Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [muted(context, 'اغتنم الاستراحة بذكر الله'), const SizedBox(height: 4), Text(context.read<Prod>().pmDh, style: const TextStyle(fontSize: 19, height: 1.9))])),
      Panel(
        onTap: _pickTask,
        child: Row(children: [
          const Text('🎯', style: TextStyle(fontSize: 22)),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [muted(context, 'أعمل الآن على', size: 12), Text(cur?.title ?? 'بدون مهمة محددة', style: const TextStyle(fontWeight: FontWeight.bold))])),
          if (cur != null) muted(context, '🍅 ${cur.pos}${cur.est > 0 ? '/${cur.est}' : ''}'),
          const SizedBox(width: 8),
          muted(context, 'تغيير'),
        ]),
      ),
      if (cur != null) FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: doneGreen), onPressed: () { final t = cur; context.read<Prod>().pmTask = 0; context.read<Prod>().toggle(t); }, icon: const Icon(Icons.check), label: const Text('أنهيت هذه المهمة')),
      Row(children: [numBox('جلسات اليوم', '${context.read<Prod>().pomosOn(T)}'), numBox('دقائق التركيز', '${context.read<Prod>().minutesOn(T)}'), numBox('إجمالي الجلسات', '${context.read<Prod>().plog.length}')]),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('آخر 7 أيام', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          SizedBox(
            height: 90,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final k in wk)
                Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [Text('${context.read<Prod>().pomosOn(k)}', style: const TextStyle(fontSize: 11)), Container(height: 3 + 56.0 * context.read<Prod>().pomosOn(k) / mx, margin: const EdgeInsets.symmetric(horizontal: 4), decoration: BoxDecoration(color: context.pal.g, borderRadius: const BorderRadius.vertical(top: Radius.circular(5)))), muted(context, '${kdate(k).day}', size: 11)])),
            ]),
          ),
        ]),
      ),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('الإعدادات', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Row(children: [field('تركيز (د)', context.read<Prod>().pmF, (v) => context.read<Prod>().setPm(f: v)), field('قصيرة', context.read<Prod>().pmS, (v) => context.read<Prod>().setPm(s: v)), field('طويلة', context.read<Prod>().pmL, (v) => context.read<Prod>().setPm(l: v)), field('كل كم', context.read<Prod>().pmEvery, (v) => context.read<Prod>().setPm(every: v))]),
          DropdownButtonFormField<String>(
            value: builtinSounds.any((s) => s.spec == context.read<Prod>().pmSound) ? context.read<Prod>().pmSound : 'res:bell',
            decoration: InputDecoration(labelText: context.tr('صوت نهاية الجلسة')),
            items: [for (final s in builtinSounds) DropdownMenuItem(value: s.spec, child: Text(s.name))],
            onChanged: (v) { if (v != null) { context.read<Prod>().setPmSound(v); context.read<RemindersViewModel>().preview(v); } },
          ),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('بدء الجلسة التالية تلقائيًا'), value: context.read<Prod>().pmAuto, onChanged: (v) => context.read<Prod>().setPm(auto: v)),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('عدم مقاطعتي أثناء التركيز'), subtitle: const Text('يوقف بوب أب الذكر والدعاء وشاشة الفتح داخل التطبيق'), value: context.read<Prod>().pmQuiet, onChanged: (v) => context.read<Prod>().setPm(quiet: v)),
        ]),
      ),
    ];
  }

  Future<void> _pickTask() async {
    final T = todayK();
    final l = context.read<Prod>().sorted(context.read<Prod>().open)..sort((a, b) => (a.due == T ? 0 : 1) - (b.due == T ? 0 : 1));
    await showModalBottomSheet(
      context: context,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(title: const Text('بدون مهمة'), onTap: () { context.read<Prod>().pmTask = 0; context.read<Prod>().change(); Navigator.pop(c); }),
          for (final t in l.take(40)) ListTile(title: Text('${t.due == T ? '📅 ' : ''}${t.title}'), onTap: () { context.read<Prod>().pmTask = t.id; context.read<Prod>().change(); Navigator.pop(c); }),
        ]),
      ),
    );
  }
}

/// محرر المهمة (إضافة/تعديل).
Future<void> editTask(BuildContext context, Task? existing) async {
  final isNew = existing == null;
  final te = existing?.copy() ?? Task(due: todayK());
  final title = TextEditingController(text: te.title), notes = TextEditingController(text: te.notes);
  final tags = TextEditingController(text: te.tags.join(' ')), est = TextEditingController(text: '${te.est}'), sub = TextEditingController();
  await showModalBottomSheet(
    context: context, isScrollControlled: true, backgroundColor: context.pal.bg,
    builder: (c) => StatefulBuilder(builder: (c, set) {
      Future<void> pickDate() async {
        final d = await showDatePicker(context: c, initialDate: te.due.isEmpty ? DateTime.now() : kdate(te.due), firstDate: DateTime(2020), lastDate: DateTime(2100));
        if (d != null) set(() => te.due = dkey(d));
      }

      Future<void> pickTime() async {
        final t = await showTimePicker(context: c, initialTime: const TimeOfDay(hour: 9, minute: 0));
        if (t != null) set(() => te.time = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
      }

      void commit() {
        te.title = title.text.trim();
        te.notes = notes.text.trim();
        te.tags = tags.text.split(RegExp(r'\s+')).where((x) => x.isNotEmpty).map((x) => x.replaceFirst('@', '')).toList();
        te.est = int.tryParse(est.text) ?? 0;
      }

      return Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(c).viewInsets.bottom + 16),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(isNew ? 'مهمة جديدة' : 'تعديل المهمة', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            TextField(controller: title, decoration: InputDecoration(labelText: context.tr('العنوان'))),
            TextField(controller: notes, maxLines: 2, decoration: InputDecoration(labelText: context.tr('ملاحظات'))),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  value: te.pri, decoration: InputDecoration(labelText: context.tr('الأولوية')),
                  items: [for (var p = 1; p <= 4; p++) DropdownMenuItem(value: p, child: Text(priNames[p]))],
                  onChanged: (v) => set(() => te.pri = v ?? 4),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: context.read<Prod>().projects.contains(te.proj) ? te.proj : '', decoration: InputDecoration(labelText: context.tr('المشروع')),
                  items: [const DropdownMenuItem(value: '', child: Text('— بدون —')), for (final p in context.read<Prod>().projects) DropdownMenuItem(value: p, child: Text(p))],
                  onChanged: (v) => set(() => te.proj = v ?? ''),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: pickDate, icon: const Icon(Icons.event), label: Text(te.due.isEmpty ? 'بدون تاريخ' : dueLabel(te.due)))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(onPressed: pickTime, icon: const Icon(Icons.schedule), label: Text(te.time.isEmpty ? 'الوقت' : te.time))),
              if (te.time.isNotEmpty) IconButton(onPressed: () => set(() => te.time = ''), icon: const Icon(Icons.close, size: 18)),
            ]),
            Wrap(spacing: 6, children: [
              ActionChip(label: const Text('اليوم'), onPressed: () => set(() => te.due = todayK())),
              ActionChip(label: const Text('غدًا'), onPressed: () => set(() => te.due = addK(todayK(), 1))),
              ActionChip(label: const Text('بعد أسبوع'), onPressed: () => set(() => te.due = addK(todayK(), 7))),
              ActionChip(label: const Text('بدون'), onPressed: () => set(() => te.due = '')),
            ]),
            DropdownButtonFormField<String>(
              value: te.rep, decoration: InputDecoration(labelText: context.tr('التكرار')),
              items: const [
                DropdownMenuItem(value: '', child: Text('لا يتكرر')), DropdownMenuItem(value: 'daily', child: Text('يوميًا')),
                DropdownMenuItem(value: 'weekdays', child: Text('أيام العمل (الأحد–الخميس)')), DropdownMenuItem(value: 'days', child: Text('أيام محددة من الأسبوع')),
                DropdownMenuItem(value: 'monthly', child: Text('شهريًا')),
              ],
              onChanged: (v) => set(() {
                te.rep = v ?? '';
                if (te.rep == 'days' && te.repDays.isEmpty) te.repDays = [jsDay(te.due.isEmpty ? DateTime.now() : kdate(te.due))];
              }),
            ),
            if (te.rep == 'days')
              Wrap(spacing: 6, children: [
                for (final d in [6, 0, 1, 2, 3, 4, 5]) FilterChip(label: Text(dayNames[d]), selected: te.repDays.contains(d), onSelected: (v) => set(() => v ? te.repDays.add(d) : te.repDays.remove(d))),
              ]),
            Row(children: [
              Expanded(child: TextField(controller: est, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.tr('🍅 مقدّر')))),
              const SizedBox(width: 8),
              Expanded(flex: 2, child: TextField(controller: tags, decoration: InputDecoration(labelText: context.tr('الوسوم (بمسافة)')))),
            ]),
            const SizedBox(height: 10),
            const Text('المهام الفرعية', style: TextStyle(fontWeight: FontWeight.bold)),
            for (var i = 0; i < te.sub.length; i++)
              Row(children: [
                Checkbox(value: te.sub[i].d, onChanged: (v) => set(() => te.sub[i].d = v == true)),
                Expanded(child: Text(te.sub[i].t, style: TextStyle(decoration: te.sub[i].d ? TextDecoration.lineThrough : null))),
                IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => set(() => te.sub.removeAt(i))),
              ]),
            TextField(
              controller: sub, decoration: InputDecoration(hintText: context.tr('＋ مهمة فرعية ثم Enter'), isDense: true),
              onSubmitted: (v) { if (v.trim().isNotEmpty) set(() { te.sub.add(SubTask(v.trim())); sub.clear(); }); },
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: FilledButton(
                  onPressed: () async {
                    commit();
                    if (te.title.isEmpty) return;
                    await context.read<Prod>().saveTask(te, isNew: isNew);
                    if (c.mounted) Navigator.pop(c);
                  },
                  child: const Text('حفظ'),
                ),
              ),
              if (!isNew) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () async {
                    commit();
                    final d = Task(title: te.title, notes: te.notes, proj: te.proj, due: te.due, time: te.time, rep: te.rep, pri: te.pri, est: te.est, tags: [...te.tags], repDays: [...te.repDays], sub: [for (final s in te.sub) SubTask(s.t)]);
                    await context.read<Prod>().saveTask(d, isNew: true);
                    if (c.mounted) Navigator.pop(c);
                  },
                  child: const Text('نسخ'),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFB3261E)),
                  onPressed: () async { await context.read<Prod>().deleteTask(existing!); if (c.mounted) Navigator.pop(c); },
                  child: const Text('حذف'),
                ),
              ],
            ]),
          ]),
        ),
      );
    }),
  );
}
