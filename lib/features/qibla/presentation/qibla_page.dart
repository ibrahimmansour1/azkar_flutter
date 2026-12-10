import 'package:azkar/data/models/static_data.dart';
import 'package:provider/provider.dart';
import 'dart:math';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_qiblah/flutter_qiblah.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/features/prayer_times/domain/prayer_prefs.dart';
import 'package:azkar/features/prayer_times/presentation/city_picker.dart';
import 'package:azkar/features/prayer_times/presentation/prayer_view_model.dart';
import 'package:azkar/features/qibla/domain/qibla_math.dart';
import 'package:azkar/core/ui/ui.dart';

/// شاشة القبلة: بوصلة حية + الاتجاه الرقمي (يعمل حتى بدون بوصلة).
class QiblaPage extends StatelessWidget {
  const QiblaPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: gradientAppBar(context, 'اتجاه القبلة'),
      body: ListenableBuilder(
        listenable: Listenable.merge([context.read<PrayerTimesViewModel>(), context.read<PrayerPrefs>()]),
        builder: (context, _) {
          final pl = context.read<PrayerTimesViewModel>().place;
          if (pl == null) return _needLocation(context);
          final bearing = qiblaBearing(pl.lat, pl.lng);
          return ListView(padding: const EdgeInsets.all(16), children: [
            Panel(
              child: Column(children: [
                Text('${bearing.toStringAsFixed(1)}°', style: const TextStyle(fontSize: 38, fontWeight: FontWeight.bold)),
                muted(context, 'اتجاه القبلة من الشمال (باتجاه عقارب الساعة)'),
                muted(context, '${pl.label} • المسافة إلى الكعبة ≈ ${kaabaDistanceKm(pl.lat, pl.lng).round()} كم', size: 12),
              ]),
            ),
            const SizedBox(height: 10),
            _Compass(bearing: bearing),
            const SizedBox(height: 10),
            Panel(child: muted(context, 'للدقة: أبعد الهاتف عن المعادن والمغناطيس، وحرّكه على شكل رقم 8 في الهواء لمعايرة البوصلة.', size: 12)),
          ]);
        },
      ),
    );
  }

  Widget _needLocation(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.explore_off, size: 56),
            const SizedBox(height: 10),
            const Text('حدد موقعك', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            muted(context, 'نحتاج موقعك لحساب اتجاه القبلة. اختر مدينتك أو فعّل الموقع.'),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () async {
                final c = await pickEgyptCity(context);
                if (c != null) await context.read<PrayerTimesViewModel>().setCity(c.id);
              },
              icon: const Icon(Icons.location_city),
              label: const Text('اختيار مدينة'),
            ),
            OutlinedButton.icon(onPressed: context.read<PrayerTimesViewModel>().useGps, icon: const Icon(Icons.my_location), label: const Text('استخدام موقعي')),
          ]),
        ),
      );
}

class _Compass extends StatelessWidget {
  final double bearing;
  const _Compass({required this.bearing});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QiblahDirection>(
      stream: FlutterQiblah.qiblahStream,
      builder: (context, s) {
        if (s.hasError) return _fallback(context, 'تعذّر قراءة البوصلة (${_why(s.error)}). الاتجاه الرقمي أعلاه صحيح، وجرّب فتح الموقع/المعايرة.');
        if (!s.hasData) {
          return const SizedBox(height: 280, child: Center(child: CircularProgressIndicator()));
        }
        final heading = s.data!.direction; // اتجاه رأس الهاتف عن الشمال
        final aligned = ((bearing - heading + 540) % 360 - 180).abs() < 3;
        return Column(children: [
          SizedBox(
            height: 300,
            child: CustomPaint(painter: _DialPainter(pal: context.pal, dark: context.darkUi, heading: heading, bearing: bearing, aligned: aligned), size: Size.infinite),
          ),
          Text(aligned ? '✓ أنت تواجه القبلة' : 'دُر حتى يتطابق السهم الذهبي مع أعلى الشاشة',
              style: TextStyle(color: aligned ? doneGreen : context.pal.mu, fontWeight: FontWeight.bold)),
          muted(context, 'اتجاه هاتفك: ${heading.toStringAsFixed(0)}°', size: 12),
        ]);
      },
    );
  }

  String _why(Object? e) {
    final t = '$e';
    if (t.contains('LocationServiceDisabled')) return 'خدمة الموقع مغلقة';
    if (t.contains('PERMISSION') || t.contains('denied')) return 'إذن الموقع مرفوض';
    return 'مستشعر غير متاح';
  }

  Widget _fallback(BuildContext context, String msg) => Panel(
        child: Column(children: [
          const Icon(Icons.sensors_off, size: 40),
          const SizedBox(height: 6),
          Text(msg, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          muted(context, 'معايرة: حرّك الهاتف على شكل رقم 8 بعيدًا عن المعادن.', size: 12),
        ]),
      );
}

class _DialPainter extends CustomPainter {
  final double heading, bearing;
  final bool aligned;
  final Pal pal;
  final bool dark;
  _DialPainter({required this.heading, required this.bearing, required this.aligned, required this.pal, required this.dark});

  @override
  void paint(Canvas c, Size size) {
    final ctr = size.center(Offset.zero);
    final r = min(size.width, size.height) / 2 - 6;
    final ring = Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = aligned ? doneGreen : pal.g;
    c.drawCircle(ctr, r, ring);
    // القرص يدور عكس اتجاه الهاتف ليبقى الشمال حقيقيًا
    c.save();
    c.translate(ctr.dx, ctr.dy);
    c.rotate(-heading * pi / 180);
    final tp = TextPainter(textDirection: TextDirection.rtl);
    for (final e in const {0: 'ش', 90: 'شرق', 180: 'ج', 270: 'غرب'}.entries) {
      tp.text = TextSpan(text: e.value, style: TextStyle(color: pal.tx, fontWeight: FontWeight.bold, fontSize: 16));
      tp.layout();
      c.save();
      c.rotate(e.key * pi / 180);
      tp.paint(c, Offset(-tp.width / 2, -r + 8));
      c.restore();
    }
    // سهم القبلة على القرص
    c.rotate(bearing * pi / 180);
    final arrow = Path()..moveTo(0, -r + 34)..lineTo(14, -r + 70)..lineTo(-14, -r + 70)..close();
    c.drawPath(arrow, Paint()..color = pal.gold);
    c.drawLine(Offset(0, -r + 70), Offset.zero, Paint()..color = pal.gold..strokeWidth = 4);
    c.restore();
    c.drawCircle(ctr, 7, Paint()..color = pal.g);
    // مؤشر ثابت أعلى الشاشة
    final top = Path()..moveTo(ctr.dx, ctr.dy - r - 2)..lineTo(ctr.dx + 9, ctr.dy - r - 16)..lineTo(ctr.dx - 9, ctr.dy - r - 16)..close();
    c.drawPath(top, Paint()..color = pal.tx);
  }

  @override
  bool shouldRepaint(_DialPainter o) => o.heading != heading || o.bearing != bearing || o.aligned != aligned || o.pal != pal;
}
