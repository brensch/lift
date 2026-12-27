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
    timers
      ..onRunning = null
      ..onStopped = null
      ..onRanOut = null;
    Clock.reset();
  });

  test('a stopwatch waits to be started, stops, starts and resets', () {
    final w = timers.addStopwatch('a');
    Clock.advance(const Duration(seconds: 5));
    expect(w.running, isFalse);
    expect(secs(w), 0, reason: 'added, it waits at nothing');
    timers.toggle(w);
    Clock.advance(const Duration(seconds: 5));
    expect(secs(w), 5);
    timers.toggle(w);
    Clock.advance(const Duration(seconds: 30));
    expect(secs(w), 5, reason: 'stopped, it holds');
    timers.toggle(w);
    Clock.advance(const Duration(seconds: 2));
    expect(secs(w), 7);
    timers.reset(w);
    expect(
      (w.running, secs(w)),
      (false, 0),
      reason: 'reset: stopped at nothing',
    );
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

  test('a timer runs out once, and starts over', () async {
    final told = <String>[];
    timers
      ..onRunning = ((w, at) => told.add('running'))
      ..onRanOut = ((w) => told.add('over'))
      ..onStopped = ((w) => told.add('stopped'));
    final w = timers.addTimer('a', const Duration(milliseconds: 50));
    timers.toggle(w);
    expect(told, ['running']);
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(told, ['running', 'over']);
    expect(w.running, isFalse);
    expect(w.ranOut(Clock.now()), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(told, ['running', 'over'], reason: 'once');
    timers.toggle(w);
    expect(w.running, isTrue);
    expect(w.at(Clock.now()).inMilliseconds, greaterThan(40));
    timers.toggle(w);
    expect(told, ['running', 'over', 'running', 'stopped']);
  });

  test('one whose timer goes off before the clock is there waits', () async {
    final over = <int>[];
    timers.onRanOut = (w) => over.add(w.id);
    final w = timers.addTimer('a', const Duration(milliseconds: 200));
    timers.toggle(w);
    // The clock a little behind the timer, as a phone's is once corrected.
    Clock.advance(const Duration(milliseconds: -150));
    await Future<void>.delayed(const Duration(milliseconds: 250));
    expect(over, isEmpty);
    expect(w.running, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(over, [w.id]);
    expect(w.running, isFalse);
  });

  test('one that ran out while the app slept is over on waking', () async {
    // Whether it rings then is the alerts' to say (end_alerts_test).
    final over = <int>[];
    timers.onRanOut = (w) => over.add(w.id);
    final w = timers.addTimer('a', const Duration(seconds: 10));
    final long = timers.addTimer('a', const Duration(minutes: 5));
    timers.toggle(w);
    timers.toggle(long);
    // Asleep, no timer runs; then the app is back.
    Clock.advance(const Duration(minutes: 1));
    timers.catchUp();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(w.running, isFalse);
    expect(w.ranOut(Clock.now()), isTrue);
    expect(over, [w.id]);
    expect(long.running, isTrue);
    expect(secs(long), 240);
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

  test('a workout ended takes its timers; a removed one does nothing', () {
    final taken = <int>[];
    timers.onStopped = (w) => taken.add(w.id);
    final w = timers.addTimer('a', const Duration(minutes: 3));
    timers.toggle(w);
    timers.keepOnly('a');
    expect(timers.of('a'), [w], reason: 'still the workout under way');
    timers.keepOnly(null);
    expect(timers.of('a'), isEmpty, reason: 'ended: gone');
    expect(taken, [w.id], reason: 'its notification taken back');
    timers.toggle(w);
    expect(w.running, isFalse, reason: 'gone, it never starts again');
  });
}
