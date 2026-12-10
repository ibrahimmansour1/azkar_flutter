import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:azkar/core/l10n/en_strings.dart';

/// وضع اللغة: ar عربي | en إنجليزي | mix عربي + إنجليزي.
class L10n extends ChangeNotifier {
  String lang = 'ar';
  static final _arabic = RegExp(r'[؀-ۿ]');
  final Map<String, String> _cache = {};

  bool get isEn => lang == 'en';
  bool get isRtl => lang != 'en';

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    lang = p.getString('lang') ?? 'ar';
  }

  Future<void> set(String l) async {
    lang = l;
    _cache.clear();
    final p = await SharedPreferences.getInstance();
    await p.setString('lang', l);
    notifyListeners();
  }

  /// ترجمة إنجليزية لنص عربي (أو null لو غير متوفرة).
  String? en(String ar) {
    final hit = enStrings[ar];
    if (hit != null) return hit;
    final c = _cache[ar];
    if (c != null) return c.isEmpty ? null : c;
    String? res;
    for (final (re, tpl) in enPatterns) {
      final m = re.firstMatch(ar);
      if (m != null) {
        res = tpl.replaceAllMapped(RegExp(r'\$(\d)'), (x) => m.group(int.parse(x[1]!)) ?? '');
        break;
      }
    }
    _cache[ar] = res ?? '';
    return res;
  }

  bool hasArabic(String s) => _arabic.hasMatch(s);

  /// النص حسب اللغة: عربي كما هو، إنجليزي، أو "عربي / English" للنصوص القصيرة.
  String tr(String ar) {
    if (lang == 'ar' || !hasArabic(ar)) return ar;
    final e = en(ar);
    if (e == null) return ar;
    if (lang == 'en') return e;
    return (ar.length <= 26 && !ar.contains('\n')) ? '$ar / $e' : ar;
  }
}

extension L10nContext on BuildContext {
  /// ترجمة نص عربي حسب لغة التطبيق الحالية.
  String tr(String ar) => read<L10n>().tr(ar);
}
