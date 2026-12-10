import 'package:flutter/material.dart' as m;
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:azkar/core/l10n/l10n.dart';

/// بديل لـ Text يترجم النص تلقائيًا حسب لغة التطبيق. النص العربي غير المترجَم (قرآن/أذكار) يبقى RTL حتى في الواجهة الإنجليزية.
class Text extends StatelessWidget {
  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool? softWrap;
  final TextDirection? textDirection;
  const Text(this.data, {super.key, this.style, this.textAlign, this.maxLines, this.overflow, this.softWrap, this.textDirection});

  /// Text.rich بدون ترجمة (للمحتوى العربي الخالص مثل المصحف).
  static Widget rich(InlineSpan span, {TextStyle? style, TextAlign? textAlign, int? maxLines, TextOverflow? overflow, TextDirection? textDirection}) =>
      m.Text.rich(span, style: style, textAlign: textAlign, maxLines: maxLines, overflow: overflow, textDirection: textDirection ?? TextDirection.rtl);

  @override
  Widget build(BuildContext context) {
    final l10n = context.read<L10n>();
    final t = l10n.tr(data);
    TextDirection? d = textDirection;
    if (d == null && l10n.isEn && l10n.hasArabic(t)) d = TextDirection.rtl;
    return m.Text(t, style: style, textAlign: textAlign, maxLines: maxLines, overflow: overflow, softWrap: softWrap, textDirection: d);
  }
}
