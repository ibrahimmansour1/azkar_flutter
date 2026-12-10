import 'package:provider/provider.dart';
import 'package:azkar/core/platform/platform_features.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/core/ui/ui.dart';

/// وصف كل صلاحية: المفتاح يطابق ما يفهمه كود Android.
class _Perm {
  final String key, title, why;
  final IconData icon;
  final bool required;
  const _Perm(this.key, this.title, this.why, this.icon, {this.required = true});
}

const _perms = [
  _Perm('overlay', 'الظهور فوق التطبيقات', 'ضروري لشاشة الذكر الإجبارية والبوب أب والورد فوق أي تطبيق.', Icons.layers_outlined),
  _Perm('notif', 'الإشعارات', 'لعرض التنبيهات والإشعار الدائم الذي يُبقي الخدمة تعمل.', Icons.notifications_active_outlined),
  _Perm('exact', 'المنبّهات الدقيقة', 'ليرنّ التنبيه في الدقيقة المحددة بالضبط حتى والشاشة مطفأة.', Icons.alarm),
  _Perm('battery', 'استثناء توفير البطارية', 'يمنع النظام من إيقاف الخدمة والتنبيهات في الخلفية.', Icons.battery_charging_full),
];

/// ملخّص الصلاحيات داخل الإعدادات + زر لفتح مركز الصلاحيات.
class PermissionsPanel extends StatefulWidget {
  const PermissionsPanel({super.key});
  @override
  State<PermissionsPanel> createState() => _PermissionsPanelState();
}

class _PermissionsPanelState extends State<PermissionsPanel> with WidgetsBindingObserver {
  Map<String, bool> st = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final m = <String, bool>{};
    for (final p in _perms) {
      m[p.key] = await context.read<PlatformFeatures>().has(p.key);
    }
    if (mounted) setState(() => st = m);
  }

  @override
  Widget build(BuildContext context) {
    final ok = st.values.where((v) => v).length;
    final all = st.length == _perms.length && ok == _perms.length;
    return Panel(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PermissionsPage())).then((_) => _refresh()),
      child: Row(children: [
        Icon(all ? Icons.verified_user : Icons.shield_outlined, color: all ? doneGreen : context.pal.gold),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('الصلاحيات', style: TextStyle(fontWeight: FontWeight.bold)),
            muted(context, all ? 'كل الصلاحيات ممنوحة ✓' : 'ممنوح $ok من ${_perms.length} — اضغط للإكمال'),
          ]),
        ),
        const Icon(Icons.chevron_left),
      ]),
    );
  }
}

/// مركز الصلاحيات: كل صلاحية بشرحها وزر منحها، ويتحدّث تلقائيًا عند الرجوع من إعدادات النظام.
class PermissionsPage extends StatefulWidget {
  const PermissionsPage({super.key});
  @override
  State<PermissionsPage> createState() => _PermissionsPageState();
}

class _PermissionsPageState extends State<PermissionsPage> with WidgetsBindingObserver {
  Map<String, bool> st = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final m = <String, bool>{};
    for (final p in _perms) {
      m[p.key] = await context.read<PlatformFeatures>().has(p.key);
    }
    if (mounted) setState(() => st = m);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: gradientAppBar(context, 'الصلاحيات'),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        for (final p in _perms)
          Panel(
            child: Row(children: [
              Icon(p.icon, color: st[p.key] == true ? doneGreen : context.pal.g, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                  muted(context, p.why, size: 12),
                ]),
              ),
              if (st[p.key] == true)
                const Icon(Icons.check_circle, color: doneGreen)
              else
                FilledButton(onPressed: () async { await context.read<PlatformFeatures>().request(p.key); }, child: const Text('منح')),
            ]),
          ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('تشغيل تلقائي بعد إعادة التشغيل', style: TextStyle(fontWeight: FontWeight.bold)),
            muted(context, 'بعض الأجهزة (شاومي، هواوي، أوبو، فيفو، سامسونج) تمنع التطبيقات من العمل في الخلفية. افتح إعدادات التطبيق وفعّل: التشغيل التلقائي (Autostart) واجعل البطارية "بدون قيود".', size: 12),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: () => context.read<PlatformFeatures>().openAppSettings(), icon: const Icon(Icons.settings_applications_outlined), label: const Text('فتح إعدادات التطبيق')),
          ]),
        ),
        TextButton(onPressed: _refresh, child: const Text('تحديث الحالة')),
      ]),
    );
  }
}
