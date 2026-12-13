import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/core/ui/ui.dart';
import 'package:azkar/features/muhasaba/domain/library.dart' show ItemType;
import 'package:azkar/features/muhasaba/domain/models.dart';
import 'package:azkar/features/muhasaba/domain/rewards.dart';
import 'package:azkar/features/muhasaba/domain/scoring.dart';
import 'package:azkar/features/muhasaba/presentation/customize_page.dart';
import 'package:azkar/features/muhasaba/presentation/item_controls.dart';
import 'package:azkar/features/muhasaba/presentation/muhasaba_view_model.dart';
import 'package:azkar/features/muhasaba/presentation/onboarding_page.dart';
import 'package:azkar/features/muhasaba/presentation/reports_page.dart';
import 'package:azkar/features/muhasaba/presentation/rewards_page.dart';
import 'package:azkar/features/time/presentation/time_page.dart';

/// محاسبتي: تسجيل اليوم، الدرجة، السلسلة، النقاط، والمراجعة المسائية. نبرة هادئة بلا لوم.
class MuhasabaPage extends StatefulWidget {
  const MuhasabaPage({super.key});
  @override
  State<MuhasabaPage> createState() => _MuhasabaPageState();
}

class _MuhasabaPageState extends State<MuhasabaPage> with WidgetsBindingObserver {
  final _note = TextEditingController();
  bool _dismissFewer = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<MuhasabaViewModel>().refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _note.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) context.read<MuhasabaViewModel>().refresh();
  }

  void _push(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MuhasabaViewModel>();
    if (!vm.ready) return Scaffold(appBar: gradientAppBar(context, 'محاسبتي'), body: const Center(child: CircularProgressIndicator()));
    if (!vm.onboarded) return const OnboardingPage();
    final t = vm.today;
    return Scaffold(
      backgroundColor: context.pal.bg,
      appBar: gradientAppBar(context, 'محاسبتي', actions: [
        PopupMenuButton<String>(
          key: const Key('muh_menu'),
          onSelected: (v) {
            switch (v) {
              case 'custom': _push(const CustomizePage());
              case 'rewards': _push(const RewardsPage());
              case 'reports': _push(const ReportsPage());
              case 'time': _push(const TimePage());
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'custom', child: Text('تخصيص المحاسبة')),
            PopupMenuItem(value: 'rewards', child: Text('المكافآت والعقوبات')),
            PopupMenuItem(value: 'reports', child: Text('التقارير وتاريخ بنودي')),
            PopupMenuItem(value: 'time', child: Text('وقتك')),
          ],
        ),
      ]),
      body: t == null
          ? Center(child: muted(context, 'جاري التجهيز…'))
          : ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 32), children: [
              _header(vm),
              for (final p in vm.openPending) _pending(vm, p),
              if (vm.suggestFewerItems && !_dismissFewer) _fewer(vm),
              if (t.excusedDay) Panel(child: Text('اليوم ده يوم عذر: مش محسوب ولا بيكسر سلسلتك.', style: TextStyle(color: context.pal.mu))),
              ..._items(vm, t),
              const SizedBox(height: 8),
              _footer(vm, t),
              const SizedBox(height: 12),
              _timeCard(),
            ]),
    );
  }

  Widget _header(MuhasabaViewModel vm) {
    final s = vm.liveScore;
    return Panel(
      child: Row(children: [
        SizedBox(
          width: 86, height: 86,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox(width: 86, height: 86, child: CircularProgressIndicator(key: const Key('score_ring'), value: (s ?? 0) / 100, strokeWidth: 8, backgroundColor: context.pal.bd, color: (s ?? 0) >= vm.threshold ? doneGreen : context.pal.g)),
            Text(s == null ? '—' : '$s', key: const Key('score_text'), style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: context.pal.tx)),
          ]),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(vm.today?.reviewed == true ? dayMessage(vm.today?.score, excused: vm.today?.excusedDay == true) : 'درجة يومك لحد دلوقتي', style: TextStyle(fontWeight: FontWeight.w700, color: context.pal.tx)),
            const SizedBox(height: 8),
            Wrap(spacing: 14, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.local_fire_department, size: 18, color: Colors.orange), const SizedBox(width: 4), Text('${vm.streak}', key: const Key('streak_text'), style: const TextStyle(fontWeight: FontWeight.w800))]),
              Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.stars_rounded, size: 18, color: context.pal.gold), const SizedBox(width: 4), Text('${vm.balance}', key: const Key('points_text'), style: const TextStyle(fontWeight: FontWeight.w800))]),
            ]),
            if (vm.recentEditNote != null) Padding(padding: const EdgeInsets.only(top: 6), child: muted(context, vm.recentEditNote!, size: 12)),
          ]),
        ),
      ]),
    );
  }

  Widget _pending(MuhasabaViewModel vm, PendingConsequence p) => Panel(
        key: Key('pending_${p.id}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('خطوة اخترتها بنفسك', style: TextStyle(fontWeight: FontWeight.w800, color: context.pal.tx)),
          const SizedBox(height: 4),
          Text(p.title),
          const SizedBox(height: 8),
          Row(children: [
            FilledButton(key: Key('pdone_${p.id}'), onPressed: () => vm.resolvePending(p.id, PendingStatus.done), child: const Text('تمّت')),
            const SizedBox(width: 8),
            TextButton(key: Key('pwaive_${p.id}'), onPressed: () => vm.resolvePending(p.id, PendingStatus.waived), child: const Text('مش قادر النهارده')),
          ]),
        ]),
      );

  Widget _fewer(MuhasabaViewModel vm) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('البنود كتير على وقتك. تحب نقلّلهم لـ7 ونجرب؟'),
          Row(children: [
            TextButton(onPressed: () => _push(const CustomizePage()), child: const Text('خلّينا نقلّل')),
            TextButton(onPressed: () => setState(() => _dismissFewer = true), child: const Text('مش دلوقتي')),
          ]),
        ]),
      );

  List<Widget> _items(MuhasabaViewModel vm, DayRecord t) {
    final date = kdateOf(t.date);
    final out = <Widget>[];
    for (final it in t.items.where((i) => !i.isUpgrade)) {
      final applies = it.appliesOn(date);
      if (!applies) continue;
      final e = t.entries[it.id];
      final ups = [for (final u in t.items) if (u.parent == it.id) u];
      final locked = vm.isAutoNow(it) || t.reviewed && false;
      out.add(Panel(
        key: Key('item_${it.id}'),
        opacity: e?.excused == true ? .5 : 1,
        // بند نعم/لا: الضغط على أي مكان في البطاقة يعمل مثل الدائرة
        onTap: it.type == ItemType.yesNo && !locked && e?.excused != true
            ? () => _onChanged(vm, it, (e ?? const Entry()).copyWith(v: (e?.v ?? 0) >= 1 ? 0 : 1))
            : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(it.name, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: context.pal.tx)),
                const SizedBox(height: 2),
                Row(children: [
                  _badge(vm.verifyBadge(it)),
                  const SizedBox(width: 6),
                  Text('${it.points} نقطة', style: TextStyle(fontSize: 11, color: context.pal.mu)),
                ]),
              ]),
            ),
            if (e?.excused == true) const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Text('معذور')) else ItemControl(item: it, entry: e, locked: locked, onChanged: (n) => _onChanged(vm, it, n)),
            PopupMenuButton<String>(
              key: Key('imenu_${it.id}'),
              padding: EdgeInsets.zero,
              icon: Icon(Icons.more_vert, size: 18, color: context.pal.mu),
              onSelected: (_) => vm.excuseItem(it.id, e?.excused != true),
              itemBuilder: (_) => [PopupMenuItem(value: 'x', child: Text(e?.excused == true ? 'ارجّعه للحساب' : 'معذور النهارده'))],
            ),
          ]),
          if (it.desc.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: muted(context, it.desc, size: 12)),
          if (ups.isNotEmpty && e?.excused != true)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(children: [
                for (final u in ups)
                  UpgradeRow(up: u, parent: it, value: e?.up[u.id] ?? 0, onChanged: (v) => vm.setEntry(it.id, (e ?? const Entry()).copyWith(up: {...?e?.up, u.id: v}))),
              ]),
            ),
        ]),
      ));
    }
    return out;
  }

  Future<void> _onChanged(MuhasabaViewModel vm, VItem it, Entry n) async {
    await vm.setEntry(it.id, n);
    if (it.sensitive && n.v < 1 && mounted) {
      // بدل أي عقوبة: كارت استغفار هادئ
      showModalBottomSheet(
        context: context,
        builder: (_) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('كلنا بنغلط', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: context.pal.tx)),
            const SizedBox(height: 8),
            const Text('«وَهُوَ الَّذِي يَقْبَلُ التَّوْبَةَ عَنْ عِبَادِهِ». استغفر الله واستكمل يومك، والسلسلة مكملة.', textAlign: TextAlign.center),
            const SizedBox(height: 10),
            FilledButton(onPressed: () => Navigator.pop(context), child: const Text('أستغفر الله')),
          ]),
        ),
      );
    }
  }

  Widget _badge(String s) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        decoration: BoxDecoration(color: context.pal.g.withValues(alpha: .12), borderRadius: BorderRadius.circular(8)),
        child: Text(s, style: TextStyle(fontSize: 10.5, color: context.pal.g)),
      );

  Widget _footer(MuhasabaViewModel vm, DayRecord t) {
    if (_note.text != t.note && !_noteFocused) _note.text = t.note;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('المراجعة المسائية', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: context.pal.tx)),
        const SizedBox(height: 6),
        Focus(
          onFocusChange: (f) => _noteFocused = f,
          child: TextField(
            key: const Key('day_note'),
            controller: _note,
            maxLines: 2,
            decoration: const InputDecoration(hintText: 'ملاحظة لنفسك عن اليوم (اختياري)', border: OutlineInputBorder()),
            onChanged: vm.setNote,
          ),
        ),
        SwitchListTile(
          key: const Key('day_excuse'),
          contentPadding: EdgeInsets.zero,
          title: const Text('اليوم ده يوم عذر (سفر/مرض)'),
          value: t.excusedDay,
          onChanged: vm.setDayExcused,
        ),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const Key('close_day'),
            onPressed: () async {
              final msg = await vm.closeToday();
              if (!mounted) return;
              await showDialog<void>(
                context: context,
                builder: (d) => AlertDialog(
                  title: Text(t.excusedDay ? 'يوم عذر' : 'درجة اليوم: ${vm.today?.score ?? '—'}'),
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(msg, key: const Key('close_msg')),
                    if (vm.openPending.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text('اخترت لنفسك: ${vm.openPending.first.title}', style: TextStyle(color: context.pal.mu)),
                    ],
                  ]),
                  actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('تمام'))],
                ),
              );
            },
            child: Text(t.reviewed ? 'حدّث المراجعة' : 'قفّل يومي'),
          ),
        ),
      ]),
    );
  }

  bool _noteFocused = false;

  Widget _timeCard() => Panel(
        key: const Key('time_card'),
        onTap: () => _push(const TimePage()),
        child: Row(children: [
          Icon(Icons.hourglass_bottom_rounded, color: context.pal.g),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('وقتك', style: TextStyle(fontWeight: FontWeight.w800, color: context.pal.tx)),
            muted(context, 'شوف وقتك على الموبايل بهدوء، وحدّد حدودك بنفسك'),
          ])),
          Icon(Icons.chevron_left_rounded, color: context.pal.mu),
        ]),
      );
}
