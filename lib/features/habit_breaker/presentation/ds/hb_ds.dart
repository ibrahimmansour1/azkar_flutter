import 'package:provider/provider.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/features/habit_breaker/data/habit_store.dart';

/// نظام التصميم للقسم: ألوان الغابة والعاج (الاتجاه الثاني: طريق ومحطات). لا أحمر في أي مكان.
class Hb {
  static bool dk = false; // يُضبط من HbEntry.build حسب السمة
  static Color get bg => dk ? const Color(0xFF16241E) : const Color(0xFFF8F7F2);
  static Color get surface => dk ? const Color(0xFF1D3128) : const Color(0xFFFFFFFF);
  static Color get sand => dk ? const Color(0xFF223A2F) : const Color(0xFFEDE7DB);
  static Color get border => dk ? const Color(0xFF2F443A) : const Color(0xFFE2DCCD);
  static Color get tx => dk ? const Color(0xFFF2EFE6) : const Color(0xFF26352E);
  static Color get mu => dk ? const Color(0xFFA9BDB1) : const Color(0xFF5A6A61);
  static Color get forest => const Color(0xFF214D3B);
  static Color get emerald => dk ? const Color(0xFF4E9B7A) : const Color(0xFF28654D);
  static Color get sage => const Color(0xFF8FAF98);
  static Color get mint => dk ? const Color(0xFF28402F) : const Color(0xFFDCE9DE);
  static Color get gold => dk ? const Color(0xFFC9A16B) : const Color(0xFFB99A60);
  static Color get amber => const Color(0xFFC9A16B);
  static Color get warm => dk ? const Color(0xFF2A3A30) : const Color(0xFFF4EEE1);
  static Color get onForest => const Color(0xFFF8F7F2);
  static const room = Color(0xFF0F1B16);
  static const fs = TextStyle(fontFamily: 'IBMPlexSansArabic');

  /// تُضبط من HbEntry من إعدادات القسم (دوال ثابتة بلا context).
  static bool reduceMotion = false, haptics = true;

  static Duration d([int ms = 240]) => reduceMotion ? Duration.zero : Duration(milliseconds: ms);
  static void tap() { if (haptics) HapticFeedback.selectionClick(); }
  static void soft() { if (haptics) HapticFeedback.lightImpact(); }
}

TextStyle hbT(double size, {FontWeight w = FontWeight.w500, Color? c, double h = 1.5}) => TextStyle(fontSize: size, fontWeight: w, color: c ?? Hb.tx, height: h);

class HbScaffold extends StatelessWidget {
  final String title;
  final Widget body;
  final List<Widget>? actions;
  final Color? bg;
  final Widget? bottom;
  const HbScaffold({super.key, required this.title, required this.body, this.actions, this.bg, this.bottom});
  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: bg ?? Hb.bg,
          appBar: AppBar(backgroundColor: bg ?? Hb.bg, surfaceTintColor: Colors.transparent, elevation: 0, foregroundColor: Hb.tx, iconTheme: IconThemeData(color: Hb.emerald), title: Text(title, style: hbT(19, w: FontWeight.w800)), actions: actions),
          body: SafeArea(child: body),
          bottomNavigationBar: bottom,
        ),
      );
}

class HbCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final EdgeInsets pad, margin;
  const HbCard({super.key, required this.child, this.onTap, this.color, this.pad = const EdgeInsets.all(16), this.margin = const EdgeInsets.symmetric(vertical: 6)});
  @override
  Widget build(BuildContext context) => Container(
        margin: margin,
        decoration: BoxDecoration(color: color ?? Hb.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Hb.border)),
        child: Material(color: Colors.transparent, child: InkWell(borderRadius: BorderRadius.circular(20), onTap: onTap == null ? null : () { Hb.tap(); onTap!(); }, child: Padding(padding: pad, child: child))),
      );
}

class HbButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool primary;
  final IconData? icon;
  final Color? color;
  const HbButton(this.label, {super.key, this.onTap, this.primary = true, this.icon, this.color});
  @override
  Widget build(BuildContext context) {
    final bgc = primary ? (color ?? Hb.forest) : Colors.transparent;
    final fg = primary ? Hb.onForest : (color ?? Hb.emerald);
    return Semantics(
      button: true, label: label,
      child: Material(
        color: bgc, borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16), onTap: onTap == null ? null : () { Hb.tap(); onTap!(); },
          child: Container(
            constraints: const BoxConstraints(minHeight: 52, minWidth: double.infinity), padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12), alignment: Alignment.center,
            decoration: primary ? null : BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: Hb.border)),
            child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              if (icon != null) ...[Icon(icon, size: 20, color: fg), const SizedBox(width: 8)],
              Flexible(child: Text(label, style: hbT(16, w: FontWeight.w700, c: onTap == null ? fg.withValues(alpha: .5) : fg), textAlign: TextAlign.center)),
            ]),
          ),
        ),
      ),
    );
  }
}

class HbChoice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  const HbChoice(this.label, this.selected, this.onTap, {super.key, this.icon});
  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected, button: true,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width - 40), child: InkWell(
          borderRadius: BorderRadius.circular(14), onTap: () { Hb.tap(); onTap(); },
          child: AnimatedContainer(
            duration: Hb.d(180), constraints: const BoxConstraints(minHeight: 48), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: selected ? Hb.mint : Hb.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: selected ? Hb.emerald : Hb.border, width: selected ? 1.6 : 1)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: 18, color: Hb.emerald), const SizedBox(width: 8)],
              Flexible(child: Text(label, style: hbT(15, w: selected ? FontWeight.w700 : FontWeight.w500))),
              if (selected) ...[const SizedBox(width: 8), Icon(Icons.check_rounded, size: 18, color: Hb.emerald)],
            ]),
          ),
        )),
      );
}

class HbHeader extends StatelessWidget {
  final String text;
  final String? sub;
  const HbHeader(this.text, {super.key, this.sub});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(text, style: hbT(18, w: FontWeight.w800)), if (sub != null) Text(sub!, style: hbT(13, c: Hb.mu))]),
      );
}

class HbEmpty extends StatelessWidget {
  final String title, body;
  final String? action;
  final VoidCallback? onAction;
  const HbEmpty(this.title, this.body, {super.key, this.action, this.onAction});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 72, height: 72, child: CustomPaint(painter: TreePainter(1, Hb.sage))),
          const SizedBox(height: 14),
          Text(title, style: hbT(17, w: FontWeight.w800), textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(body, style: hbT(14, c: Hb.mu), textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 16), HbButton(action!, onTap: onAction)],
        ]),
      );
}

Future<T?> hbSheet<T>(BuildContext c, Widget Function(BuildContext) b) => showModalBottomSheet<T>(
      context: c, isScrollControlled: true, backgroundColor: Hb.surface, showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (x) => Directionality(textDirection: TextDirection.rtl, child: Padding(padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.of(x).viewInsets.bottom + 20), child: SingleChildScrollView(child: b(x)))),
    );

Future<bool> hbConfirm(BuildContext c, String title, String body, {String yes = 'تأكيد', String no = 'إلغاء'}) async =>
    await showDialog<bool>(
      context: c,
      builder: (x) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(backgroundColor: Hb.surface, title: Text(title, style: hbT(18, w: FontWeight.w800)), content: Text(body, style: hbT(15)), actions: [TextButton(onPressed: () => Navigator.pop(x, false), child: Text(no, style: hbT(15, c: Hb.mu))), TextButton(onPressed: () => Navigator.pop(x, true), child: Text(yes, style: hbT(15, w: FontWeight.w800, c: Hb.emerald)))])),
    ) ?? false;

void hbSnack(BuildContext c, String m, {String? action, VoidCallback? onAction}) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Directionality(textDirection: TextDirection.rtl, child: Text(m, style: const TextStyle(color: Colors.white))), backgroundColor: Hb.forest, behavior: SnackBarBehavior.floating, action: action == null ? null : SnackBarAction(label: action, textColor: Hb.amber, onPressed: onAction ?? () {}), duration: const Duration(seconds: 5)));

// ---------------- رسوم ----------------

/// مشهد البطل: تلال وطريق متعرج بثلاث محطات. progress 0..1 على الطريق.
class RoadPainter extends CustomPainter {
  final double progress;
  final int stage;
  final bool dark;
  RoadPainter(this.progress, this.stage, this.dark);
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final bg = Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: dark ? const [Color(0xFF1B3126), Color(0xFF16241E)] : const [Color(0xFF2C6A52), Color(0xFF214D3B)]).createShader(Rect.fromLTWH(0, 0, w, h));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h), const Radius.circular(24)), bg);
    c.save(); c.clipRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h), const Radius.circular(24)));
    final sun = Paint()..color = const Color(0xFFC9A16B).withValues(alpha: .85);
    c.drawCircle(Offset(w * .2, h * .22), 15, sun);
    Path hill(double y, double a) { final p = Path()..moveTo(0, h); p.lineTo(0, y); p.quadraticBezierTo(w * .3, y - a, w * .55, y); p.quadraticBezierTo(w * .8, y + a * .6, w, y - a * .3); p.lineTo(w, h); p.close(); return p; }
    c.drawPath(hill(h * .62, 26), Paint()..color = const Color(0xFF3B7A60).withValues(alpha: dark ? .5 : .55));
    c.drawPath(hill(h * .74, 20), Paint()..color = const Color(0xFF8FAF98).withValues(alpha: .35));
    final road = Path()..moveTo(w * .12, h * .96)..cubicTo(w * .35, h * .85, w * .2, h * .66, w * .5, h * .6)..cubicTo(w * .78, h * .54, w * .62, h * .4, w * .86, h * .3);
    c.drawPath(road, Paint()..color = const Color(0xFFF8F7F2).withValues(alpha: .25)..style = PaintingStyle.stroke..strokeWidth = 11..strokeCap = StrokeCap.round);
    final m = road.computeMetrics().first;
    final done = m.extractPath(0, m.length * progress.clamp(0, 1));
    c.drawPath(done, Paint()..color = const Color(0xFFC9A16B)..style = PaintingStyle.stroke..strokeWidth = 5..strokeCap = StrokeCap.round);
    for (var i = 0; i < 3; i++) {
      final t = m.getTangentForOffset(m.length * (.33 + i * .33 - (i == 0 ? .0 : 0)).clamp(0, 1))!.position;
      final reached = i < stage;
      c.drawCircle(t, 9, Paint()..color = const Color(0xFFF8F7F2));
      c.drawCircle(t, 5.5, Paint()..color = (i < stage ? const Color(0xFFC9A16B) : const Color(0xFF8FAF98)));
      if (reached && i == stage - 1) c.drawCircle(t, 13, Paint()..color = const Color(0xFFC9A16B).withValues(alpha: .3)..style = PaintingStyle.stroke..strokeWidth = 2);
    }
    final pos = m.getTangentForOffset(m.length * progress.clamp(0, 1))!.position;
    c.drawCircle(pos, 8, Paint()..color = const Color(0xFFF8F7F2));
    c.drawCircle(pos, 4.5, Paint()..color = const Color(0xFF214D3B));
    c.restore();
  }
  @override
  bool shouldRepaint(RoadPainter o) => o.progress != progress || o.stage != stage || o.dark != dark;
}

/// شجرة الرحلة: ثماني مراحل نمو. لا تموت ولا تذبل.
class TreePainter extends CustomPainter {
  final int stage; // 0..7
  final Color trunk;
  TreePainter(this.stage, [this.trunk = const Color(0xFF8B6B4A)]);
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final leaf = Paint()..color = const Color(0xFF3B7A60);
    final leaf2 = Paint()..color = const Color(0xFF6FA487);
    c.drawOval(Rect.fromCenter(center: Offset(w / 2, h * .94), width: w * .6, height: h * .08), Paint()..color = Colors.black.withValues(alpha: .08));
    if (stage <= 0) { c.drawOval(Rect.fromCenter(center: Offset(w / 2, h * .9), width: w * .12, height: h * .08), Paint()..color = trunk); return; }
    final th = h * (.12 + .5 * (stage.clamp(1, 7) / 7));
    final stroke = Paint()..color = trunk..strokeWidth = math.max(2, w * (.015 + stage * .008))..strokeCap = StrokeCap.round;
    final top = Offset(w / 2, h * .92 - th);
    c.drawLine(Offset(w / 2, h * .92), top, stroke);
    if (stage == 1) { c.drawLine(Offset(w / 2, h * .92), Offset(w * .4, h * .97), stroke..strokeWidth = 2); c.drawLine(Offset(w / 2, h * .92), Offset(w * .6, h * .97), stroke); }
    if (stage >= 2) { c.drawOval(Rect.fromCenter(center: top.translate(-w * .05, 2), width: w * .12, height: h * .06), leaf2); c.drawOval(Rect.fromCenter(center: top.translate(w * .05, -3), width: w * .12, height: h * .06), leaf); }
    if (stage >= 3) {
      for (final a in [-1.0, 1.0]) { c.drawLine(Offset(w / 2, h * .92 - th * .55), Offset(w / 2 + a * w * .14, h * .92 - th * .8), stroke..strokeWidth = 3); c.drawCircle(Offset(w / 2 + a * w * .16, h * .92 - th * .82), w * .06, leaf2); }
    }
    if (stage >= 4) { c.drawCircle(top.translate(0, -h * .02), w * (.12 + .02 * (stage - 4)), leaf); c.drawCircle(top.translate(-w * .12, h * .04), w * .09, leaf2); c.drawCircle(top.translate(w * .12, h * .04), w * .09, leaf2); }
    if (stage >= 5) { c.drawCircle(top.translate(-w * .2, h * .1), w * .1, leaf); c.drawCircle(top.translate(w * .2, h * .1), w * .1, leaf); }
    if (stage >= 6) { c.drawCircle(top.translate(0, -h * .1), w * .12, leaf2); c.drawCircle(top.translate(-w * .26, h * .02), w * .08, leaf2); c.drawCircle(top.translate(w * .26, h * .02), w * .08, leaf2); }
    if (stage >= 7) { final f = Paint()..color = const Color(0xFFC9A16B); for (final o in [Offset(-.14, -.02), Offset(.1, .02), Offset(0, -.12), Offset(.22, .1), Offset(-.22, .08)]) { c.drawCircle(top.translate(o.dx * w, o.dy * h), w * .022, f); } }
  }
  @override
  bool shouldRepaint(TreePainter o) => o.stage != stage;
}

/// موجة هادئة لمؤقت الإلحاح (لا أحمر ولا وميض).
class WavePainter extends CustomPainter {
  final double fill, phase;
  final Color color;
  WavePainter(this.fill, this.phase, this.color);
  @override
  void paint(Canvas c, Size s) {
    final r = s.shortestSide / 2;
    c.save(); c.clipPath(Path()..addOval(Rect.fromCircle(center: s.center(Offset.zero), radius: r)));
    final y = s.height * (1 - fill.clamp(0, 1));
    final p = Path()..moveTo(0, s.height)..lineTo(0, y);
    for (double x = 0; x <= s.width; x += 4) { p.lineTo(x, y + math.sin((x / s.width * 2 * math.pi) + phase) * 6); }
    p..lineTo(s.width, s.height)..close();
    c.drawPath(p, Paint()..color = color.withValues(alpha: .55));
    c.restore();
    c.drawCircle(s.center(Offset.zero), r - 1, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 2);
  }
  @override
  bool shouldRepaint(WavePainter o) => true;
}

/// شارة إنجاز بشكل مختلف لكل مجموعة (أشكال أصلية).
class BadgePainter extends CustomPainter {
  final String group;
  final bool earned;
  BadgePainter(this.group, this.earned);
  @override
  void paint(Canvas c, Size s) {
    final col = earned ? Hb.gold : Hb.border;
    final fill = Paint()..color = earned ? Hb.gold.withValues(alpha: .18) : Hb.sand;
    final line = Paint()..color = col..style = PaintingStyle.stroke..strokeWidth = 2.4..strokeCap = StrokeCap.round;
    final o = s.center(Offset.zero), r = s.shortestSide / 2 - 3;
    final p = Path();
    final n = switch (group) { 'البداية' => 0, 'الاستمرار' => 8, 'المقاومة' => 6, 'الوعي' => 5, 'العودة' => 4, _ => 10 };
    if (n == 0) { p.addOval(Rect.fromCircle(center: o, radius: r)); }
    else { for (var i = 0; i < n; i++) { final a = -math.pi / 2 + i * 2 * math.pi / n; final pt = o + Offset(math.cos(a), math.sin(a)) * (n >= 8 && i.isOdd ? r * .78 : r); i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy); } p.close(); }
    c.drawPath(p, fill); c.drawPath(p, line);
    final inner = Path()..moveTo(o.dx, o.dy + r * .35)..quadraticBezierTo(o.dx - r * .5, o.dy, o.dx, o.dy - r * .35)..quadraticBezierTo(o.dx + r * .5, o.dy, o.dx, o.dy + r * .35);
    c.drawPath(inner, line);
  }
  @override
  bool shouldRepaint(BadgePainter o) => o.earned != earned || o.group != group;
}

class Gauge extends StatelessWidget {
  final double value;
  final Color? color;
  final double height;
  const Gauge(this.value, {super.key, this.color, this.height = 8});
  @override
  Widget build(BuildContext context) => ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: value.clamp(0.0, 1.0).toDouble(), minHeight: height, backgroundColor: Hb.sand, valueColor: AlwaysStoppedAnimation(color ?? Hb.emerald)));
}

/// رموز أنماط اليوم (رمز + لون خافت، ليس اللون وحده).
IconData dayIcon(String code) => switch (code) { 'clean' => Icons.check_circle_rounded, 'near_miss' => Icons.shield_rounded, 'relapse' => Icons.change_history_rounded, _ => Icons.radio_button_unchecked_rounded };
Color dayColor(String code) => switch (code) { 'clean' => Hb.emerald, 'near_miss' => Hb.gold, 'relapse' => const Color(0xFFB07D4F), _ => Hb.sage };
