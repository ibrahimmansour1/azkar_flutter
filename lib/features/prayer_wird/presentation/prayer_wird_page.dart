import 'package:provider/provider.dart';
import 'package:azkar/data/models/static_data.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/features/prayer_times/domain/prayer_models.dart';
import 'package:azkar/features/prayer_times/presentation/prayer_view_model.dart';
import 'package:azkar/features/prayer_wird/data/prayer_wird_vm.dart';
import 'package:azkar/features/prayer_wird/presentation/prayer_levels_page.dart';
import 'package:azkar/features/prayer_wird/domain/prayer_task.dart';
import 'package:azkar/features/tasks/presentation/productivity_view_model.dart';
import 'package:azkar/core/ui/ui.dart';

String _hm(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'ص' : 'م'}';
}

/// ورد الصلوات: ربط الورد والمراجعة والأذكار بكل صلاة، مع تذكير في وقتها.
class PrayerWirdPage extends StatelessWidget {
  const PrayerWirdPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: gradientAppBar(context, 'ورد الصلوات', actions: [
          IconButton(tooltip: 'قوالب جاهزة', icon: const Icon(Icons.auto_awesome), onPressed: () => _templates(context)),
        ]),
        body: Column(children: [
          TabBar(
            isScrollable: true, labelColor: context.pal.g, unselectedLabelColor: context.pal.mu, indicatorColor: context.pal.gold,
            tabs: const [Tab(text: 'الصلوات'), Tab(text: 'السنن والنوافل'), Tab(text: 'قيام الليل'), Tab(text: 'ربط الورد')],
          ),
          Expanded(child: TabBarView(children: [const LevelsTab(), const SunnahTab(), const QiyamTab(), _linked(context)])),
        ]),
      ),
    );
  }

  Widget _linked(BuildContext context) {
    return ListenableBuilder(
        listenable: Listenable.merge([context.read<PrayerWirdVm>(), context.read<PrayerTimesViewModel>(), context.read<Prod>()]),
        builder: (context, _) {
          final t = context.read<PrayerTimesViewModel>().today;
          final total = context.read<PrayerWirdVm>().total, dn = context.read<PrayerWirdVm>().doneCount;
          return ListView(padding: const EdgeInsets.all(12), children: [
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('اربط وردك بالصلوات', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                muted(context, 'ضع لكل صلاة ما تريد قبلها أو بعدها (قراءة، مراجعة آيات، حفظ، أذكار…) ويذكّرك التطبيق في الوقت المناسب.', size: 12),
                if (total > 0) ...[
                  const SizedBox(height: 8),
                  ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: dn / total, minHeight: 8, color: context.pal.gold, backgroundColor: context.pal.bd)),
                  const SizedBox(height: 4),
                  Text('$dn من $total اليوم${dn == total ? ' — تقبّل الله ✓' : ''}'),
                ],
              ]),
            ),
            if (t == null) Panel(child: muted(context, 'حدد موقعك من شاشة الصلاة لتظهر أوقات الصلوات هنا وتصلك التذكيرات.', size: 12)),
            for (final p in wirdPrayers) _prayer(context, p.$1, p.$2, t?.times[Prayer.values.byName(p.$1)]),
            const SizedBox(height: 60),
          ]);
        },
    );
  }

  Widget _prayer(BuildContext context, String id, String name, DateTime? at) {
    final ts = context.read<PrayerWirdVm>().of(id);
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.access_time, color: context.pal.g),
          const SizedBox(width: 6),
          Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17))),
          if (at != null) muted(context, _hm(at)),
          IconButton(tooltip: 'إضافة', icon: const Icon(Icons.add_circle, size: 28), color: context.pal.g, onPressed: () => _edit(context, PrayerTask(id: context.read<PrayerWirdVm>().nextId(), prayer: id, kind: 'wird'), isNew: true)),
        ]),
        if (ts.isEmpty) muted(context, 'لا شيء مرتبط بهذه الصلاة بعد.', size: 12),
        for (final t in ts)
          InkWell(
            onLongPress: () => _edit(context, t),
            child: Row(children: [
              Checkbox(value: context.read<PrayerWirdVm>().isDone(t), onChanged: (_) => context.read<PrayerWirdVm>().toggle(t)),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.read<PrayerWirdVm>().label(t), style: TextStyle(decoration: context.read<PrayerWirdVm>().isDone(t) ? TextDecoration.lineThrough : null, color: t.on ? null : context.pal.mu)),
                  muted(context, '${wirdKinds[t.kind]} • ${t.after ? 'بعد' : 'قبل'} الصلاة بـ ${t.offset} د${t.on ? '' : ' • موقوفة'}', size: 11),
                ]),
              ),
              IconButton(icon: const Icon(Icons.edit, size: 18), onPressed: () => _edit(context, t)),
            ]),
          ),
      ]),
    );
  }

  void _templates(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.pal.bg,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(12), children: [
          const Padding(padding: EdgeInsets.all(8), child: Text('قوالب جاهزة (تُضاف فوق الموجود)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
          for (final e in const [
            ('khatma', 'ختمة موزّعة', 'ورد اليوم مقسوم على الصلوات الخمس بعد كل صلاة'),
            ('hifz', 'حفظ ومراجعة', 'حفظ بعد الفجر، مراجعة بعد العصر، آيات قبل النوم بعد العشاء'),
            ('after', 'أذكار بعد كل صلاة', 'أذكار بعد الصلاة + آية الكرسي لكل فرض'),
            ('night', 'يوم بين الصباح والمساء', 'أذكار الصباح بعد الفجر، المساء بعد المغرب، سورة الملك بعد العشاء'),
          ])
            Card(child: ListTile(title: Text(e.$2), subtitle: Text(e.$3), trailing: const Icon(Icons.add), onTap: () { Navigator.pop(c); context.read<PrayerWirdVm>().applyTemplate(e.$1); })),
        ]),
      ),
    );
  }

  Future<void> _edit(BuildContext context, PrayerTask t, {bool isNew = false}) async {
    final title = TextEditingController(text: t.title);
    final pages = TextEditingController(text: t.pages == t.pages.roundToDouble() ? '${t.pages.round()}' : '${t.pages}');
    final off = TextEditingController(text: '${t.offset}');
    await showDialog(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, set) {
        final tracks = context.read<Prod>().tracks.where((k) => k.kind == (t.kind == 'hifz' ? 'hifz' : 'review')).toList();
        return AlertDialog(
          title: Text(isNew ? 'إضافة للصلاة' : 'تعديل'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              DropdownButtonFormField<String>(
                value: t.kind, isExpanded: true,
                decoration: const InputDecoration(labelText: 'النوع'),
                items: [for (final e in wirdKinds.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                onChanged: (v) => set(() { t.kind = v!; t.trackId = null; }),
              ),
              DropdownButtonFormField<String>(
                value: t.prayer, isExpanded: true,
                decoration: const InputDecoration(labelText: 'الصلاة'),
                items: [for (final p in wirdPrayers) DropdownMenuItem(value: p.$1, child: Text(p.$2))],
                onChanged: (v) => set(() => t.prayer = v!),
              ),
              const SizedBox(height: 8),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [ButtonSegment(value: false, label: Text('قبل الصلاة')), ButtonSegment(value: true, label: Text('بعد الصلاة'))],
                selected: {t.after},
                onSelectionChanged: (v) => set(() => t.after = v.first),
              ),
              TextField(controller: off, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'بعد/قبل بكم دقيقة؟')),
              if (t.kind == 'wird') TextField(controller: pages, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'عدد الصفحات (يُضاف لورد اليوم)')),
              if (t.kind == 'review' || t.kind == 'hifz')
                DropdownButtonFormField<int?>(
                  value: tracks.any((k) => k.id == t.trackId) ? t.trackId : null, isExpanded: true,
                  decoration: InputDecoration(labelText: tracks.isEmpty ? 'لا توجد خطة — أنشئها من تبويب الورد' : 'الخطة المرتبطة'),
                  items: [const DropdownMenuItem<int?>(value: null, child: Text('بدون ربط (تأشير فقط)')), for (final k in tracks) DropdownMenuItem<int?>(value: k.id, child: Text(k.name))],
                  onChanged: (v) => set(() => t.trackId = v),
                ),
              if (t.kind == 'surah')
                DropdownButtonFormField<int>(
                  value: t.surah ?? 67, isExpanded: true,
                  decoration: const InputDecoration(labelText: 'السورة'),
                  items: [for (var i = 0; i < 114; i++) DropdownMenuItem(value: i + 1, child: Text('${i + 1}. ${surahNames[i]}'))],
                  onChanged: (v) => set(() => t.surah = v),
                ),
              if (t.kind == 'ayat' || t.kind == 'dhikr' || t.kind == 'custom' || t.kind == 'review' || t.kind == 'hifz')
                TextField(controller: title, decoration: InputDecoration(labelText: t.kind == 'ayat' ? 'الآيات (مثال: الملك 1-10)' : 'الوصف')),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('مفعّلة'), value: t.on, onChanged: (v) => set(() => t.on = v)),
            ]),
          ),
          actions: [
            if (!isNew) TextButton(onPressed: () { Navigator.pop(c); context.read<PrayerWirdVm>().remove(t); }, child: const Text('حذف', style: TextStyle(color: Color(0xFFB3261E)))),
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                t.title = title.text.trim();
                t.pages = double.tryParse(pages.text.trim()) ?? 1;
                t.offset = (int.tryParse(off.text.trim()) ?? 5).clamp(0, 180);
                Navigator.pop(c);
                isNew ? context.read<PrayerWirdVm>().add(t) : context.read<PrayerWirdVm>().update();
              },
              child: const Text('حفظ'),
            ),
          ],
        );
      }),
    );
  }
}
