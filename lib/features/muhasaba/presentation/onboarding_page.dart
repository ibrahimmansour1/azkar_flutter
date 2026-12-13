import 'time_fmt.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/core/ui/ui.dart';
import 'package:azkar/features/muhasaba/domain/draft.dart';
import 'package:azkar/features/muhasaba/domain/presets.dart';
import 'package:azkar/features/muhasaba/presentation/customize_page.dart';
import 'package:azkar/features/muhasaba/presentation/muhasaba_view_model.dart';

/// أول تشغيل (ملحق §9.1): ترحيب هادئ ← اختيار باقة ← «شوف اللي جواها» ← تذكير ← عقوبات ومكافآت؟
/// القاعدة: باقة + تعديل خفيف، مش بناء 15 بند من الصفر.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});
  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  int step = 0;
  String preset = kDefaultPreset;
  Draft? draft;
  bool remind = true;
  TimeOfDay at = const TimeOfDay(hour: 21, minute: 0);
  bool? penalties;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.pal.bg,
      appBar: gradientAppBar(context, 'محاسبة النفس'),
      body: Padding(padding: const EdgeInsets.all(18), child: SizedBox(width: double.infinity, child: switch (step) { 0 => _welcome(), 1 => _presets(), 2 => _reminder(), _ => _consequences() })),
    );
  }

  Widget _welcome() => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.self_improvement, size: 72, color: context.pal.g),
        const SizedBox(height: 18),
        Text('المحاسبة مش محكمة.\nإحنا هنا نشوف حالنا ونتحسّن.', textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: context.pal.tx, height: 1.5)),
        const SizedBox(height: 10),
        muted(context, 'كل حاجة هنا اختيارية، وتقدر تغيّرها في أي وقت.'),
        const SizedBox(height: 28),
        FilledButton(key: const Key('ob_start'), onPressed: () => setState(() => step = 1), child: const Text('ابدأ')),
      ]);

  Widget _presets() => ListView(children: [
        Text('اختار باقة تبدأ بيها', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: context.pal.tx)),
        const SizedBox(height: 8),
        for (final p in kPresets)
          Panel(
            key: Key('ob_preset_${p.key}'),
            onTap: () => setState(() => preset = p.key),
            child: Row(children: [
              Icon(preset == p.key ? Icons.radio_button_checked : Icons.radio_button_off, color: context.pal.g),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${p.name} · ${p.items.length} بند', style: TextStyle(fontWeight: FontWeight.w800, color: context.pal.tx)),
                  muted(context, p.forWhom, size: 12),
                ]),
              ),
            ]),
          ),
        const SizedBox(height: 10),
        FilledButton(
          key: const Key('ob_see'),
          onPressed: () async {
            final p = presetByKey(preset)!;
            if (p.warning != null) {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  content: Text(p.warning!),
                  actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لا')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('كمّل'))],
                ),
              );
              if (ok != true) return;
            }
            if (!mounted) return;
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (ctx) => CustomizePage(
                  simple: true,
                  initial: Draft.fromPreset(p),
                  onDone: (d) {
                    draft = d;
                    Navigator.pop(ctx);
                  },
                ),
              ),
            );
            if (draft != null && mounted) setState(() => step = 2);
          },
          child: const Text('شوف اللي جواها'),
        ),
      ]);

  Widget _reminder() => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('تذكير يومي', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: context.pal.tx)),
        const SizedBox(height: 10),
        SwitchListTile(key: const Key('ob_remind'), title: const Text('فكّرني بمراجعة اليوم'), value: remind, onChanged: (v) => setState(() => remind = v)),
        if (remind)
          ListTile(
            title: const Text('الساعة'),
            trailing: Text(fmtTime(at), key: const Key('ob_time')),
            onTap: () async {
              final t = await showTimePicker(context: context, initialTime: at);
              if (t != null) setState(() => at = t);
            },
          ),
        const SizedBox(height: 16),
        FilledButton(key: const Key('ob_next'), onPressed: () => setState(() => step = 3), child: const Text('التالي')),
      ]);

  Widget _consequences() => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('عقوبات ومكافآت؟', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: context.pal.tx)),
        const SizedBox(height: 10),
        Text('مكافآت بتسترد بنقاطك، وخطوات بسيطة تختارها لنفسك لو يومك كان تقيل. كلها من اختيارك، وفيها دايمًا «مش قادر النهارده».', textAlign: TextAlign.center, style: TextStyle(color: context.pal.mu, height: 1.5)),
        const SizedBox(height: 20),
        FilledButton(key: const Key('ob_yes'), onPressed: () => _finish(true), child: const Text('نعم، فعّلها')),
        const SizedBox(height: 8),
        OutlinedButton(key: const Key('ob_later'), onPressed: () => _finish(false), child: const Text('لاحقًا')),
      ]);

  Future<void> _finish(bool pen) async {
    final vm = context.read<MuhasabaViewModel>();
    await vm.setReminder(remind, at.hour * 60 + at.minute);
    await vm.finishOnboarding(draft ?? Draft.fromPreset(presetByKey(preset)!), penalties: pen);
  }
}
