import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/core/ui/ui.dart';
import 'package:azkar/features/muhasaba/domain/rewards.dart';
import 'package:azkar/features/muhasaba/presentation/muhasaba_view_model.dart';
import 'package:azkar/features/time/domain/time_models.dart';

/// المكافآت والعقوبات: كلها اختيارية ومن اختيار المستخدم، ولا تُطبَّق على البنود الحسّاسة.
class RewardsPage extends StatelessWidget {
  const RewardsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MuhasabaViewModel>();
    final rewards = [for (final c in vm.consequences) if (c.kind == ConsKind.reward) c];
    final pens = [for (final c in vm.consequences) if (c.kind == ConsKind.penalty) c];
    return Scaffold(
      backgroundColor: context.pal.bg,
      appBar: gradientAppBar(context, 'المكافآت والعقوبات'),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Panel(
          child: Row(children: [
            Icon(Icons.stars_rounded, color: context.pal.gold, size: 36),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${vm.balance} نقطة', key: const Key('balance'), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: context.pal.tx)),
              muted(context, 'بتجمعها من الأيام الملتزمة والسلاسل'),
            ]),
          ]),
        ),
        SwitchListTile(key: const Key('rewards_on'), title: const Text('المكافآت'), value: vm.rewardsOn, onChanged: vm.setRewards),
        SwitchListTile(
          key: const Key('penalties_on'),
          title: const Text('خطوات أختارها لنفسي لو يومي تقيل'),
          subtitle: const Text('بتظهر بس بعد مراجعتك لليوم، ومعاها دايمًا «مش قادر النهارده». مفيش حاجة منها على البنود الحسّاسة.'),
          value: vm.penaltiesOn,
          onChanged: vm.setPenalties,
        ),
        ListTile(
          title: const Text('حد الالتزام'),
          subtitle: Text('اليوم الملتزم = درجة ${vm.threshold} فأكتر'),
          trailing: SizedBox(width: 160, child: Slider(min: 40, max: 90, divisions: 10, value: vm.threshold.toDouble().clamp(40, 90), onChanged: (v) => vm.setThreshold(v.round()))),
        ),
        const SizedBox(height: 6),
        Text('مكافآت', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: context.pal.g)),
        for (final r in rewards)
          Panel(
            key: Key('rw_${r.id}'),
            child: Row(children: [
              Expanded(child: Text(r.title)),
              Text('${r.cost}', style: TextStyle(fontWeight: FontWeight.w800, color: context.pal.gold)),
              const SizedBox(width: 8),
              FilledButton(
                key: Key('claim_${r.id}'),
                onPressed: !vm.rewardsOn ? null : () async {
                  final m = await vm.claimReward(r.id);
                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m ?? 'هنيئًا. استمتع بيها.')));
                },
                child: const Text('خدها'),
              ),
              IconButton(icon: const Icon(Icons.delete_outline, size: 20), onPressed: () => vm.saveConsequences([for (final c in vm.consequences) if (c.id != r.id) c])),
            ]),
          ),
        TextButton.icon(key: const Key('add_reward'), onPressed: () => _add(context, vm, ConsKind.reward), icon: const Icon(Icons.add), label: const Text('مكافأة من عندي')),
        const SizedBox(height: 10),
        Text('خطوات اختيارية', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: context.pal.g)),
        for (final p in pens)
          Panel(
            key: Key('pn_${p.id}'),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(p.title), if (p.action == ConsAction.blockCats) muted(context, 'بتقفل ${p.cats.map((c) => kCatNames[c] ?? c).join(' و')} ${p.minutes} دقيقة', size: 12)])),
              Switch(value: p.enabled, onChanged: (v) => vm.saveConsequences([for (final c in vm.consequences) c.id == p.id ? c.copyWith(enabled: v) : c])),
              IconButton(icon: const Icon(Icons.delete_outline, size: 20), onPressed: () => vm.saveConsequences([for (final c in vm.consequences) if (c.id != p.id) c])),
            ]),
          ),
        TextButton.icon(key: const Key('add_pen'), onPressed: () => _add(context, vm, ConsKind.penalty), icon: const Icon(Icons.add), label: const Text('خطوة من عندي')),
      ]),
    );
  }

  Future<void> _add(BuildContext context, MuhasabaViewModel vm, ConsKind k) async {
    final t = TextEditingController();
    final cost = TextEditingController(text: '20');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(k == ConsKind.reward ? 'مكافأة من عندي' : 'خطوة من عندي'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(key: const Key('cons_title'), controller: t, decoration: const InputDecoration(labelText: 'الاسم')),
          if (k == ConsKind.reward) TextField(controller: cost, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'نقاط الاسترداد')),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')), FilledButton(key: const Key('cons_save'), onPressed: () => Navigator.pop(c, true), child: const Text('أضف'))],
      ),
    );
    if (ok != true || t.text.trim().isEmpty) return;
    await vm.saveConsequences([...vm.consequences, Consequence(id: 'u_${DateTime.now().microsecondsSinceEpoch}', kind: k, title: t.text.trim(), cost: k == ConsKind.reward ? (int.tryParse(cost.text) ?? 20) : 0)]);
  }
}
