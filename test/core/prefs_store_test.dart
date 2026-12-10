import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:azkar/core/storage/prefs_store.dart';

Future<PrefsStore> make(Map<String, Object> v) async {
  SharedPreferences.setMockInitialValues(v);
  return PrefsStore(await SharedPreferences.getInstance());
}

void main() {
  test('getJson returns null on corrupt json', () async {
    final s = await make({'k': '{bad'});
    expect(s.getJson<List>('k', (d) => d as List), isNull);
  });
  test('getJson returns null when parse throws on wrong shape', () async {
    final s = await make({'k': '{"a":1}'});
    expect(s.getJson<List>('k', (d) => d as List), isNull);
  });
  test('setJson then getJson round-trips', () async {
    final s = await make({});
    await s.setJson('k', {'a': [1, 2]});
    expect(s.getJson<Map>('k', (d) => d as Map), {'a': [1, 2]});
  });
  test('getJson of missing key is null', () async {
    final s = await make({});
    expect(s.getJson<Map>('nope', (d) => d as Map), isNull);
  });
}
