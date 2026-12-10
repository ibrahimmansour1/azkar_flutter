import 'package:azkar/app/context_ext.dart';
import 'package:azkar/features/settings/presentation/settings_view_model.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/core/theme/lock_backgrounds.dart';
import 'package:azkar/data/models/app_models.dart';
import 'package:azkar/core/ui/ui.dart';

/// الشاشة الإجبارية: لا تُغلق إلا بإتمام العدّاد أو بزر تخطي.
class LockScreen extends StatefulWidget {
  final Item item;
  final void Function(int count) onClose;
  const LockScreen({super.key, required this.item, required this.onClose});
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  int n = 0;
  bool closing = false;

  void _tap() {
    if (closing) return;
    HapticFeedback.selectionClick();
    setState(() => n++);
    if (n >= widget.item.target) {
      closing = true;
      HapticFeedback.mediumImpact();
      Timer(const Duration(milliseconds: 700), () => widget.onClose(n));
    }
  }

  @override
  Widget build(BuildContext context) {
    context.watch<SettingsViewModel>();
    final d = widget.item;
    final done = n >= d.target;
    return Material(
      child: LockBackdrop.of(context.settings,
        child: Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(center: const Alignment(0, -.7), radius: 1, colors: [context.pal.gold.withValues(alpha: .22), Colors.transparent]),
          ),
          padding: const EdgeInsets.all(24),
          child: SafeArea(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Text('رَطِّب لسانك بذكر الله', style: TextStyle(color: Colors.white70, fontSize: 14)),
              const SizedBox(height: 16),
              Text(d.text, textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 26, height: 1.8, shadows: [Shadow(blurRadius: 12, color: Colors.black38)])),
              if (d.virtue.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(d.virtue, textAlign: TextAlign.center, style: TextStyle(color: context.pal.gold, fontSize: 14)),
              ],
              const SizedBox(height: 26),
              GestureDetector(
                onTap: _tap,
                child: Container(
                  width: 190, height: 190,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle, color: Colors.white.withValues(alpha: .12),
                    border: Border.all(color: Colors.white.withValues(alpha: .35), width: 6),
                  ),
                  alignment: Alignment.center,
                  child: Text(done ? '✓' : '$n', style: const TextStyle(color: Colors.white, fontSize: 44)),
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: 260,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (n / d.target).clamp(0, 1).toDouble(), minHeight: 8,
                    color: context.pal.gold, backgroundColor: Colors.white24,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(done ? 'تقبّل الله' : '$n من ${d.target}', style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 22),
              if (!context.settings.strict)
                TextButton(
                  onPressed: closing ? null : () { closing = true; widget.onClose(n); },
                  child: const Text('تخطي ✕', style: TextStyle(color: Colors.white70, fontSize: 16)),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- أذكاري
