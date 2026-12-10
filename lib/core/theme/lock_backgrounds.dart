import 'package:azkar/features/settings/presentation/settings_view_model.dart';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:azkar/core/ui/ui.dart';

/// خلفية جاهزة لشاشات القفل. [colors] فارغة = ألوان السمة الحالية.
class LockBgPreset {
  final String id, name, pattern; // pattern: none | stars | geo | dunes | rays
  final List<int> colors;
  const LockBgPreset(this.id, this.name, this.colors, this.pattern);
}

const List<LockBgPreset> lockBgPresets = [
  LockBgPreset('default', 'لون السمة', [], 'none'),
  LockBgPreset('theme_geo', 'نقش إسلامي (السمة)', [], 'geo'),
  LockBgPreset('night', 'ليل وسماء نجوم', [0xFF0B1026, 0xFF1B2A5A], 'stars'),
  LockBgPreset('dawn', 'الفجر', [0xFF2B1B4A, 0xFFE07A5F], 'rays'),
  LockBgPreset('emerald', 'زمرد ونقش', [0xFF04372A, 0xFF0B6B4F], 'geo'),
  LockBgPreset('desert', 'كثبان الصحراء', [0xFF3B2A14, 0xFFC9A227], 'dunes'),
  LockBgPreset('ocean', 'أزرق المحيط', [0xFF042A4A, 0xFF1E7FA8], 'none'),
  LockBgPreset('rose', 'وردي ونقش', [0xFF4A1230, 0xFFB5476B], 'geo'),
  LockBgPreset('black', 'أسود (AMOLED)', [0xFF000000, 0xFF101010], 'none'),
];

LockBgPreset lockPresetOf(String id) => lockBgPresets.firstWhere((p) => p.id == id, orElse: () => lockBgPresets.first);

/// نفس ما يرسمه Android في LockBackground.kt: تدرج + نقش/صورة + تعتيم.
class LockBackdrop extends StatelessWidget {
  final String bgId, imagePath;
  final int dim; // 0..80
  final Widget? child;
  const LockBackdrop({super.key, required this.bgId, this.imagePath = '', this.dim = 0, this.child});

  /// الخلفية المطبّقة حاليًا من الإعدادات.
  factory LockBackdrop.of(SettingsViewModel s, {Widget? child}) => LockBackdrop(bgId: s.lockBg, imagePath: s.lockImage, dim: s.lockDim, child: child);

  @override
  Widget build(BuildContext context) {
    final isImg = bgId == 'image' && imagePath.isNotEmpty && File(imagePath).existsSync();
    final pr = lockPresetOf(bgId);
    final cols = pr.colors.length >= 2 ? [for (final c in pr.colors) Color(c)] : [context.pal.gd, context.pal.gm];
    final pat = bgId == 'theme_geo' ? 'geo' : pr.pattern;
    return Stack(fit: StackFit.expand, children: [
      DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: cols))),
      if (isImg) Image.file(File(imagePath), fit: BoxFit.cover),
      if (!isImg && pat != 'none') CustomPaint(painter: _PatternPainter(pat)),
      if (dim > 0 || isImg) ColoredBox(color: Colors.black.withValues(alpha: (isImg ? max(dim, 25) : dim) / 100)),
      if (child != null) child!,
    ]);
  }
}

class _PatternPainter extends CustomPainter {
  final String kind;
  _PatternPainter(this.kind);

  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = const Color(0x2EFFFFFF);
    switch (kind) {
      case 'stars':
        final r = Random(7);
        for (var i = 0; i < 70; i++) {
          p.color = Colors.white.withValues(alpha: (60 + r.nextInt(150)) / 255);
          c.drawCircle(Offset(r.nextDouble() * s.width, r.nextDouble() * s.height * .8), 1.2 + r.nextDouble() * 2.2, p);
        }
        p.color = const Color(0x46FFFFFF);
        c.drawCircle(Offset(s.width * .8, s.height * .12), 34, p);
        break;
      case 'geo':
        p..style = PaintingStyle.stroke..strokeWidth = 2;
        const st = 110.0;
        for (var y = 0.0; y < s.height + st; y += st) {
          for (var x = 0.0; x < s.width + st; x += st) {
            final path = Path();
            for (var i = 0; i < 16; i++) {
              final rr = i.isEven ? st * .42 : st * .42 * .62, a = i * pi / 8;
              final pt = Offset(x + cos(a) * rr, y + sin(a) * rr);
              i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
            }
            path.close();
            c.drawPath(path, p);
          }
        }
        break;
      case 'dunes':
        for (var k = 0; k < 4; k++) {
          final base = s.height * (.55 + k * .13), path = Path()..moveTo(0, s.height);
          for (var x = 0.0; x <= s.width; x += 12) {
            path.lineTo(x, base + sin((x / s.width * 2.2 + k) * pi) * 40);
          }
          path..lineTo(s.width, s.height)..close();
          p..style = PaintingStyle.fill..color = Colors.white.withValues(alpha: (22 + k * 10) / 255);
          c.drawPath(path, p);
        }
        break;
      case 'rays':
        final cx = s.width / 2, cy = s.height * .28;
        p..style = PaintingStyle.fill..color = const Color(0x28FFFFFF);
        for (var i = 0; i < 24; i++) {
          final a1 = i * 2 * pi / 24, a2 = a1 + pi / 48, L = s.height * 1.4;
          c.drawPath(Path()..moveTo(cx, cy)..lineTo(cx + cos(a1) * L, cy + sin(a1) * L)..lineTo(cx + cos(a2) * L, cy + sin(a2) * L)..close(), p);
        }
        break;
    }
  }

  @override
  bool shouldRepaint(_PatternPainter o) => o.kind != kind;
}
