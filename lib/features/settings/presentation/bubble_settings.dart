import 'package:azkar/core/platform/platform_features.dart';
import 'package:azkar/app/context_ext.dart';
import 'package:azkar/features/settings/presentation/settings_view_model.dart';
import 'package:provider/provider.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/core/ui/ui.dart';

/// تخصيص الفقاعة العائمة: الشكل والحجم واللون والشفافية + تجربة وإعادة الموضع.
class BubbleSettings extends StatefulWidget {
  const BubbleSettings({super.key});
  @override
  State<BubbleSettings> createState() => _BubbleSettingsState();
}

class _BubbleSettingsState extends State<BubbleSettings> {
  static const _colors = [0, 0xFF0B5B43, 0xFF1565C0, 0xFF6A1B9A, 0xFFB71C1C, 0xFFE65100, 0xFF263238, 0xFFD4AF37];

  Widget _shape(String k, String label, double radius) => ChoiceChip(
        showCheckmark: false,
        selected: context.settings.bubbleShape == k,
        selectedColor: context.pal.g,
        labelStyle: TextStyle(color: context.settings.bubbleShape == k ? context.pal.on : context.pal.tx),
        avatar: Container(width: 18, height: 18, decoration: BoxDecoration(color: context.settings.bubbleShape == k ? context.pal.on : context.pal.g, borderRadius: BorderRadius.circular(radius))),
        label: Text(label),
        onSelected: (_) { context.settings.bubbleShape = k; context.settings.settingsChanged(); setState(() {}); },
      );

  @override
  Widget build(BuildContext context) {
    context.watch<SettingsViewModel>();
    final col = context.settings.bubbleColor == 0 ? context.pal.gm : Color(context.settings.bubbleColor);
    final px = context.settings.bubbleSize.toDouble();
    final r = switch (context.settings.bubbleShape) { 'square' => px * .12, 'rounded' => px * .3, _ => px / 2 };
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('شكل الفقاعة', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Center(
          child: Container(
            width: px, height: px, alignment: Alignment.center,
            decoration: BoxDecoration(color: col.withValues(alpha: context.settings.bubbleAlpha / 100), borderRadius: BorderRadius.circular(r), border: Border.all(color: context.pal.gold, width: 3)),
            child: Text('٣', style: TextStyle(color: Colors.white, fontSize: px * .32, fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 6, children: [_shape('circle', 'دائرة', 20), _shape('rounded', 'مربع دائري', 6), _shape('square', 'مربع', 2)]),
        Row(children: [
          const Icon(Icons.photo_size_select_small, size: 20),
          Expanded(child: Slider(value: context.settings.bubbleSize.toDouble(), min: 44, max: 140, divisions: 24, label: '${context.settings.bubbleSize}', onChanged: (v) { setState(() => context.settings.bubbleSize = v.round()); }, onChangeEnd: (_) => context.settings.settingsChanged())),
          const Icon(Icons.photo_size_select_large, size: 24),
        ]),
        Row(children: [
          const Icon(Icons.opacity, size: 20),
          Expanded(child: Slider(value: context.settings.bubbleAlpha.toDouble(), min: 30, max: 100, divisions: 14, label: '${context.settings.bubbleAlpha}%', onChanged: (v) { setState(() => context.settings.bubbleAlpha = v.round()); }, onChangeEnd: (_) => context.settings.settingsChanged())),
        ]),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final c in _colors)
            GestureDetector(
              onTap: () { context.settings.bubbleColor = c; context.settings.settingsChanged(); setState(() {}); },
              child: Container(
                width: 34, height: 34, alignment: Alignment.center,
                decoration: BoxDecoration(color: c == 0 ? context.pal.gm : Color(c), shape: BoxShape.circle, border: Border.all(color: context.settings.bubbleColor == c ? context.pal.tx : context.pal.bd, width: context.settings.bubbleColor == c ? 3 : 1)),
                child: c == 0 ? const Text('سمة', style: TextStyle(color: Colors.white, fontSize: 10)) : null,
              ),
            ),
        ]),
        const SizedBox(height: 8),
        muted(context, 'اسحب الفقاعة لأي مكان على الشاشة (يُحفظ موضعها). اضغط مطوّلًا لقراءة الذكر.', size: 12),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: () async { if (!await context.read<PlatformFeatures>().testPopup() && context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('امنح صلاحية الظهور فوق التطبيقات أولًا'))); }, icon: const Icon(Icons.bubble_chart), label: const Text('جرّب الفقاعة'))),
          const SizedBox(width: 8),
          OutlinedButton(onPressed: () => context.read<PlatformFeatures>().apply({'bubbleX': -1, 'bubbleY': -1}), child: const Text('إعادة الموضع')),
        ]),
      ]),
    );
  }
}
