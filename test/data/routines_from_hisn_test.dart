import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/data/models/library_data.dart';
import 'package:azkar/data/models/static_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(Library.load);

  List<(String, int)> pairs(List<RItem> l) => [for (final r in l) (r.text, r.count)];
  List<(String, int)> hisn(int id) => [for (final z in Library.hisnById[id]!.items) (z.text, z.repeat)];

  test('morning azkar are exactly Hisn al-Muslim section 27', () {
    expect(pairs(routines[Cat.morning]!), hisn(27));
  });

  test('sleep azkar are exactly Hisn al-Muslim section 28', () {
    expect(pairs(routines[Cat.sleep]!), hisn(28));
  });

  test('evening azkar use the evening wording and no morning-only phrase', () {
    String bare(String t) => t.replaceAll(RegExp('[\u064B-\u0652]'), '');
    final ev = routines[Cat.evening]!.map((r) => bare(r.text)).toList();
    final all = ev.join('\n');
    for (final m in ['أَصْبَحْنَا وَأَصْبَحَ', 'أَصْبَحْتُ', 'مَا أَصْبَحَ', 'أَصْبَحْنَا عَلَى', 'خَيْرَ هَذَا الْيَوْمِ', 'النُّشُورُ']) {
      expect(all, isNot(contains(bare(m))), reason: m);
    }
    expect(ev, contains(bare('اللَّهُمَّ بِكَ أَمْسَيْنَا، وَبِكَ أَصْبَحْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ، وَإِلَيْكَ الْمَصِيرُ')));
    expect(all, contains(bare('أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ رَبِّ الْعَالَمِينَ، اللَّهُمَّ إِنِّي أَسْأَلُكَ خَيْرَ هَذِهِ اللَّيْلَةِ')));
    expect(all, contains(bare('اللَّهُمَّ إِنِّي أَمْسَيْتُ أُشْهِدُكَ')));
    expect(all, contains(bare('أَمْسَيْنَا عَلَى فِطْرَةِ الْإِسْلَامِ')));
  });

  test('evening keeps every shared item of section 27 with its count', () {
    final ev = pairs(routines[Cat.evening]!);
    for (final p in hisn(27)) {
      if (p.$1.contains('أَصْبَح') || p.$1.contains('عَدَدَ خَلْقِهِ') || p.$2 == 100 && p.$1.startsWith('لَا إِلَهَ')) continue;
      expect(ev, contains(p));
    }
  });

  test('glued words in the hisn file are fixed', () {
    final all = Library.hisn.expand((c) => c.items).map((i) => i.text).join();
    expect(all, isNot(contains('بِيمِنْ')));
    expect(all, isNot(contains('أَبُوءُلَكَ')));
  });
}
