/// A rest that runs out asks the core where the workout is, once: never over
/// and over, whatever the answer says or if there is none.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/clock.dart';
import 'package:schlift/logic/session_state.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/services/workout_service.dart';

import '../support/provider_harness.dart';

/// The core, its reads of a workout counted.
class _Counting extends WorkoutServiceWrapper {
  _Counting(super.source);

  int reads = 0;

  @override
  Future<GetWorkoutResponse> getWorkout(String workoutId) {
    reads++;
    // A bound, so a loop fails the test rather than hanging it.
    if (reads > 50) return Completer<GetWorkoutResponse>().future;
    return super.getWorkout(workoutId);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderHarness h;
  late _Counting service;
  late WorkoutProvider p;

  setUp(() async {
    h = await ProviderHarness.boot();
    await h.seedHistory({'lateral_raise': (20, 10)});
    service = _Counting(FixedCore(h.core));
    p = WorkoutProvider(service, h.settings, sandbox: true);
    await p.startWorkout('Test', exercises: ['lateral_raise']);
  });

  tearDown(() {
    p.dispose();
    h.dispose();
    Clock.reset();
  });

  /// The next set done, its rest to run out in [ms].
  Future<void> rest({required int ms}) async {
    final set = p.doneTargetSet!;
    final doneAt = Clock.nowMs() - set.restSeconds * 1000 + ms;
    await p.startSet(set.id, startedAtMs: doneAt - 30000);
    await p.completeSet(set.id, 10, set.targetWeight, completedAtMs: doneAt);
    expect(p.stateSnapshot!.state, WorkoutState.WORKOUT_STATE_RESTING);
    service.reads = 0;
  }

  WorkoutState shown() => stateAt(p.stateSnapshot, Clock.nowMs());

  test('a rest that runs out is read once, and is over at its end', () async {
    await rest(ms: 300);
    expect(shown(), WorkoutState.WORKOUT_STATE_RESTING);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(shown(), WorkoutState.WORKOUT_STATE_YAPPING);
    expect(p.stateSnapshot!.state, WorkoutState.WORKOUT_STATE_YAPPING);
    expect(service.reads, 1);
  });

  /// Off screen and back: what has run out meanwhile is caught up on.
  void comeBack() => p
    ..didChangeAppLifecycleState(AppLifecycleState.hidden)
    ..didChangeAppLifecycleState(AppLifecycleState.resumed);

  test('an answer that still says resting is not asked for again', () async {
    await rest(ms: 60000);
    // The core's clock behind this one: the rest is over here alone.
    Clock.advance(const Duration(minutes: 2));
    comeBack();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(shown(), WorkoutState.WORKOUT_STATE_YAPPING);
    expect(service.reads, 1);
  });

  test('a clock put back while it is read: read again at the end', () async {
    await rest(ms: 500);
    Clock.advance(const Duration(minutes: 2));
    comeBack();
    Clock.reset();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(shown(), WorkoutState.WORKOUT_STATE_RESTING);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    expect(p.stateSnapshot!.state, WorkoutState.WORKOUT_STATE_YAPPING);
    expect(service.reads, 2);
  });

  test('no answer, the workout thrown away on another phone: asked for '
      'once', () async {
    await rest(ms: 300);
    await h.core.call(
      'DiscardWorkout',
      DiscardWorkoutRequest(workoutId: p.workout!.id),
      DiscardWorkoutResponse.fromBuffer,
    );
    await Future<void>.delayed(const Duration(milliseconds: 700));
    expect(service.reads, 1);
  });
}
