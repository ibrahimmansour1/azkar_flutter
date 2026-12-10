import 'package:provider/provider.dart';
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/data/models/reminder.dart';
import 'package:azkar/features/reminders/presentation/reminders_view_model.dart';
import 'package:azkar/core/ui/ui.dart';

/// شاشة التنبيهات والأصوات: أضف تنبيهات بأوقات محددة وصوت من اختيارك.
class RemindersPage extends StatelessWidget {
  const RemindersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: gradientAppBar(context, 'التنبيهات والأصوات'),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _newReminder(context), icon: const Icon(Icons.add_alarm), label: const Text('تنبيه')),
      body: ListenableBuilder(
        listenable: context.read<RemindersViewModel>(),
        builder: (context, _) {
          final l = context.read<RemindersViewModel>().sorted;
          if (l.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('⏰', style: TextStyle(fontSize: 56)),
                  const SizedBox(height: 10),
                  const Text('لا توجد تنبيهات بعد', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                  const SizedBox(height: 6),
                  muted(context, 'أضف تنبيهًا بوقت محدد وصوت تختاره: نغمة مدمجة، أو من نغمات جهازك، أو أي ملف صوتي (مثل تلاوة أو أذان).'),
                  const SizedBox(height: 14),
                  FilledButton.icon(onPressed: () => _newReminder(context), icon: const Icon(Icons.add), label: const Text('إضافة تنبيه')),
                ]),
              ),
            );
          }
          return ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 96), children: [for (final r in l) _tile(context, r)]);
        },
      ),
    );
  }

  Widget _tile(BuildContext context, Reminder r) {
    return Panel(
      opacity: r.on ? 1 : .55,
      onTap: () => editReminder(context, r),
      child: Row(children: [
        Text(r.timeLabel, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold, fontFeatures: [FontFeature.tabularFigures()])),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.title.isEmpty ? 'تنبيه' : r.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            muted(context, '${context.read<RemindersViewModel>().repeatLabel(r)} • ${soundLabel(r.sound, r.soundName)}${r.loud ? ' • منبّه' : ''}', size: 12),
          ]),
        ),
        Switch(value: r.on, onChanged: (v) => context.read<RemindersViewModel>().toggle(r, v)),
      ]),
    );
  }

  Future<void> _newReminder(BuildContext context) async {
    final t = await showModalBottomSheet<ReminderTemplate?>(
      context: context,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const Padding(padding: EdgeInsets.all(14), child: Text('اختر قالبًا أو ابدأ من الصفر', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
          ListTile(leading: const Icon(Icons.add), title: const Text('تنبيه فارغ'), onTap: () => Navigator.pop(c, const ReminderTemplate('', '', '', 8, 0))),
          for (final t in reminderTemplates)
            ListTile(
              leading: const Icon(Icons.alarm), title: Text(t.name),
              subtitle: Text('${t.h.toString().padLeft(2, '0')}:${t.m.toString().padLeft(2, '0')}'),
              onTap: () => Navigator.pop(c, t),
            ),
        ]),
      ),
    );
    if (t != null && context.mounted) await editReminder(context, t.build(), isNew: true);
  }
}

/// محرر التنبيه (إضافة/تعديل).
Future<void> editReminder(BuildContext context, Reminder src, {bool isNew = false}) async {
  final r = src.copy();
  final title = TextEditingController(text: r.title), body = TextEditingController(text: r.body);
  var recurring = r.date.isEmpty;
  const dn = ['الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
  await showModalBottomSheet(
    context: context, isScrollControlled: true, backgroundColor: context.pal.bg,
    builder: (c) => StatefulBuilder(builder: (c, set) {
      Future<void> pickTime() async {
        final t = await showTimePicker(context: c, initialTime: TimeOfDay(hour: r.h, minute: r.m));
        if (t != null) set(() { r.h = t.hour; r.m = t.minute; });
      }

      Future<void> pickDate() async {
        final now = DateTime.now();
        final d = await showDatePicker(context: c, initialDate: r.date.isEmpty ? now : DateTime.parse(r.date), firstDate: now, lastDate: DateTime(now.year + 3));
        if (d != null) set(() => r.date = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
      }

      Widget soundTile(ReminderSound s) => RadioListTile<String>(
            dense: true, contentPadding: EdgeInsets.zero, value: s.spec, groupValue: r.sound, title: Text(s.name),
            secondary: s.spec == 'none' ? null : IconButton(icon: const Icon(Icons.play_circle_outline), onPressed: () => context.read<RemindersViewModel>().preview(s.spec, loud: r.loud, vol: r.vol)),
            onChanged: (v) => set(() { r.sound = v!; r.soundName = ''; }),
          );

      Future<void> pick(String kind) async {
        final s = await context.read<RemindersViewModel>().pick(kind);
        if (s != null) {
          set(() { r.sound = s.spec; r.soundName = s.name; });
          context.read<RemindersViewModel>().preview(s.spec, loud: r.loud, vol: r.vol);
        }
      }

      final custom = r.sound.startsWith('uri:');
      return Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(c).viewInsets.bottom + 16),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(isNew ? 'تنبيه جديد' : 'تعديل التنبيه', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            TextField(controller: title, decoration: InputDecoration(labelText: context.tr('العنوان'))),
            if (!r.dhikr) TextField(controller: body, decoration: InputDecoration(labelText: context.tr('النص (اختياري)'))),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('نص ذكر عشوائي من أذكاري'), value: r.dhikr, onChanged: (v) => set(() => r.dhikr = v)),
            OutlinedButton.icon(onPressed: pickTime, icon: const Icon(Icons.schedule), label: Text('الوقت: ${r.timeLabel}')),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: ChoiceChip(label: const SizedBox(width: double.infinity, child: Text('متكرر', textAlign: TextAlign.center)), selected: recurring, onSelected: (_) => set(() { recurring = true; r.date = ''; }))),
              const SizedBox(width: 8),
              Expanded(child: ChoiceChip(label: const SizedBox(width: double.infinity, child: Text('مرة واحدة', textAlign: TextAlign.center)), selected: !recurring, onSelected: (_) async { recurring = false; await pickDate(); set(() { if (r.date.isEmpty) recurring = true; }); })),
            ]),
            if (recurring)
              Wrap(spacing: 6, children: [
                for (final d in [6, 0, 1, 2, 3, 4, 5]) FilterChip(label: Text(dn[d]), selected: r.days.contains(d), onSelected: (v) => set(() => v ? r.days.add(d) : r.days.remove(d))),
              ])
            else
              OutlinedButton.icon(onPressed: pickDate, icon: const Icon(Icons.event), label: Text(r.date.isEmpty ? 'اختر التاريخ' : r.date)),
            if (recurring) muted(context, r.days.isEmpty ? 'كل يوم' : '', size: 12),
            const Divider(height: 24),
            const Text('الصوت', style: TextStyle(fontWeight: FontWeight.bold)),
            for (final s in builtinSounds) soundTile(s),
            if (custom) RadioListTile<String>(dense: true, contentPadding: EdgeInsets.zero, value: r.sound, groupValue: r.sound, title: Text('🎵 ${soundLabel(r.sound, r.soundName)}'), onChanged: (_) {}),
            Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: () => pick('ringtone'), icon: const Icon(Icons.notifications_active_outlined), label: const Text('نغمات الجهاز'))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(onPressed: () => pick('file'), icon: const Icon(Icons.audio_file_outlined), label: const Text('ملف صوتي'))),
            ]),
            const SizedBox(height: 8),
            Row(children: [const Icon(Icons.volume_down), Expanded(child: Slider(value: r.vol.toDouble(), min: 10, max: 100, divisions: 9, label: '${r.vol}%', onChanged: (v) => set(() => r.vol = v.round()))), const Icon(Icons.volume_up)]),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('منبّه قوي'), subtitle: const Text('يُسمع حتى في الوضع الصامت ويعمل بدقة عالية'), value: r.loud, onChanged: (v) => set(() => r.loud = v)),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('اهتزاز'), value: r.vibrate, onChanged: (v) => set(() => r.vibrate = v)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: FilledButton(
                  onPressed: () async {
                    r.title = title.text.trim().isEmpty ? 'تنبيه' : title.text.trim();
                    r.body = body.text.trim();
                    r.on = true;
                    await context.read<RemindersViewModel>().stopPreview();
                    await context.read<RemindersViewModel>().upsert(r);
                    if (c.mounted) Navigator.pop(c);
                  },
                  child: const Text('حفظ'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () { r.title = title.text.trim().isEmpty ? 'تنبيه' : title.text.trim(); r.body = body.text.trim(); context.read<RemindersViewModel>().test(r); },
                child: const Text('تجربة'),
              ),
              if (!isNew) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFB3261E)),
                  onPressed: () async { await context.read<RemindersViewModel>().remove(src); if (c.mounted) Navigator.pop(c); },
                  child: const Text('حذف'),
                ),
              ],
            ]),
          ]),
        ),
      );
    }),
  );
  await context.read<RemindersViewModel>().stopPreview();
}
