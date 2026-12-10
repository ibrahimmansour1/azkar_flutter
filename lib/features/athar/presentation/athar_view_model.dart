import 'package:flutter/foundation.dart';
import 'package:azkar/core/storage/prefs_store.dart';
import 'package:azkar/data/models/app_models.dart';

/// "أثر استوقفني": آيات وأحاديث وآثار مع ملاحظات المستخدم.
class AtharViewModel extends ChangeNotifier {
  final PrefsStore _p;
  AtharViewModel(this._p);

  List<Reflection> refl = [];

  void load() {
    refl = _p.getJson('refl', (d) => (d as List).map((e) => Reflection.fromJson(e as Map<String, dynamic>)).toList()) ?? [];
  }

  /// يحفظ بعد تعديل القائمة (الواجهة تعدّل [refl] مباشرة ثم تستدعي هذا).
  Future<void> change() async {
    await _p.setJson('refl', refl.map((e) => e.toJson()).toList());
    notifyListeners();
  }
}
