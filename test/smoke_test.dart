import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:azkar/core/l10n/l10n.dart';
import 'package:flutter/material.dart' show Scaffold;
import 'helpers/pump_app.dart';

void main() {
  testWidgets('boots with empty storage', (t) async {
    await pumpApp(t);
    expect(t.takeException(), isNull);
    expect(find.text('أذكاري'), findsWidgets);
  });

  testWidgets('boots with corrupt prefs', (t) async {
    await pumpApp(t, prefs: {'items': '{bad', 'hist': 'x', 'prog': '[1', 'hdays': 'nope', 'custom': '}{'});
    expect(t.takeException(), isNull);
    expect(find.text('أذكاري'), findsWidgets);
  });

  testWidgets('switching language to English flips direction to LTR and back', (t) async {
    await pumpApp(t);
    final l10n = Provider.of<L10n>(t.element(find.byType(Scaffold).first), listen: false);
    TextDirection dir() => Directionality.of(t.element(find.byType(Scaffold).first));
    expect(dir(), TextDirection.rtl);
    await t.runAsync(() => l10n.set('en'));
    await t.pump(const Duration(seconds: 3));
    expect(dir(), TextDirection.ltr);
    await t.runAsync(() => l10n.set('ar'));
    await t.pump(const Duration(seconds: 3));
    expect(dir(), TextDirection.rtl);
  });
}
