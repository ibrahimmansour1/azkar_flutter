import 'package:provider/provider.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/audio/audio_service.dart';
import 'package:azkar/core/l10n/l10n.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/data/models/library_data.dart';
import 'package:azkar/core/ui/ui.dart';

void _fail(BuildContext c) => ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('تعذّر تشغيل الصوت — تحقق من الاتصال بالإنترنت')));

/// زر تشغيل/إيقاف صوت ذكر واحد.
class AudioButton extends StatelessWidget {
  final String url;
  final double size;
  const AudioButton({super.key, required this.url, this.size = 26});

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: context.read<AudioService>(),
      builder: (context, _) {
        final cur = context.read<AudioService>().isCurrent(url);
        if (cur && context.read<AudioService>().loading) {
          return SizedBox(width: size + 16, height: size + 16, child: Padding(padding: const EdgeInsets.all(10), child: CircularProgressIndicator(strokeWidth: 2.5, color: context.pal.g)));
        }
        return IconButton(
          tooltip: 'استماع',
          iconSize: size,
          color: context.pal.g,
          icon: Icon(cur && context.read<AudioService>().playing ? Icons.pause_circle_filled : Icons.play_circle_fill),
          onPressed: () async { if (!await context.read<AudioService>().toggle(url) && context.mounted) _fail(context); },
        );
      },
    );
  }
}

/// شريط استماع للقسم كاملًا: زر + مؤشر تقدم قابل للسحب.
class AudioBar extends StatelessWidget {
  final String url;
  final String label;
  const AudioBar({super.key, required this.url, this.label = 'استماع للقسم كاملًا'});

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) return const SizedBox.shrink();
    return Panel(
      child: ListenableBuilder(
        listenable: context.read<AudioService>(),
        builder: (context, _) {
          final cur = context.read<AudioService>().isCurrent(url);
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              AudioButton(url: url, size: 34),
              const SizedBox(width: 6),
              Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold))),
              if (cur) IconButton(tooltip: 'إيقاف', icon: const Icon(Icons.stop_circle_outlined), onPressed: context.read<AudioService>().stop),
            ]),
            if (cur)
              StreamBuilder<Duration>(
                stream: context.read<AudioService>().position,
                builder: (context, s) {
                  final pos = s.data ?? Duration.zero;
                  final dur = context.read<AudioService>().duration ?? Duration.zero;
                  final max = dur.inMilliseconds.toDouble();
                  return Slider(
                    value: max <= 0 ? 0 : pos.inMilliseconds.clamp(0, dur.inMilliseconds).toDouble(),
                    max: max <= 0 ? 1 : max,
                    onChanged: max <= 0 ? null : (v) => context.read<AudioService>().seek(Duration(milliseconds: v.round())),
                  );
                },
              ),
          ]);
        },
      ),
    );
  }
}

/// منتقي ذكر من حصن المسلم (له صوت) بالبحث. يرجع الذكر المختار.
Future<HisnItem?> pickHisnItem(BuildContext context) {
  return showModalBottomSheet<HisnItem>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.pal.bg,
    builder: (c) {
      var q = '';
      return StatefulBuilder(builder: (c, set) {
        final all = <(HisnCat, HisnItem)>[
          for (final cat in Library.hisn) for (final i in cat.items) if (i.audio.isNotEmpty) (cat, i),
        ];
        final k = stripAr(q);
        final list = (k.isEmpty ? all : all.where((e) => stripAr(e.$2.text).contains(k) || stripAr(e.$1.name).contains(k))).take(80).toList();
        return SizedBox(
          height: MediaQuery.of(c).size.height * .8,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(autofocus: true, decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: context.tr('بحث في حصن المسلم…')), onChanged: (v) => set(() => q = v)),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: list.length,
                itemBuilder: (_, n) => ListTile(
                  title: Text(list[n].$2.text, maxLines: 3, overflow: TextOverflow.ellipsis),
                  subtitle: Text(list[n].$1.name),
                  trailing: AudioButton(url: list[n].$2.audio, size: 24),
                  onTap: () { context.read<AudioService>().stop(); Navigator.pop(c, list[n].$2); },
                ),
              ),
            ),
          ]),
        );
      });
    },
  );
}
