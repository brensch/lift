import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/logic/clock.dart';
import 'package:schlift/logic/workout_timers.dart';

void main() {
  final timers = WorkoutTimers.instance;

  /// [w]'s time to the nearest second: real time ticks between calls.
  int secs(WorkoutTimer w) => (w.at(Clock.now()).inMilliseconds / 1000).round();

  tearDown(() {
    for (final w in [...timers.of('a'), ...timers.of('b')]) {
      timers.remove(w);
    }
    timers.ring = null;
    Clock.reset();
  });

  test('a stopwatch runs from when it is added, stops and starts', () {
    final w = timers.addStopwatch('a');
    Clock.advance(const Duration(seconds: 5));
    expect(w.running, isTrue);
    expect(secs(w), 5);
    timers.toggle(w);
    Clock.advance(const Duration(seconds: 30));
    expect(secs(w), 5, reason: 'stopped, it holds');
    timers.toggle(w);
    Clock.advance(const Duration(seconds: 2));
    expect(secs(w), 7);
  });

  test('a timer waits to be started, then counts down', () {
    final w = timers.addTimer('a', const Duration(seconds: 10));
    expect(w.running, isFalse);
    Clock.advance(const Duration(seconds: 3));
    expect(secs(w), 10);
    timers.toggle(w);
    Clock.advance(const Duration(seconds: 4));
    expect(secs(w), 6);
    Clock.advance(const Duration(seconds: 60));
    expect(w.at(Clock.now()), Duration.zero, reason: 'never under nothing');
  });

  test('a timer rings once when it runs out, and starts over', () async {
    var rang = 0;
    timers.ring = () async => rang++;
    final w = timers.addTimer('a', const Duration(milliseconds: 50));
    timers.toggle(w);
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(rang, 1);
    expect(w.running, isFalse);
    expect(w.ranOut(Clock.now()), isTrue);
    timers.toggle(w);
    expect(w.running, isTrue);
    expect(w.at(Clock.now()).inMilliseconds, greaterThan(40));
  });

  test('a new length starts from the top, stopped', () {
    final w = timers.addTimer('a', const Duration(minutes: 1));
    timers.toggle(w);
    Clock.advance(const Duration(seconds: 20));
    timers.setLength(w, const Duration(seconds: 90));
    expect(w.running, isFalse);
    expect(secs(w), 90);
  });

  test('several at once; another workout\'s are let go', () {
    timers.addStopwatch('a');
    timers.addTimer('a', const Duration(minutes: 1));
    expect(timers.of('a'), hasLength(2));
    timers.addStopwatch('b');
    expect(timers.of('a'), isEmpty);
    expect(timers.of('b'), hasLength(1));
  });
}
