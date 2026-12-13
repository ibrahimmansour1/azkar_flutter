import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/core/ui/ui.dart';
import 'package:azkar/core/utils/dates.dart';
import 'package:azkar/features/muhasaba/presentation/muhasaba_view_model.dart';
import 'package:azkar/features/muhasaba/presentation/versions_page.dart';
import 'package:azkar/features/time/presentation/time_page.dart';

/// التقارير: كل يوم بدرجته وقتها (من بصمته) — لا إعادة حساب بمجموعة واحدة.
class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MuhasabaViewModel>();
    final n = vm.now;
    final days = [for (var i = 13; i >= 0; i--) DateTime(n.year, n.month, n.day - i)];
    final recs = [for (final d in days) vm.days[dkey(d)]];
    final changed = {for (final r in recs) if (r != null) r.versionId}.length > 1;
    final a7 = vm.average(7);
    final a14 = vm.average(14);
    return Scaffold(
      backgroundColor: context.pal.bg,
      appBar: gradientAppBar(context, 'التقارير'),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('آخر 14 يوم', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: context.pal.tx)),
            const SizedBox(height: 10),
            SizedBox(
              height: 110,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (var i = 0; i < days.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                        Container(
                          key: Key('bar_${dkey(days[i])}'),
                          height: ((recs[i]?.score ?? 0) / 100 * 90).clamp(2, 90).toDouble(),
                          decoration: BoxDecoration(color: recs[i]?.score == null ? context.pal.bd : (recs[i]!.committed ? doneGreen : context.pal.g.withValues(alpha: .5)), borderRadius: BorderRadius.circular(4)),
                        ),
                        const SizedBox(height: 3),
                        Text('${days[i].day}', style: TextStyle(fontSize: 9, color: context.pal.mu)),
                      ]),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a7 == null ? 'لسه مفيش أيام مقفولة.' : 'متوسط آخر 7 أيام: ${a7.round()}', key: const Key('avg7')),
            if (a14 != null) Text('متوسط آخر 14 يوم: ${a14.round()}'),
            Text('السلسلة الحالية: ${vm.streak} يوم'),
            if (vm.recentEditNote != null) Padding(padding: const EdgeInsets.only(top: 6), child: muted(context, vm.recentEditNote!)),
            if (changed) Padding(padding: const EdgeInsets.only(top: 6), child: muted(context, 'الفترة دي فيها نسختين من بنودك، فخد الأرقام كإشارة مش حكم.', size: 12)),
          ]),
        ),
        Panel(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VersionsPage())), child: Row(children: [const Expanded(child: Text('تاريخ بنودي')), Icon(Icons.chevron_left, color: context.pal.mu)])),
        Panel(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TimePage())), child: Row(children: [const Expanded(child: Text('تقرير وقتك الأسبوعي')), Icon(Icons.chevron_left, color: context.pal.mu)])),
      ]),
    );
  }
}
