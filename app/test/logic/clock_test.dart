import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/logic/clock.dart';

void main() {
  tearDown(Clock.reset);

  test('runs with the system clock until moved', () {
    final before = DateTime.now();
    final now = Clock.now();
    expect(now.isBefore(before), isFalse);
    expect(now.difference(before), lessThan(const Duration(seconds: 1)));
  });

  test('advance runs it on at once, and it keeps running', () {
    final before = Clock.nowMs();
    Clock.advance(const Duration(days: 2));
    final after = Clock.nowMs();
    expect(after - before, greaterThanOrEqualTo(2 * 86400000));
    expect(after - before, lessThan(2 * 86400000 + 1000));
  });

  test('held, it stands still until moved', () async {
    final at = DateTime(2030, 1, 2, 3, 4, 5);
    Clock.hold(at);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(Clock.now(), at);
    Clock.advance(const Duration(seconds: 1));
    expect(Clock.now(), at.add(const Duration(seconds: 1)));
    Clock.reset();
    expect(Clock.now().year, DateTime.now().year);
  });

  test('set puts it at a moment', () {
    final at = DateTime(2030, 1, 2, 3, 4, 5);
    Clock.set(at);
    expect(Clock.now().difference(at).inMilliseconds.abs(), lessThan(1000));
    Clock.reset();
    expect(Clock.now().year, DateTime.now().year);
  });
}
