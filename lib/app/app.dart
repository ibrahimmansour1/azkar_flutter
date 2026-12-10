import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:azkar/core/l10n/l10n.dart';
import 'package:azkar/data/models/static_data.dart';
import 'package:azkar/features/settings/presentation/settings_view_model.dart';
import 'package:azkar/features/home/presentation/root_view.dart';
import 'package:azkar/core/ui/ui.dart';

ThemeData buildTheme(Pal pal) {
  final dark = pal.bg.computeLuminance() < 0.3;
  final cs = ColorScheme(
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: pal.g, onPrimary: pal.on,
    secondary: pal.gold, onSecondary: onColor(pal.gold),
    error: const Color(0xFFB3261E), onError: Colors.white,
    surface: pal.card, onSurface: pal.tx,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: cs);
  return base.copyWith(
    scaffoldBackgroundColor: pal.bg,
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: pal.g, foregroundColor: pal.on, minimumSize: const Size(48, 46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), textStyle: const TextStyle(fontWeight: FontWeight.w700))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(foregroundColor: pal.g, minimumSize: const Size(48, 44), side: BorderSide(color: pal.g.withValues(alpha: .6)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: pal.g)),
    floatingActionButtonTheme: FloatingActionButtonThemeData(backgroundColor: pal.g, foregroundColor: pal.on, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
    segmentedButtonTheme: SegmentedButtonThemeData(style: ButtonStyle(
      shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      side: WidgetStatePropertyAll(BorderSide(color: pal.bd)),
      backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? pal.g : pal.card),
      foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? pal.on : pal.mu),
      visualDensity: VisualDensity.compact,
    )),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? pal.on : pal.mu),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? pal.g : pal.bd),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: pal.card,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: pal.bd)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: pal.bd)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: pal.g, width: 1.6)),
    ),
    chipTheme: ChipThemeData(backgroundColor: pal.card, side: BorderSide(color: pal.bd), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
    dialogTheme: DialogThemeData(backgroundColor: pal.card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
    textTheme: base.textTheme.apply(bodyColor: pal.tx, displayColor: pal.tx),
    dividerColor: pal.bd,
  );
}

class AzkarApp extends StatelessWidget {
  const AzkarApp({super.key});
  @override
  Widget build(BuildContext context) {
    final lang = context.watch<L10n>();
    final st = context.watch<SettingsViewModel>();
    final pal = Pal.of(st.theme);
    return MaterialApp(
      title: context.tr('أذكاري'),
      debugShowCheckedModeBanner: false,
      theme: buildTheme(pal),
      builder: (c, child) => PalScope(pal: pal, child: Directionality(textDirection: lang.isRtl ? TextDirection.rtl : TextDirection.ltr, child: child!)),
      // المفتاح يُعيد بناء الشجرة كلها عند تغيير اللغة (حتى العناصر const)
      home: Root(key: ValueKey(lang.lang)),
    );
  }
}
