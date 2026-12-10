import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/data/models/static_data.dart';

/// يوفّر لوحة ألوان السمة الحالية لكل الشجرة؛ يُعاد بناء من يعتمد عليها عند تغيّر السمة.
class PalScope extends InheritedWidget {
  final Pal pal;
  const PalScope({super.key, required this.pal, required super.child});
  @override
  bool updateShouldNotify(PalScope old) => old.pal != pal;
}

extension PalContext on BuildContext {
  Pal get pal => dependOnInheritedWidgetOfExactType<PalScope>()?.pal ?? _defaultPal;

  /// واجهة داكنة (مثل «إسلامي فخم» والسمات الليلية).
  bool get darkUi => pal.bg.computeLuminance() < 0.3;
}

final Pal _defaultPal = Pal.of(0);

/// أخضر "تم" ثابت في كل السمات.
const Color doneGreen = Color(0xFF2E9E5B);

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets margin;
  final VoidCallback? onTap;
  final double opacity;
  const Panel({super.key, required this.child, this.margin = const EdgeInsets.symmetric(vertical: 5), this.onTap, this.opacity = 1});
  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: Container(
        margin: margin,
        decoration: BoxDecoration(
          color: context.pal.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: context.pal.bd),
          boxShadow: context.darkUi ? null : const [BoxShadow(color: Color(0x0F0F6B4F), blurRadius: 12, offset: Offset(0, 3))],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(borderRadius: BorderRadius.circular(18), onTap: onTap, child: Padding(padding: const EdgeInsets.all(14), child: child)),
        ),
      ),
    );
  }
}

Widget muted(BuildContext context, String s, {double size = 13}) => Text(s, style: TextStyle(color: context.pal.mu, fontSize: size));

/// شريط علوي نظيف: عنوان واضح، زر رجوع مربّع مدوّر، وخط سفلي رفيع (ذهبي في الوضع الفخم).
PreferredSizeWidget gradientAppBar(BuildContext context, String title, {List<Widget>? actions, Widget? leading}) => AppBar(
      title: Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: context.pal.tx)),
      centerTitle: false,
      foregroundColor: context.pal.tx,
      iconTheme: IconThemeData(color: context.pal.g),
      actionsIconTheme: IconThemeData(color: context.pal.g),
      backgroundColor: context.pal.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      actions: actions,
      leading: leading,
      shape: Border(bottom: BorderSide(color: context.darkUi ? context.pal.gold.withValues(alpha: .55) : context.pal.bd, width: context.darkUi ? 1.5 : 1)),
    );

const Map<String, IconData> iconByKey = {
  'alarm': Icons.alarm,
  'wc': Icons.wc,
  'water': Icons.water_drop,
  'clothes': Icons.checkroom,
  'undress': Icons.dry_cleaning,
  'door': Icons.door_front_door,
  'home': Icons.home,
  'mosque': Icons.mosque,
  'call': Icons.campaign,
  'pray': Icons.self_improvement,
  'sun': Icons.wb_sunny,
  'sunset': Icons.nights_stay,
  'bed': Icons.bedtime,
  'eat': Icons.restaurant,
  'eat2': Icons.restaurant_menu,
  'heart': Icons.favorite,
  'spa': Icons.spa,
  'group': Icons.groups,
  'car': Icons.directions_car,
  'book': Icons.menu_book,
  'stories': Icons.auto_stories,
  'moon': Icons.nightlight_round,
  'clock': Icons.access_time,
  'repeat': Icons.repeat,
  'charity': Icons.volunteer_activism,
  'family': Icons.family_restroom,
  'star': Icons.star,
  'fasting': Icons.no_food,
  'fire': Icons.local_fire_department,
  'sunrise': Icons.wb_twilight,
};

IconData iconOf(String k) => iconByKey[k] ?? Icons.star;

/// أيقونة عادة: لو المفتاح اسم أيقونة معروف تُرسم، وإلا يُعتبر إيموجي.
Widget habitIcon(String k, {double size = 24, Color? color}) {
  final ic = iconByKey[k];
  if (ic != null) return Icon(ic, size: size, color: color);
  return Text(k, style: TextStyle(fontSize: size * .95, height: 1.1));
}

const List<String> emojiPresets = [
  '🕌', '📿', '🤲', '📖', '🌙', '☀️', '🌅', '🌃', '💧', '🧼', '🍽️', '🚗', '🏠', '👨‍👩‍👧', '❤️', '🌹',
  '🕋', '⭐', '✨', '🔥', '💰', '🥛', '🚶', '😴', '🧠', '📝', '🎧', '🌿', '🫶', '🕊️', '🤝', '⏰',
];

/// نافذة اختيار أيقونة: من القائمة الجاهزة، أو إيموجي من عندك. ترجع المفتاح المختار.
Future<String?> pickIcon(BuildContext context, String current) {
  final ctl = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) {
        var cur = current;
        Widget cell(String k, Widget child) => GestureDetector(
              onTap: () => Navigator.pop(c, k),
              child: Container(
                width: 44, height: 44, alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: cur == k ? context.pal.g : Colors.transparent, borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: cur == k ? context.pal.g : context.pal.bd),
                ),
                child: child,
              ),
            );
        return AlertDialog(
          title: const Text('اختر أيقونة'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final k in iconByKey.keys) cell(k, Icon(iconByKey[k], size: 22, color: cur == k ? context.pal.on : context.pal.tx)),
                ]),
                const SizedBox(height: 14),
                const Text('إيموجي', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 8, children: [for (final e in emojiPresets) cell(e, Text(e, style: const TextStyle(fontSize: 22)))]),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: TextField(controller: ctl, decoration: InputDecoration(labelText: context.tr('أو اكتب/الصق إيموجي أو رمز')))),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      final t = ctl.text.trim();
                      if (t.isNotEmpty) Navigator.pop(c, t.characters.take(1).toString());
                    },
                    child: const Text('تم'),
                  ),
                ]),
              ]),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء'))],
        );
      },
    ),
  );
}

/// أيقونة مقترحة لقسم من حصن المسلم حسب اسمه.
String hisnIconFor(String n) {
  const m = [
    ['الخلاء', '🚽'], ['الوضوء', '💧'], ['الثوب', '👕'], ['النوم', '🛏️'], ['الاستيقاظ', '🌅'], ['الصباح', '☀️'], ['المساء', '🌇'],
    ['المنزل', '🏠'], ['المسجد', '🕌'], ['الأذان', '📢'], ['الصلاة', '🤲'], ['السجود', '🤲'], ['الركوع', '🤲'], ['الطعام', '🍽️'], ['الصائم', '🌙'],
    ['السفر', '🧳'], ['الركوب', '🚗'], ['المطر', '🌧️'], ['الريح', '🌬️'], ['المريض', '🩺'], ['الميت', '🕊️'], ['القبر', '🕊️'], ['الحج', '🕋'],
    ['الاستغفار', '🌿'], ['الكرب', '💔'], ['الهم', '💔'], ['الزوج', '💍'], ['المجلس', '👥'], ['السلام', '🤝'], ['الغضب', '😤'],
  ];
  for (final e in m) {
    if (n.contains(e[0])) return e[1];
  }
  return '📿';
}
