import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/core/ui/ui.dart';
import 'package:azkar/features/muhasaba/domain/draft.dart';
import 'package:azkar/features/muhasaba/domain/library.dart';
import 'package:azkar/features/muhasaba/domain/models.dart';
import 'package:azkar/features/muhasaba/domain/presets.dart';
import 'package:azkar/features/muhasaba/presentation/muhasaba_view_model.dart';
import 'package:azkar/features/muhasaba/presentation/versions_page.dart';

/// «تخصيص المحاسبة» (ملحق §7). [simple] = نسخة أول تشغيل المبسّطة (بدون بحث/تصنيفات).
class CustomizePage extends StatefulWidget {
  final Draft? initial;
  final bool simple;
  final ValueChanged<Draft>? onDone; // لأول تشغيل: يستلم المسودة بدل الحفظ المباشر
  const CustomizePage({super.key, this.initial, this.simple = false, this.onDone});
  @override
  State<CustomizePage> createState() => _CustomizePageState();
}

class _CustomizePageState extends State<CustomizePage> {
  late Draft d;
  String q = '';
  Group? chip;
  bool _hint = true;
  final _expanded = <String>{};

  @override
  void initState() {
    super.initState();
    d = widget.initial ?? context.read<MuhasabaViewModel>().draftFromCurrent();
  }

  MuhasabaViewModel get vm => context.read<MuhasabaViewModel>();

  void _set(Draft n) => setState(() => d = n);

  Future<void> _applyPreset(Preset p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('باقة (${p.name})'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p.forWhom),
          const SizedBox(height: 8),
          const Text('هتشيل بنودك الحالية وتستخدم الباقة دي؟ تقدر ترجع لبنودك في أي وقت من «تاريخ بنودي».'),
          if (p.warning != null) ...[const SizedBox(height: 8), Text(p.warning!, style: const TextStyle(color: Colors.orange))],
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لا')),
          FilledButton(key: const Key('preset_ok'), onPressed: () => Navigator.pop(c, true), child: const Text('استخدمها')),
        ],
      ),
    );
    if (ok == true) _set(Draft.fromPreset(p));
  }

  Future<void> _toggle(ItemSpec s, bool on) async {
    if (on) {
      if (!d.canAdd) {
        _snack('وصلت للحد الأقصى 20 بند. كتير أوي، الأفضل 7–10 بنود تركّز عليهم.');
        return;
      }
      _set(d.toggle(s));
    } else {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('تشيل «${s.name}»؟'),
          content: const Text('تاريخها هيفضل محفوظ.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لا')),
            FilledButton(key: const Key('remove_ok'), onPressed: () => Navigator.pop(c, true), child: const Text('شيل')),
          ],
        ),
      );
      if (ok == true) _set(d.toggle(s));
    }
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _standalone(VItem up) async {
    final base = d.find(up.parent!);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('بند مستقل؟'),
        content: Text('كده ${base?.name ?? 'البند الأساسي'} هتتحسب مرتين. تحب نكمل؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لا')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('كمّل')),
        ],
      ),
    );
    if (ok == true) _set(d.makeStandalone(up.id));
  }

  Future<void> _addCustom() async {
    if (!d.canAdd) {
      _snack('وصلت للحد الأقصى 20 بند. كتير أوي، الأفضل 7–10 بنود تركّز عليهم.');
      return;
    }
    final name = TextEditingController(), desc = TextEditingController();
    var type = ItemType.yesNo;
    var weight = 3.0;
    var target = 1;
    final s = await showDialog<ItemSpec?>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('بند من عندي'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(key: const Key('cust_name'), controller: name, decoration: const InputDecoration(labelText: 'الاسم')),
              TextField(controller: desc, decoration: const InputDecoration(labelText: 'وصف (اختياري)')),
              const SizedBox(height: 8),
              DropdownButton<ItemType>(
                value: type, isExpanded: true,
                items: [for (final t in ItemType.values) DropdownMenuItem(value: t, child: Text(t.title))],
                onChanged: (v) => set(() { type = v!; target = (type == ItemType.count || type == ItemType.duration) ? 10 : 1; }),
              ),
              if (type == ItemType.count || type == ItemType.duration)
                Row(children: [
                  Text(type == ItemType.count ? 'الهدف:' : 'المدة (دقيقة):'),
                  IconButton(icon: const Icon(Icons.remove), onPressed: () => set(() => target = (target - 1).clamp(1, 10000))),
                  Text('$target'),
                  IconButton(icon: const Icon(Icons.add), onPressed: () => set(() => target = (target + 1).clamp(1, 10000))),
                ]),
              Row(children: [const Text('الوزن:'), Expanded(child: Slider(value: weight, min: 1, max: 10, divisions: 9, label: '${weight.round()}', onChanged: (v) => set(() => weight = v)))]),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
            FilledButton(
              key: const Key('cust_save'),
              onPressed: () async {
                if (name.text.trim().isEmpty) return;
                final spec = await vm.addCustom(name: name.text, desc: desc.text, type: type, weight: weight.round(), target: target);
                if (c.mounted) Navigator.pop(c, spec);
              },
              child: const Text('أضف'),
            ),
          ],
        ),
      ),
    );
    if (s != null) _set(d.toggle(s));
  }

  Future<void> _save() async {
    if (d.activeCount == 0) {
      _snack('اختار بند واحد على الأقل عشان نبدأ.');
      return;
    }
    if (widget.onDone != null) {
      widget.onDone!(d);
      return;
    }
    var fromToday = false;
    if (vm.canApplyToday) {
      final r = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('التعديل يسري من بكرة'),
          content: const Text('النهارده لسه مفيهوش تسجيل. تحب التعديل يسري من النهارده كمان؟'),
          actions: [
            TextButton(key: const Key('from_tomorrow'), onPressed: () => Navigator.pop(c, false), child: const Text('من بكرة')),
            FilledButton(key: const Key('from_today'), onPressed: () => Navigator.pop(c, true), child: const Text('من النهارده')),
          ],
        ),
      );
      if (r == null) return;
      fromToday = r;
    }
    final v = await vm.saveDraft(d, fromToday: fromToday);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('اتحفظ. بيسري من ${v.effectiveFrom}')));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final vmw = context.watch<MuhasabaViewModel>();
    final lib = vmw.libraryAll;
    final qq = q.trim();
    bool match(ItemSpec s) => qq.isEmpty || s.name.contains(qq) || s.desc.contains(qq) || s.group.title.contains(qq);
    final today = DateTime.now();
    final groups = [...Group.values];
    return Scaffold(
      backgroundColor: context.pal.bg,
      appBar: gradientAppBar(context, widget.simple ? 'شوف اللي جوّاها' : 'تخصيص المحاسبة', actions: [
        if (!widget.simple)
          PopupMenuButton<String>(
            key: const Key('cust_menu'),
            onSelected: (v) async {
              if (v == 'abs') _set(d.setAbsolute(!d.absolute));
              if (v == 'reset') await _reset();
              if (v == 'wipe') await _wipe();
              if (v == 'hist') Navigator.push(context, MaterialPageRoute(builder: (_) => const VersionsPage()));
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'abs', child: Text(d.absolute ? 'وضع نسبي (1–10)' : 'وضع مطلق (نقاط من 100)')),
              const PopupMenuItem(value: 'hist', child: Text('تاريخ بنودي')),
              const PopupMenuItem(value: 'reset', child: Text('إرجاع الافتراضي')),
              const PopupMenuItem(value: 'wipe', child: Text('مسح كل حاجة')),
            ],
          ),
      ]),
      bottomNavigationBar: _bar(),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 24), children: [
        Row(children: [
          Text('بنودك', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: context.pal.tx)),
          const SizedBox(width: 10),
          Container(
            key: const Key('count_badge'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: context.pal.g.withValues(alpha: .14), borderRadius: BorderRadius.circular(12)),
            child: Text('${d.activeCount} بند · ${d.total} نقطة', style: TextStyle(color: context.pal.g, fontWeight: FontWeight.w700)),
          ),
        ]),
        if (_hint)
          Panel(
            child: Row(children: [
              Expanded(child: Text('كل بند بتشغّله بياخد جزء من الـ100 تلقائي. إنت مش محتاج تحسب.', style: TextStyle(color: context.pal.mu))),
              IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => setState(() => _hint = false)),
            ]),
          ),
        const SizedBox(height: 6),
        SizedBox(
          height: 78,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final p in kPresets) _presetCard(p),
            if (d.presetKey == 'custom') _presetCard(null),
          ]),
        ),
        if (!widget.simple) ...[
          const SizedBox(height: 8),
          TextField(
            key: const Key('cust_search'),
            decoration: const InputDecoration(hintText: 'دوّر على بند…', prefixIcon: Icon(Icons.search), border: OutlineInputBorder(), isDense: true),
            onChanged: (v) => setState(() => q = v),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 40,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              _chip('الكل', chip == null, () => setState(() => chip = null), key: const Key('chip_all')),
              for (final g in groups.where((g) => g != Group.custom || lib.any((s) => s.group == Group.custom)))
                _chip('${g.title}${_selectedIn(g) > 0 ? ' ${_selectedIn(g)}' : ''}', chip == g, () => setState(() => chip = g), key: Key('chip_${g.name}')),
            ]),
          ),
        ],
        const SizedBox(height: 6),
        if (d.activeCount == 0) Panel(child: Text('اختار بند واحد على الأقل عشان نبدأ.', key: const Key('empty_msg'), style: TextStyle(color: context.pal.mu))),
        if (qq.isNotEmpty && !lib.any((s) => !s.isUpgrade && match(s)))
          Panel(
            child: Column(children: [
              const Text('مفيش بند بالاسم ده. تحب تضيفه بنفسك؟'),
              TextButton(onPressed: _addCustom, child: const Text('+ بند من عندي')),
            ]),
          ),
        for (final g in groups)
          if (chip == null || chip == g) ..._groupSection(g, lib, match, today),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            key: const Key('add_custom'),
            onPressed: _addCustom,
            icon: const Icon(Icons.add),
            label: Text(d.canAdd ? 'بند من عندي' : 'وصلت للحد الأقصى (20)'),
          ),
        ),
      ]),
    );
  }

  int _selectedIn(Group g) => d.base.where((i) => i.group == g).length;

  List<Widget> _groupSection(Group g, List<ItemSpec> lib, bool Function(ItemSpec) match, DateTime today) {
    final specs = [for (final s in lib) if (s.group == g && !s.isUpgrade && match(s)) s];
    // بنود موسمية برّه موسمها: مخفية إلا لو مختارة أو بُحث عنها
    final shown = [
      for (final s in specs)
        if (d.has(s.id) || q.trim().isNotEmpty || s.seasonal == null || s.appliesOn(today)) s,
    ];
    if (shown.isEmpty) {
      if (chip == g) return [Padding(padding: const EdgeInsets.all(16), child: muted(context, 'مفيش بنود مختارة من المجموعة دي.'))];
      return const [];
    }
    return [
      Padding(padding: const EdgeInsets.only(top: 12, bottom: 2), child: Text(g.title, style: TextStyle(fontWeight: FontWeight.w800, color: context.pal.g))),
      for (final s in shown) _itemCard(s, today),
    ];
  }

  Widget _itemCard(ItemSpec s, DateTime today) {
    final on = d.has(s.id);
    final it = d.find(s.id);
    final ups = Library.upgradesOf(s.id);
    final open = _expanded.contains(s.id);
    return Panel(
      key: Key('lib_${s.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.name, style: TextStyle(fontWeight: FontWeight.w800, color: context.pal.tx)),
              muted(context, s.desc, size: 12),
              const SizedBox(height: 4),
              Wrap(spacing: 6, children: [
                _tag(switch (s.verify) { Verify.auto => 'تلقائي', Verify.autoConfirm => 'تلقائي + تأكيد', Verify.manual => 'يدوي' }),
                if (s.seasonal != null) _tag('موسمي'),
                if (s.sensitive) _tag('حسّاس'),
                _tag('وزن مقترح ${s.weight}'),
              ]),
            ]),
          ),
          Switch(key: Key('sw_${s.id}'), value: on, onChanged: (v) => _toggle(s, v)),
        ]),
        if (on && it != null) ...[
          Row(children: [
            Expanded(
              child: d.absolute
                  ? Slider(key: Key('pts_${s.id}'), value: it.points.clamp(1, 40).toDouble(), min: 1, max: 40, divisions: 39, onChanged: (v) => _set(d.setPoints(s.id, v.round())))
                  : Slider(key: Key('rel_${s.id}'), value: it.rel.clamp(1, 10).toDouble(), min: 1, max: 10, divisions: 9, onChanged: (v) => _set(d.setRel(s.id, v.round()))),
            ),
            SizedBox(width: 64, child: Text('${it.points} نقطة', key: Key('p_${s.id}'), style: TextStyle(fontWeight: FontWeight.w800, color: context.pal.g))),
          ]),
        ],
        if (on && ups.isNotEmpty)
          InkWell(
            onTap: () => setState(() => open ? _expanded.remove(s.id) : _expanded.add(s.id)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [Icon(open ? Icons.expand_less : Icons.expand_more, size: 18, color: context.pal.mu), Text('${ups.length} ترقيات', style: TextStyle(color: context.pal.mu, fontSize: 12))]),
            ),
          ),
        if (on && open)
          for (final u in ups)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 12),
              child: Row(children: [
                Expanded(child: Text(u.name, style: const TextStyle(fontSize: 13))),
                if (d.find(u.id)?.isUpgrade == true) TextButton(key: Key('standalone_${u.id}'), onPressed: () => _standalone(d.find(u.id)!), child: const Text('خليه بند مستقل', style: TextStyle(fontSize: 11))),
                Switch(key: Key('sw_${u.id}'), value: d.has(u.id), onChanged: (_) => _set(d.toggleUpgrade(u))),
              ]),
            ),
      ]),
    );
  }

  Widget _tag(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        decoration: BoxDecoration(border: Border.all(color: context.pal.bd), borderRadius: BorderRadius.circular(8)),
        child: Text(t, style: TextStyle(fontSize: 10.5, color: context.pal.mu)),
      );

  Widget _chip(String t, bool sel, VoidCallback f, {Key? key}) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 6),
        child: ChoiceChip(key: key, label: Text(t), selected: sel, onSelected: (_) => f()),
      );

  Widget _presetCard(Preset? p) {
    final sel = p == null ? d.presetKey == 'custom' : d.presetKey == p.key;
    return GestureDetector(
      key: Key('preset_${p?.key ?? 'custom'}'),
      onTap: p == null ? null : () => _applyPreset(p),
      child: Container(
        width: 112,
        margin: const EdgeInsetsDirectional.only(end: 8),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: sel ? context.pal.g.withValues(alpha: .14) : context.pal.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: sel ? context.pal.g : context.pal.bd, width: sel ? 2 : 1),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(p?.name ?? 'باقتي', style: TextStyle(fontWeight: FontWeight.w800, color: context.pal.tx)),
          Text(p == null ? '${d.activeCount} بند' : '${p.items.length} بند', style: TextStyle(fontSize: 12, color: context.pal.mu)),
        ]),
      ),
    );
  }

  /// الشريط السفلي: المجموع + تنبيهات (لا تمنع الحفظ) + حفظ.
  Widget _bar() {
    final bal = d.balanced;
    final heavy = d.heavy;
    String msg;
    if (d.activeCount == 0) {
      msg = 'اختار بند واحد على الأقل';
    } else if (bal) {
      msg = 'المجموع 100 ✓';
    } else if (d.total < 100) {
      msg = 'المجموع ${d.total}. باقي ${d.diff} نقاط. وزّعهم؟';
    } else {
      msg = 'المجموع ${d.total}. زيادة ${-d.diff}.';
    }
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        decoration: BoxDecoration(color: context.pal.card, border: Border(top: BorderSide(color: context.pal.bd))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (heavy.isNotEmpty && d.activeCount > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('${heavy.first.name} لوحده ${(heavy.first.points * 100 / d.total).round()}٪ من يومك. ده مقصود؟', key: const Key('heavy_msg'), style: const TextStyle(color: Colors.orange, fontSize: 12)),
            ),
          if (d.tooMany)
            Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('${d.activeCount} بند كتير. الأفضل 7–10 بنود تركّز عليهم.', style: const TextStyle(color: Colors.orange, fontSize: 12))),
          Row(children: [
            Expanded(
              child: Container(
                key: const Key('sum_bar'),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(color: (bal ? doneGreen : Colors.orange).withValues(alpha: .14), borderRadius: BorderRadius.circular(10)),
                child: Row(children: [
                  Expanded(child: Text(msg, key: const Key('sum_msg'), style: TextStyle(color: bal ? doneGreen : Colors.orange, fontWeight: FontWeight.w700))),
                  if (!bal && d.activeCount > 0) TextButton(key: const Key('redistribute'), onPressed: () => _set(d.redistribute()), child: Text(d.total < 100 ? 'وزّع الفرق' : 'وزّع تلقائي')),
                ]),
              ),
            ),
            const SizedBox(width: 10),
            FilledButton(key: const Key('cust_done'), onPressed: _save, child: Text(widget.onDone != null ? 'تمام' : 'حفظ')),
          ]),
        ]),
      ),
    );
  }

  Future<void> _reset() async {
    final keep = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('إرجاع الافتراضي'),
        content: const Text('هترجع لباقة (متوسط) وتشيل تعديلاتك. سجل أيامك مش هيتأثر. نسختك الحالية هتفضل محفوظة في «تاريخ بنودي».'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          FilledButton(key: const Key('reset_ok'), onPressed: () => Navigator.pop(c, true), child: const Text('إرجاع')),
        ],
      ),
    );
    if (keep != true) return;
    await vm.resetToDefault();
    if (!mounted) return;
    _set(vm.draftFromCurrent());
    _snack('اتحفظ. النسخة الجديدة بتسري من بكرة.');
  }

  Future<void> _wipe() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('مسح كل حاجة'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('ده هيمسح البنود والسجل والنقاط كمان، ومفيش رجوع. اكتب «مسح» للتأكيد.'),
          TextField(key: const Key('wipe_field'), controller: c),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(key: const Key('wipe_ok'), onPressed: () => Navigator.pop(d, c.text.trim() == 'مسح'), child: const Text('امسح')),
        ],
      ),
    );
    if (ok != true) return;
    await vm.wipeEverything();
    if (mounted) Navigator.pop(context);
  }
}
