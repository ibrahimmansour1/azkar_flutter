import 'package:azkar/core/platform/platform_features.dart';
import 'package:azkar/app/context_ext.dart';
import 'package:azkar/features/settings/presentation/settings_view_model.dart';
import 'package:provider/provider.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/core/theme/lock_backgrounds.dart';
import 'package:azkar/core/ui/ui.dart';

/// نمط شاشة القفل: عادي (مع تخطي) أو صارم (بدون تخطي)، + خلفية الشاشة.
class LockStyleSettings extends StatelessWidget {
  const LockStyleSettings({super.key});

  @override
  Widget build(BuildContext context) {
    context.watch<SettingsViewModel>();
    return ListenableBuilder(
      listenable: context.settings,
      builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('نمط شاشة القفل', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('عادي (يمكن التخطي)'), icon: Icon(Icons.lock_open)),
                ButtonSegment(value: true, label: Text('صارم (بدون تخطي)'), icon: Icon(Icons.lock)),
              ],
              selected: {context.settings.strict},
              onSelectionChanged: (v) { context.settings.strict = v.first; context.settings.settingsChanged(); },
            ),
            const SizedBox(height: 6),
            muted(context, context.settings.strict
                ? 'الصارم: لا يوجد زر تخطي، ولا يُفتح الموبايل إلا بإنهاء العدّاد كاملًا (يلزم إذن الظهور فوق التطبيقات).'
                : 'العادي: زر «تخطي ✕» ظاهر في أسفل الشاشة لو احتجت تتجاوز.', size: 12),
          ]),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('خلفية شاشة القفل', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: .62,
              children: [
                for (final p in lockBgPresets) _tile(context, p.id, p.name),
                _tile(context, 'image', context.settings.lockImage.isEmpty ? 'صورة من الجهاز' : 'صورتي'),
              ],
            ),
            const SizedBox(height: 10),
            Text('تعتيم الخلفية: ${context.settings.lockDim}%'),
            Slider(value: context.settings.lockDim.toDouble(), min: 0, max: 80, divisions: 16, label: '${context.settings.lockDim}%', onChanged: (v) { context.settings.lockDim = v.round(); context.settings.settingsChanged(); }),
            muted(context, 'التعتيم يجعل النص أوضح فوق الصور والنقوش.', size: 12),
          ]),
        ),
      ]),
    );
  }

  Widget _tile(BuildContext context, String id, String name) {
    final sel = context.settings.lockBg == id;
    return GestureDetector(
      onTap: () async {
        if (id == 'image') {
          final path = await context.read<PlatformFeatures>().pickImage();
          if (path == null) return;
          context.settings.lockImage = path;
        }
        context.settings.lockBg = id;
        await context.settings.settingsChanged();
      },
      child: Column(children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: sel ? context.pal.gold : context.pal.bd, width: sel ? 3 : 1)),
            clipBehavior: Clip.antiAlias,
            child: id == 'image' && context.settings.lockImage.isEmpty
                ? Container(color: context.pal.card, alignment: Alignment.center, child: Icon(Icons.add_photo_alternate, color: context.pal.g, size: 32))
                : LockBackdrop(bgId: id, imagePath: context.settings.lockImage, dim: id == 'image' ? 25 : 0),
          ),
        ),
        const SizedBox(height: 3),
        Text(name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11), maxLines: 2),
      ]),
    );
  }
}
