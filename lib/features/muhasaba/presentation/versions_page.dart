import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/core/ui/ui.dart';
import 'package:azkar/features/muhasaba/presentation/muhasaba_view_model.dart';

/// «تاريخ بنودي»: كل نسخة بتاريخها وعدد بنودها ومجموع نقاطها، مع «رجّع النسخة دي».
class VersionsPage extends StatelessWidget {
  const VersionsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MuhasabaViewModel>();
    final list = vm.versions.reversed.toList();
    return Scaffold(
      backgroundColor: context.pal.bg,
      appBar: gradientAppBar(context, 'تاريخ بنودي'),
      body: list.isEmpty
          ? Center(child: muted(context, 'لسه مفيش نسخ'))
          : ListView(padding: const EdgeInsets.all(14), children: [
              for (final v in list)
                Panel(
                  key: Key('ver_${v.id}'),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('من ${v.effectiveFrom}', style: TextStyle(fontWeight: FontWeight.w800, color: context.pal.tx)),
                        muted(context, '${v.base.length} بند · ${v.totalPoints} نقطة${v.note.isEmpty ? '' : ' · ${v.note}'}'),
                      ]),
                    ),
                    if (v.id != vm.current?.id) TextButton(key: Key('restore_${v.id}'), onPressed: () async { await vm.restoreVersion(v.id); if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتعمل نسخة جديدة منها. بتسري من بكرة.'))); }, child: const Text('رجّع النسخة دي')) else muted(context, 'الحالية'),
                  ]),
                ),
            ]),
    );
  }
}
