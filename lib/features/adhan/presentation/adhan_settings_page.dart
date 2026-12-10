import 'package:provider/provider.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/features/adhan/data/adhan_player.dart';
import 'package:azkar/features/adhan/data/muezzin_repository.dart';
import 'package:azkar/features/adhan/presentation/muezzin_page.dart';
import 'package:azkar/features/prayer_times/domain/prayer_models.dart';
import 'package:azkar/features/prayer_times/domain/prayer_prefs.dart';
import 'package:azkar/core/ui/ui.dart';

String muezzinName(MuezzinRepository muezzins, String id) {
  if (id == 'default') return 'الأذان الافتراضي (مضمّن)';
  return muezzins.byId(id)?.name ?? 'مؤذن منزّل';
}

/// اختيار مؤذن من المضمّن والمنزّلين.
Future<String?> pickMuezzinId(BuildContext context, String current) {
  final muezzins = context.read<MuezzinRepository>();
  final ids = ['default', ...muezzins.downloaded];
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: context.pal.bg,
    builder: (c) => SafeArea(
      child: ListView(shrinkWrap: true, children: [
        const Padding(padding: EdgeInsets.all(14), child: Text('اختر المؤذن', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
        for (final id in ids)
          RadioListTile<String>(value: id, groupValue: current, title: Text(muezzinName(context.read<MuezzinRepository>(), id)), onChanged: (v) => Navigator.pop(c, v)),
        ListTile(
          leading: const Icon(Icons.download),
          title: const Text('تنزيل مؤذنين آخرين'),
          onTap: () { Navigator.pop(c); Navigator.push(context, MaterialPageRoute(builder: (_) => const MuezzinPage())); },
        ),
      ]),
    ),
  );
}

/// إعدادات الأذان: لكل صلاة مفتاحان مستقلان (إشعار / صوت الأذان)، والفجر منفصل عن الأربع الأخرى، ومستوى الصوت.
class AdhanSettingsPage extends StatelessWidget {
  const AdhanSettingsPage({super.key});

  Widget _prayerRow(BuildContext context, Prayer p) {
    final a = context.read<PrayerPrefs>().alerts[p.key]!;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(p.ar, style: const TextStyle(fontWeight: FontWeight.bold)),
      SwitchListTile(dense: true, contentPadding: EdgeInsets.zero, title: const Text('إشعار الأذان'), value: a.notify, onChanged: (v) { a.notify = v; context.read<PrayerPrefs>().save(); }),
      SwitchListTile(dense: true, contentPadding: EdgeInsets.zero, title: const Text('صوت الأذان'), subtitle: const Text('يعمل مستقلًّا: يمكن إشعار صامت أو صوت بدون إشعار'), value: a.sound, onChanged: (v) { a.sound = v; context.read<PrayerPrefs>().save(); }),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: gradientAppBar(context, 'الأذان والمؤذنون'),
      body: ListenableBuilder(
        listenable: Listenable.merge([context.read<PrayerPrefs>(), context.read<AdhanPlayer>(), context.read<MuezzinRepository>()]),
        builder: (context, _) {
          final fajr = context.read<PrayerPrefs>().alerts['fajr']!;
          final others = ['dhuhr', 'asr', 'maghrib', 'isha'];
          return ListView(padding: const EdgeInsets.all(12), children: [
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('مستوى صوت الأذان', style: TextStyle(fontWeight: FontWeight.bold)),
                muted(context, 'مستقل عن صوت الإشعارات', size: 12),
                Row(children: [
                  const Icon(Icons.volume_down),
                  Expanded(child: Slider(value: context.read<PrayerPrefs>().volume.toDouble(), min: 5, max: 100, divisions: 19, label: '${context.read<PrayerPrefs>().volume}%', onChanged: (v) { context.read<PrayerPrefs>().volume = v.round(); context.read<AdhanPlayer>().setVolume(context.read<PrayerPrefs>().volume); context.read<PrayerPrefs>().touch(); }, onChangeEnd: (_) => context.read<PrayerPrefs>().save())),
                  const Icon(Icons.volume_up),
                ]),
                Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => context.read<AdhanPlayer>().playing ? context.read<AdhanPlayer>().stop() : context.read<AdhanPlayer>().play(fajr.muezzin, preview: true),
                      icon: Icon(context.read<AdhanPlayer>().playing ? Icons.stop : Icons.play_arrow),
                      label: Text(context.read<AdhanPlayer>().playing ? 'إيقاف' : 'تجربة الأذان'),
                    ),
                  ),
                ]),
                if (context.read<AdhanPlayer>().error != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.read<AdhanPlayer>().error!, style: const TextStyle(color: Color(0xFFB3261E), fontSize: 12))),
              ]),
            ),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _prayerRow(context, Prayer.fajr),
                OutlinedButton.icon(
                  icon: const Icon(Icons.record_voice_over),
                  label: Text('مؤذن الفجر: ${muezzinName(context.read<MuezzinRepository>(), fajr.muezzin)}'),
                  onPressed: () async { final v = await pickMuezzinId(context, fajr.muezzin); if (v != null) { fajr.muezzin = v; context.read<PrayerPrefs>().save(); } },
                ),
              ]),
            ),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('الظهر والعصر والمغرب والعشاء', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                for (final k in [Prayer.dhuhr, Prayer.asr, Prayer.maghrib, Prayer.isha]) ...[const Divider(), _prayerRow(context, k)],
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  icon: const Icon(Icons.record_voice_over),
                  label: Text('مؤذن الأربع: ${muezzinName(context.read<MuezzinRepository>(), context.read<PrayerPrefs>().alerts[others.first]!.muezzin)}'),
                  onPressed: () async {
                    final v = await pickMuezzinId(context, context.read<PrayerPrefs>().alerts[others.first]!.muezzin);
                    if (v != null) { for (final o in others) { context.read<PrayerPrefs>().alerts[o]!.muezzin = v; } context.read<PrayerPrefs>().save(); }
                  },
                ),
              ]),
            ),
            OutlinedButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MuezzinPage())), icon: const Icon(Icons.cloud_download), label: const Text('تنزيل مؤذنين إضافيين')),
            const SizedBox(height: 8),
            muted(context, 'الأذان الافتراضي مضمّن في التطبيق ويعمل بدون إنترنت. بقية المؤذنين تُنزَّل عند الطلب (قد يكون حجمها كبيرًا).', size: 12),
          ]);
        },
      ),
    );
  }
}
