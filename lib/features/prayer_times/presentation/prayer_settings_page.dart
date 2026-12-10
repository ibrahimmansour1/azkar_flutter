import 'package:provider/provider.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/features/prayer_times/data/prayer_calculator.dart';
import 'package:azkar/features/prayer_times/domain/prayer_prefs.dart';
import 'package:azkar/features/prayer_times/presentation/prayer_view_model.dart';
import 'package:azkar/core/ui/ui.dart';

/// إعدادات حساب المواقيت: الطريقة والمذهب والمصدر.
class PrayerSettingsPage extends StatelessWidget {
  const PrayerSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: gradientAppBar(context, 'إعدادات المواقيت'),
      body: ListenableBuilder(
        listenable: context.read<PrayerPrefs>(),
        builder: (context, _) => ListView(padding: const EdgeInsets.all(12), children: [
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('طريقة الحساب (على الجهاز)', style: TextStyle(fontWeight: FontWeight.bold)),
              DropdownButtonFormField<String>(
                value: calcMethodNames.containsKey(context.read<PrayerPrefs>().method) ? context.read<PrayerPrefs>().method : 'egyptian',
                isExpanded: true,
                items: [for (final e in calcMethodNames.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
                onChanged: (v) { if (v != null) { context.read<PrayerPrefs>().method = v; context.read<PrayerTimesViewModel>().applySettings(); } },
              ),
              const SizedBox(height: 10),
              const Text('المذهب (وقت العصر)', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [ButtonSegment(value: 'shafi', label: Text('شافعي (الجمهور)')), ButtonSegment(value: 'hanafi', label: Text('حنفي'))],
                selected: {context.read<PrayerPrefs>().madhab},
                onSelectionChanged: (v) { context.read<PrayerPrefs>().madhab = v.first; context.read<PrayerTimesViewModel>().applySettings(); },
              ),
            ]),
          ),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('مصدر الأوقات', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              muted(context, '• مع تحديد الموقع (GPS): تُحسب الأوقات على جهازك بحزمة adhan، بدون إنترنت.', size: 12),
              muted(context, '• عند اختيار مدينة يدويًا: تُجلب الأوقات من Aladhan (الهيئة المصرية العامة للمساحة) ولا يُستعمل موقع الجهاز.', size: 12),
              muted(context, '• اليوم الواحد من مصدر واحد فقط، ويُكتب اسم المصدر على الشاشة.', size: 12),
              muted(context, '• تعذّر Aladhan بلا نسخة محفوظة: يظهر آخر يوم محفوظ بعلامة «غير محدث».', size: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('فرض Aladhan لموقعي الحالي'),
                subtitle: const Text('بدل الحساب على الجهاز، حتى تعيده'),
                value: context.read<PrayerPrefs>().forceAladhan,
                onChanged: (v) { context.read<PrayerPrefs>().forceAladhan = v; context.read<PrayerTimesViewModel>().applySettings(); },
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
