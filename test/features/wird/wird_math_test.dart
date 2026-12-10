import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/features/wird/domain/wird_math.dart';

void main() {
  test('advance within the book keeps khatmas', () {
    final r = advanceWird(pos: 10, khatmas: 0, pages: 5);
    expect((r.pos, r.khatmas), (15, 0));
  });
  test('advance wraps past last page and adds a khatma', () {
    final r = advanceWird(pos: 603, khatmas: 1, pages: 5);
    expect((r.pos, r.khatmas), (4, 2));
  });
  test('advance with 0 pages is a no-op', () {
    final r = advanceWird(pos: 7, khatmas: 3, pages: 0);
    expect((r.pos, r.khatmas), (7, 3));
  });
  test('going back before page 1 wraps and removes a khatma (not below 0)', () {
    expect(advanceWird(pos: 2, khatmas: 1, pages: -5).khatmas, 0);
    expect(advanceWird(pos: 2, khatmas: 0, pages: -5).khatmas, 0);
    expect(advanceWird(pos: 2, khatmas: 1, pages: -5).pos, 601);
  });
}
