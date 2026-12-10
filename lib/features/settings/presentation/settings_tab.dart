import 'package:azkar/core/platform/platform_features.dart';
import 'package:azkar/app/context_ext.dart';
import 'package:azkar/features/settings/presentation/settings_view_model.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:azkar/core/l10n/l10n.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/data/models/static_data.dart';
import 'package:azkar/features/reminders/presentation/reminders_view.dart';
import 'package:azkar/features/settings/presentation/bubble_settings.dart';
import 'package:azkar/features/settings/presentation/lock_style_settings.dart';
import 'package:azkar/features/settings/presentation/permissions_view.dart';
import 'package:azkar/core/ui/ui.dart';

class SettingsTab extends StatelessWidget {
  final Future<void> Function() onTestLock;
  const SettingsTab({super.key, required this.onTestLock});

  Widget _styleTile(BuildContext context, String name, IconData ic, bool sel, VoidCallback on) => GestureDetector(
        onTap: on,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(color: context.pal.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: sel ? context.pal.gold : context.pal.bd, width: sel ? 2.5 : 1)),
          child: Column(children: [Icon(ic, color: context.pal.g, size: 30), const SizedBox(height: 4), Text(name, style: const TextStyle(fontWeight: FontWeight.bold))]),
        ),
      );

  static String fmt(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    context.watch<SettingsViewModel>();
    return ListenableBuilder(
      listenable: context.settings,
      builder: (context, _) => ListView(padding: const EdgeInsets.all(12), children: [
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('لغة التطبيق', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'ar', label: Text('عربي')),
                ButtonSegment(value: 'en', label: Text('English')),
                ButtonSegment(value: 'mix', label: Text('عربي + English')),
              ],
              selected: {context.watch<L10n>().lang},
              onSelectionChanged: (v) => context.read<L10n>().set(v.first),
            ),
          ]),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('مظهر التطبيق', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: _styleTile(context, 'هادئ فاتح', Icons.light_mode, context.settings.theme == calmThemeIndex, () { context.settings.theme = calmThemeIndex; context.settings.settingsChanged(); })),
              const SizedBox(width: 10),
              Expanded(child: _styleTile(context, 'إسلامي فخم', Icons.mosque, context.settings.theme == royalThemeIndex, () { context.settings.theme = royalThemeIndex; context.settings.settingsChanged(); })),
            ]),
            muted(context, 'وتحت ذلك سمات ألوان أخرى لو حبيت.', size: 12),
          ]),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('السمات (${themes.length})', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.25,
              children: [for (var i = 0; i < themes.length; i++) _themeTile(context, i)],
            ),
          ]),
        ),
        if (context.read<PlatformFeatures>().supportsOverlay) ...[
        Panel(
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('شاشة الذكر عند فتح الموبايل', style: TextStyle(fontWeight: FontWeight.bold)),
              muted(context, 'إجبارية: تنتهي بإتمام العدّاد أو بزر تخطي'),
            ])),
            Switch(value: context.settings.unlock, onChanged: (v) { context.settings.unlock = v; context.settings.settingsChanged(); }),
          ]),
        ),
        const LockStyleSettings(),
        const BubbleSettings(),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('فقاعة الذكر العائمة', style: TextStyle(fontWeight: FontWeight.bold)),
                muted(context, 'دائرة تظهر فوق أي تطبيق: اضغطها للعدّ، واسحبها إلى ✕ للتخطي'),
              ])),
              Switch(value: context.settings.popup, onChanged: (v) { context.settings.popup = v; context.settings.settingsChanged(); }),
            ]),
            const SizedBox(height: 8),
            muted(context, 'كل كام دقيقة؟'),
            Wrap(spacing: 6, children: [
              for (final m in [5, 10, 15, 30, 60])
                ChoiceChip(
                  label: Text('$m'), selected: context.settings.interval == m, selectedColor: context.pal.g,
                  labelStyle: TextStyle(color: context.settings.interval == m ? context.pal.on : context.pal.tx), showCheckmark: false,
                  onSelected: (_) { context.settings.interval = m; context.settings.settingsChanged(); },
                ),
            ]),
            TextFormField(
              key: ValueKey('int${context.settings.interval}'),
              initialValue: '${context.settings.interval}',
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: context.tr('أو اكتب عدد الدقائق')),
              onFieldSubmitted: (s) { context.settings.interval = (int.tryParse(s) ?? 15).clamp(1, 1440).toInt(); context.settings.settingsChanged(); },
            ),
          ]),
        ),
        ],
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('تذكير الأذكار اليومية', style: TextStyle(fontWeight: FontWeight.bold)),
            for (final c in Cat.values)
              Row(children: [
                Expanded(child: Text(c.title)),
                TextButton(
                  onPressed: () async {
                    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: context.settings.remMin[c.index] ~/ 60, minute: context.settings.remMin[c.index] % 60));
                    if (t != null) { context.settings.remMin[c.index] = t.hour * 60 + t.minute; context.settings.settingsChanged(); }
                  },
                  child: Text(fmt(context.settings.remMin[c.index])),
                ),
                Switch(value: context.settings.remEn[c.index], onChanged: (v) { context.settings.remEn[c.index] = v; context.settings.settingsChanged(); }),
              ]),
          ]),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('بوب أب دعاء دوري', style: TextStyle(fontWeight: FontWeight.bold)),
                muted(context, 'يظهر لك دعاء تقرؤه وتضغط "قرأته" فيتحسب في هدف اليوم'),
              ])),
              Switch(value: context.settings.duaPopup, onChanged: (v) { context.settings.duaPopup = v; context.settings.settingsChanged(); }),
            ]),
            const SizedBox(height: 8),
            muted(context, 'كل كام دقيقة؟'),
            Wrap(spacing: 6, children: [
              for (final m in [5, 10, 15, 30, 60])
                ChoiceChip(
                  label: Text('$m'), selected: context.settings.duaInterval == m, selectedColor: context.pal.g,
                  labelStyle: TextStyle(color: context.settings.duaInterval == m ? context.pal.on : context.pal.tx), showCheckmark: false,
                  onSelected: (_) { context.settings.duaInterval = m; context.settings.settingsChanged(); },
                ),
            ]),
            TextFormField(
              key: ValueKey('dint${context.settings.duaInterval}'),
              initialValue: '${context.settings.duaInterval}',
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: context.tr('أو اكتب عدد الدقائق')),
              onFieldSubmitted: (s) { context.settings.duaInterval = (int.tryParse(s) ?? 30).clamp(1, 1440).toInt(); context.settings.settingsChanged(); },
            ),
            const SizedBox(height: 8),
            Row(children: [
              const Expanded(child: Text('هدف الأدعية اليومي')),
              IconButton(onPressed: context.settings.duaGoal > 1 ? () { context.settings.duaGoal--; context.settings.change(); } : null, icon: const Icon(Icons.remove_circle_outline)),
              Text('${context.settings.duaGoal}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              IconButton(onPressed: () { context.settings.duaGoal++; context.settings.change(); }, icon: const Icon(Icons.add_circle_outline)),
            ]),
          ]),
        ),
        Panel(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RemindersPage())),
          child: Row(children: [
            Icon(Icons.alarm_add, color: context.pal.g),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('التنبيهات والأصوات', style: TextStyle(fontWeight: FontWeight.bold)),
              muted(context, 'أضف تنبيهات بأوقات محددة وصوت من اختيارك'),
            ])),
            const Icon(Icons.chevron_left),
          ]),
        ),
        if (context.read<PlatformFeatures>().supportsOverlay) ...[
          const PermissionsPanel(),
          const SizedBox(height: 6),
          OutlinedButton(onPressed: onTestLock, child: const Text('تجربة شاشة الفتح')),
        ],
      ]),
    );
  }

  Widget _themeTile(BuildContext context, int i) {
    final t = themes[i];
    final sel = context.settings.theme == i;
    return GestureDetector(
      onTap: () { context.settings.theme = i; context.settings.settingsChanged(); },
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: context.pal.card, borderRadius: BorderRadius.circular(14),
          border: Border.all(color: sel ? context.pal.gold : context.pal.bd, width: sel ? 3 : 1.5),
        ),
        child: Column(children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Row(children: [
                for (final k in [2, 1, 3, 7]) Expanded(child: Container(color: hex(t[k]))),
              ]),
            ),
          ),
          const SizedBox(height: 4),
          Text(t[0], style: const TextStyle(fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
      ),
    );
  }
}
