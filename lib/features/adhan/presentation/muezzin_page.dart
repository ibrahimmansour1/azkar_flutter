import 'package:provider/provider.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/features/adhan/data/adhan_player.dart';
import 'package:azkar/features/adhan/data/muezzin_repository.dart';
import 'package:azkar/features/adhan/domain/muezzin.dart';
import 'package:azkar/core/ui/ui.dart';

/// تنزيل مؤذنين إضافيين عند الطلب: الحجم قبل التنزيل، التقدّم، إعادة المحاولة، التخزين، الحذف.
class MuezzinPage extends StatefulWidget {
  const MuezzinPage({super.key});
  @override
  State<MuezzinPage> createState() => _MuezzinPageState();
}

class _MuezzinPageState extends State<MuezzinPage> {
  late final AdhanPlayer _player;

  @override
  void initState() {
    super.initState();
    _player = context.read<AdhanPlayer>();
    context.read<MuezzinRepository>().init().then((_) => context.read<MuezzinRepository>().loadList());
  }

  @override
  void dispose() {
    _player.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: gradientAppBar(context, 'المؤذنون', actions: [IconButton(tooltip: 'تحديث القائمة', icon: const Icon(Icons.refresh), onPressed: context.read<MuezzinRepository>().loadList)]),
      body: ListenableBuilder(
        listenable: context.read<MuezzinRepository>(),
        builder: (context, _) {
          if (context.read<MuezzinRepository>().loading && context.read<MuezzinRepository>().list.isEmpty) return const Center(child: CircularProgressIndicator());
          if (context.read<MuezzinRepository>().error != null && context.read<MuezzinRepository>().list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.cloud_off, size: 48),
                  const SizedBox(height: 8),
                  Text(context.read<MuezzinRepository>().error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton.icon(onPressed: context.read<MuezzinRepository>().loadList, icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة')),
                ]),
              ),
            );
          }
          if (context.read<MuezzinRepository>().list.isEmpty) return Center(child: muted(context, 'لا يوجد مؤذنون متاحون الآن.'));
          return ListView(padding: const EdgeInsets.all(12), children: [for (final m in context.read<MuezzinRepository>().list) _tile(m)]);
        },
      ),
    );
  }

  Widget _tile(Muezzin m) {
    context.read<MuezzinRepository>().loadSize(m);
    final done = context.read<MuezzinRepository>().downloaded.contains(m.id);
    final prog = context.read<MuezzinRepository>().progress[m.id];
    final failed = context.read<MuezzinRepository>().failed[m.id];
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.name, style: const TextStyle(fontWeight: FontWeight.bold)),
              if (m.location.isNotEmpty) muted(context, m.location, size: 12),
              muted(context, done ? 'محمّل على الجهاز' : 'الحجم: ${fmtSize(context.read<MuezzinRepository>().sizes[m.id])}', size: 12),
            ]),
          ),
          if (prog != null)
            SizedBox(width: 44, height: 44, child: Stack(alignment: Alignment.center, children: [CircularProgressIndicator(value: prog == 0 ? null : prog), Text('${(prog * 100).round()}', style: const TextStyle(fontSize: 11))]))
          else if (done) ...[
            IconButton(tooltip: 'استماع', icon: const Icon(Icons.play_circle_fill), color: context.pal.g, onPressed: () => context.read<AdhanPlayer>().play(m.id, preview: true)),
            IconButton(tooltip: 'حذف', icon: const Icon(Icons.delete_outline), onPressed: () => context.read<MuezzinRepository>().delete(m.id)),
          ] else
            FilledButton.icon(onPressed: () => context.read<MuezzinRepository>().download(m), icon: const Icon(Icons.download), label: Text(failed != null ? 'إعادة' : 'تنزيل')),
        ]),
        if (failed != null) Text('$failed — اضغط إعادة للمحاولة', style: const TextStyle(color: Color(0xFFB3261E), fontSize: 12)),
      ]),
    );
  }
}
