/// What the watch sends the phone (intents, heart-rate batches) and what the
/// phone sends back (a snapshot after every intent, the end command once).
/// Signing out, or the workout going away unfinished (discarded here or
/// elsewhere), ends the workout on the watch: the last thing the watch hears
/// for it is an ended snapshot (ALL_DONE, no End action), then the end command.
library;

import 'dart:async';

import 'package:fixnum/fixnum.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:protobuf/protobuf.dart';
import 'package:schlift/gen/workout/v1/settings.pb.dart';
import 'package:schlift/gen/workout/v1/wearable.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/clock.dart';
import 'package:schlift/providers/multiplayer_provider.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/multiplayer_service.dart';
import 'package:schlift/services/wearable_bridge_service.dart';
import 'package:schlift/services/wearable_snapshot_builder.dart';
import 'package:schlift/services/wearable_sync_coordinator.dart';

import '../support/provider_harness.dart';

/// Records what the phone sends the watch, and plays what the watch sends.
class _FakeBridge extends NoopWearableBridgeService {
  final snapshots = <WearWorkoutSnapshot>[];
  final ended = <String>[];
  final intents = StreamController<WearIntent>.broadcast();
  final sensors = StreamController<WearSensorBatch>.broadcast();

  @override
  Stream<WearIntent> get intentStream => intents.stream;

  @override
  Stream<WearSensorBatch> get sensorBatchStream => sensors.stream;

  @override
  Future<void> publishSnapshot(WearWorkoutSnapshot snapshot) async =>
      snapshots.add(snapshot);

  @override
  Future<void> endWatchWorkout(String workoutId) async => ended.add(workoutId);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderHarness h;
  late _FakeBridge bridge;
  late WearableSyncCoordinator coordinator;

  WearableSyncCoordinator coordinate(WorkoutProvider provider, _FakeBridge b) =>
      WearableSyncCoordinator(
        workoutProvider: provider,
        multiplayerProvider: MultiplayerProvider(
          MultiplayerServiceWrapper(GrpcClient(host: '127.0.0.1', port: 1)),
        ),
        settingsProvider: h.settings,
        bridgeService: b,
        myUserId: () => 'me',
        myEmoji: () => '',
      );

  setUp(() async {
    h = await ProviderHarness.boot();
    await h.seedHistory({'squat': (185, 5)});
    bridge = _FakeBridge();
    coordinator = coordinate(h.provider, bridge);
    await coordinator.init();
  });

  tearDown(() async {
    await coordinator.dispose();
    h.dispose();
  });

  Future<void> until(bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(done(), isTrue);
  }

  bool endsTheWatch(WearWorkoutSnapshot s) =>
      s.state == WorkoutState.WORKOUT_STATE_ALL_DONE &&
      !s.actions.any(
        (a) => a.type == WearActionType.WEAR_ACTION_TYPE_END_WORKOUT,
      );

  test('signing out mid-workout ends it on the watch', () async {
    await h.start(['squat']);
    final workoutId = h.provider.workout!.id;
    expect(bridge.snapshots.last.workoutId, workoutId);
    expect(endsTheWatch(bridge.snapshots.last), isFalse);

    // As main.dart does: the coordinator first, then the account is cleared.
    unawaited(coordinator.signOut());
    h.provider.clear();
    await pumpEventQueue();

    expect(bridge.snapshots.last.workoutId, workoutId);
    expect(endsTheWatch(bridge.snapshots.last), isTrue);
    expect(bridge.ended, [workoutId]);
  });

  test('discarding a workout ends it on the watch, once', () async {
    await h.start(['squat']);
    final workoutId = h.provider.workout!.id;
    final before = bridge.snapshots.length;

    expect(await h.provider.discardWorkout(), isTrue);
    await pumpEventQueue();

    final sent = bridge.snapshots.sublist(before);
    expect(sent, hasLength(1));
    expect(sent.single.workoutId, workoutId);
    expect(endsTheWatch(sent.single), isTrue);
    expect(bridge.ended, [workoutId]);
  });

  test('a finished workout left behind is not ended twice', () async {
    await h.start(['squat']);
    final workoutId = h.provider.workout!.id;
    await h.provider.endWorkout();
    await pumpEventQueue();
    expect(bridge.ended, [workoutId]);
    final before = bridge.snapshots.length;

    await h.provider.dismissEndedWorkout();
    await pumpEventQueue();

    expect(bridge.snapshots.length, before);
    expect(bridge.ended, [workoutId]);
  });

  test('signing out with no workout sends the watch nothing', () async {
    final before = bridge.snapshots.length;
    await coordinator.signOut();
    expect(bridge.snapshots.length, before);
    expect(bridge.ended, isEmpty);
  });

  // What the watch shows the moment a set is tapped, before the phone
  // answers, is what the phone then says.
  test('a tap leads to what the phone said it would', () async {
    await h.start(['squat']);
    await pumpEventQueue();
    final foretold = <WorkoutState>[];
    for (var i = 0; i < 4; i++) {
      final seen = bridge.snapshots.last;
      final set = seen.circles.firstWhere(
        (c) => c.setId == seen.afterTap.setId,
      );
      final tappedMs = Clock.nowMs();
      bridge.intents.add(
        WearIntent(
          intentId: 'tap$i',
          tapSet: TapSetIntent(
            workoutId: seen.workoutId,
            setId: set.setId,
            atMs: Int64(tappedMs),
            seenState: set.state,
            seenText: set.text,
          ),
        ),
      );
      await until(() => bridge.snapshots.last.lastIntentId == 'tap$i');
      final after = bridge.snapshots.last;
      final told = seen.afterTap;
      foretold.add(told.state);
      expect(after.state, told.state);
      final circle = after.circles.firstWhere((c) => c.setId == set.setId);
      expect(circle.state, told.circleState);
      expect(circle.text, told.circleText);
      if (told.state == WorkoutState.WORKOUT_STATE_RESTING) {
        expect(after.restUntilMs, Int64(tappedMs) + told.restMs);
        // What follows is there at once: the watch holds the set just done
        // for its own moment, and goes on without another word.
        expect(
          after.circles.where(
            (c) => c.state == WearCircleState.WEAR_CIRCLE_STATE_NEXT,
          ),
          hasLength(1),
        );
        // The bar moves on from the set just done: the next can be started.
        await h.provider.startSet(after.actions.single.setId);
        await h.provider.completeSet(after.actions.single.setId, 5, 100);
        await pumpEventQueue();
      }
    }
    expect(foretold, [
      WorkoutState.WORKOUT_STATE_LIFTING,
      WorkoutState.WORKOUT_STATE_RESTING,
      WorkoutState.WORKOUT_STATE_LIFTING,
      WorkoutState.WORKOUT_STATE_RESTING,
    ]);
  });

  test('a tap on a set that has moved on since is left alone', () async {
    await h.start(['squat']);
    await pumpEventQueue();
    final id = bridge.snapshots.last.afterTap.setId;
    await h.provider.startSet(id);
    await pumpEventQueue();
    final lifting = bridge.snapshots.last.circles.firstWhere(
      (c) => c.setId == id,
    );
    expect(lifting.state, WearCircleState.WEAR_CIRCLE_STATE_LIFTING);
    // Done on the phone; the watch, not told yet, taps the one being lifted.
    final set = h.provider.proposedSetById(id)!;
    await h.provider.completeSet(id, set.targetReps, set.targetWeight);
    TapSetIntent tap(WearCircleState state, String text) => TapSetIntent(
      workoutId: h.provider.workout!.id,
      setId: id,
      seenState: state,
      seenText: text,
    );
    int reps() => h.provider.completedSets.single.actualReps;

    bridge.intents.add(
      WearIntent(intentId: 'late', tapSet: tap(lifting.state, lifting.text)),
    );
    await until(() => bridge.snapshots.last.lastIntentId == 'late');
    expect(reps(), set.targetReps, reason: 'no rep off a set just done');

    // Seen as it is, the same tap takes one off, as on the phone.
    bridge.intents.add(
      WearIntent(
        intentId: 'seen',
        tapSet: tap(
          WearCircleState.WEAR_CIRCLE_STATE_FULL,
          '${set.targetReps}',
        ),
      ),
    );
    await until(() => bridge.snapshots.last.lastIntentId == 'seen');
    expect(reps(), set.targetReps - 1);
  });

  // The phone records an end, then dies before it tells the watch: opened
  // again it has no workout, and the watch, which asks only when it has
  // nothing, would go on with one that's over (its sensor on, its heart
  // rate acked). The phone says what the account has under way.
  group('a watch left in a workout that is over', () {
    late WorkoutProvider reopened;
    late _FakeBridge watch;
    late WearableSyncCoordinator again;

    setUp(() async {
      reopened = WorkoutProvider(h.service, h.settings, sandbox: true);
      watch = _FakeBridge();
      again = coordinate(reopened, watch);
      await again.init();
    });

    tearDown(() async {
      await again.dispose();
      reopened.dispose();
    });

    WearSensorBatch beat(String workoutId, String id) => WearSensorBatch(
      batchId: id,
      workoutId: workoutId,
      heartRate: [WorkoutHeartRatePoint(sampledAtMs: Int64(1), bpm: 120)],
    );

    test('opened with no workout: the watch is told there is none', () async {
      expect(watch.snapshots, isEmpty, reason: 'the account not read yet');
      await reopened.loadActiveWorkout('test');
      await pumpEventQueue();
      expect(watch.snapshots, hasLength(1));
      final none = watch.snapshots.single;
      expect(none.workoutId, WearableSyncCoordinator.noWorkoutId);
      expect(none.wireVersion, WearableSnapshotBuilder.wireVersion);
      expect(endsTheWatch(none), isTrue);
      expect(watch.ended, isEmpty, reason: 'no workout of its own to end');
    });

    test('heard on a workout that is over: told it ended, once', () async {
      // Its heart rate arrives as the app opens, before the account is read.
      watch.sensors.add(beat('over', 'b1'));
      await pumpEventQueue();
      await reopened.loadActiveWorkout('test');
      await pumpEventQueue();
      expect(watch.snapshots.last.workoutId, 'over');
      expect(endsTheWatch(watch.snapshots.last), isTrue);
      expect(watch.ended, ['over']);
      expect(reopened.wearHeartRateSamples, isEmpty);

      final before = watch.snapshots.length;
      watch.sensors.add(beat('over', 'b2'));
      await pumpEventQueue();
      expect(watch.snapshots.length, before);
      expect(watch.ended, ['over']);
    });

    test('heard on another workout than this one\'s: sent this one', () async {
      await h.start(['squat']);
      await reopened.loadActiveWorkout('test');
      await pumpEventQueue();
      final before = watch.snapshots.length;
      watch.sensors.add(beat('another', 'b1'));
      await pumpEventQueue();
      expect(watch.snapshots.length, before + 1);
      expect(watch.snapshots.last.workoutId, reopened.workout!.id);
      expect(endsTheWatch(watch.snapshots.last), isFalse);
      expect(watch.ended, isEmpty);
    });

    test('brought back to the front: told again', () async {
      await reopened.loadActiveWorkout('test');
      await pumpEventQueue();
      final before = watch.snapshots.length;
      final binding = TestWidgetsFlutterBinding.instance;
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await pumpEventQueue();
      expect(watch.snapshots.length, before + 1);
      expect(
        watch.snapshots.last.workoutId,
        WearableSyncCoordinator.noWorkoutId,
      );
      expect(endsTheWatch(watch.snapshots.last), isTrue);
    });

    test('a workout ended here: what is said after is that it ended', () async {
      await h.start(['squat']);
      await reopened.loadActiveWorkout('test');
      final workoutId = reopened.workout!.id;
      await reopened.endWorkout(fireEndedCallback: false);
      await reopened.dismissEndedWorkout();
      await pumpEventQueue();
      final before = watch.snapshots.length;
      expect(endsTheWatch(watch.snapshots.last), isTrue);

      // Asked again on opening: the ended workout, so an Apple Watch keeps
      // it locked as ended, rather than no workout.
      final binding = TestWidgetsFlutterBinding.instance;
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await pumpEventQueue();
      expect(watch.snapshots.length, before + 1);
      expect(watch.snapshots.last.workoutId, workoutId);
      expect(endsTheWatch(watch.snapshots.last), isTrue);
    });
  });

  test('a unit switched mid-workout reaches the watch', () async {
    await h.start(['squat']);
    expect(bridge.snapshots.last.youCard.unitText, 'lb');
    final before = bridge.snapshots.length;
    h.settings.applyWeightUnitLocally(WeightUnit.WEIGHT_UNIT_KG);
    await pumpEventQueue();
    expect(bridge.snapshots.length, greaterThan(before));
    expect(bridge.snapshots.last.youCard.unitText, 'kg');
  });

  // The phone and the watch update apart, so either may be the older. Before
  // 1.0 the snapshot's times were seconds at 4, 6, 15 and 16; 1.0 put
  // milliseconds at those numbers, and each side read the other's 1000
  // times off. A snapshot says its version, and its times are at numbers no
  // older watch reads: an older one shows no time rather than a wrong one.
  group('versions apart', () {
    test('every snapshot says its version, the one that ends it too', () async {
      await h.start(['squat']);
      unawaited(coordinator.signOut());
      h.provider.clear();
      await pumpEventQueue();
      expect(endsTheWatch(bridge.snapshots.last), isTrue);
      for (final s in bridge.snapshots) {
        expect(s.wireVersion, WearableSnapshotBuilder.wireVersion);
      }
    });

    test('the times are ms, at numbers no older watch reads', () async {
      await h.start(['squat']);
      final set = h.working('squat').first;
      await h.provider.startSet(set.id);
      await h.provider.completeSet(set.id, set.targetReps, set.targetWeight);
      await pumpEventQueue();
      final sent = bridge.snapshots.last;
      expect(sent.state, WorkoutState.WORKOUT_STATE_RESTING);

      final fields =
          (UnknownFieldSet()..mergeFromCodedBufferReader(
                CodedBufferReader(sent.writeToBuffer()),
              ))
              .asMap();
      for (final old in [4, 6, 15, 16]) {
        expect(fields.containsKey(old), isFalse, reason: 'field $old');
      }
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final (number, name) in [
        (25, 'workout_started_at_ms'),
        (26, 'rest_until_ms'),
        (28, 'last_set_ended_at_ms'),
      ]) {
        final ms = fields[number]!.varints.single.toInt();
        expect(
          (ms - now).abs(),
          lessThan(const Duration(hours: 1).inMilliseconds),
          reason: '$name is a moment in ms',
        );
      }
    });
  });

  group('watch intents', () {
    var n = 0;
    String nextId() => 'intent-${n++}';

    /// Waits until [cond] holds: the core answers on another thread.
    Future<void> until(bool Function() cond) async {
      for (var i = 0; i < 500 && !cond(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(cond(), isTrue, reason: 'timed out');
    }

    /// Sends [intent] and waits for the snapshot that acks it.
    Future<void> send(WearIntent intent, [_FakeBridge? to]) async {
      final b = to ?? bridge;
      final before = b.snapshots.length;
      b.intents.add(intent);
      await until(() => b.snapshots.length > before);
    }

    WearIntent complete(String setId, {String? workoutId, String? id}) =>
        WearIntent(
          intentId: id ?? nextId(),
          completeSet: CompleteSetIntent(
            workoutId: workoutId ?? h.provider.workout!.id,
            setId: setId,
            reps: 5,
            actualWeight: 185,
          ),
        );

    WearIntent tap(String setId) => WearIntent(
      intentId: nextId(),
      tapSet: TapSetIntent(workoutId: h.provider.workout!.id, setId: setId),
    );

    setUp(() => h.start(['squat']));

    String firstSet() => h.working('squat').first.id;

    test('a watch that buzzes the set is taken at its word for 45 s', () async {
      addTearDown(Clock.reset);
      final setId = firstSet();
      await h.provider.startSet(setId);
      Future<void> says(int startedAtMs) async {
        bridge.intents.add(
          WearIntent(
            intentId: nextId(),
            cueing: CueingIntent(
              workoutId: h.provider.workout!.id,
              setId: setId,
              startedAtMs: Int64(startedAtMs),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }

      final start = h.provider.workout!.liftingStartedAtMs.toInt();
      expect(h.provider.watchCues, isFalse);
      // Another start of it isn't this one.
      await says(start - 5000);
      expect(h.provider.watchCues, isFalse);
      final sent = bridge.snapshots.length;
      await says(start);
      expect(h.provider.watchCues, isTrue);
      expect(bridge.snapshots, hasLength(sent), reason: 'no answer');
      Clock.advance(const Duration(seconds: 40));
      await says(start);
      Clock.advance(const Duration(seconds: 40));
      expect(h.provider.watchCues, isTrue, reason: 'said again since');
      Clock.advance(const Duration(seconds: 6));
      expect(h.provider.watchCues, isFalse, reason: 'out of reach');
    });

    test(
      'a start from a watch before 1.0, its tap in seconds, is now',
      () async {
        final setId = firstSet();
        final before = DateTime.now().millisecondsSinceEpoch;
        // As a watch before 1.0 sends it: started_at, unix seconds, at 3.
        final start = StartSetIntent(
          workoutId: h.provider.workout!.id,
          setId: setId,
        )..unknownFields.mergeVarintField(3, Int64(before ~/ 1000 - 5));
        await send(
          WearIntent.fromBuffer(
            WearIntent(intentId: nextId(), startSet: start).writeToBuffer(),
          ),
        );
        expect(h.provider.workout!.liftingSetId, setId);
        expect(
          h.provider.stateSnapshot!.liftingStartedAtMs.toInt(),
          greaterThanOrEqualTo(before),
        );
      },
    );

    test('a complete from the watch completes the set and is acked', () async {
      final setId = firstSet();
      await send(complete(setId));
      expect(h.provider.isSetDone(setId), isTrue);
      expect(bridge.snapshots.last.workoutId, h.provider.workout!.id);
    });

    test('the same intent twice is acted on once', () async {
      final setId = firstSet();
      final intent = tap(setId);
      await send(intent);
      expect(h.provider.workout!.liftingSetId, setId);
      // A second start-tap would complete the set; a repeat does nothing
      // (and is not acked: the no-op after it shows it was handled).
      bridge.intents.add(tap(setId)..intentId = intent.intentId);
      await send(tap('no-such-set'));
      expect(h.provider.isSetDone(setId), isFalse);
    });

    test(
      'an intent for another workout changes nothing but is acked',
      () async {
        final setId = firstSet();
        await send(complete(setId, workoutId: 'another'));
        expect(h.provider.isSetDone(setId), isFalse);
      },
    );

    test('an intent with no id is dropped without an ack', () async {
      final setId = firstSet();
      final before = bridge.snapshots.length;
      bridge.intents.add(complete(setId, id: ''));
      // A no-op intent after it: its ack shows the first was handled.
      await send(tap('no-such-set'));
      expect(h.provider.isSetDone(setId), isFalse);
      expect(bridge.snapshots.length, before + 1);
    });

    test('the ack is sent even when nothing changed', () async {
      await send(tap('no-such-set'));
      final last = bridge.snapshots.last;
      await send(tap('no-such-set'));
      expect(bridge.snapshots.last.state, last.state);
    });

    test('a tap cycles start, done, then one rep off', () async {
      final set = h.working('squat').first;
      await send(tap(set.id));
      expect(h.provider.workout!.liftingSetId, set.id);
      await send(tap(set.id));
      expect(h.provider.isSetDone(set.id), isTrue);
      await send(tap(set.id));
      final done = h.provider.completedSets.firstWhere(
        (c) => c.proposedSetId == set.id,
      );
      expect(done.actualReps, set.targetReps - 1);
    });

    // An Apple Watch keeps a tap until it can reach the phone, then sends
    // all it kept at once.
    test('taps kept by the watch are done in order, at their times', () async {
      final set = h.working('squat').first;
      final began = h.provider.workout!.startedAtMs.toInt();
      WearIntent at(int ms) => WearIntent(
        intentId: nextId(),
        tapSet: TapSetIntent(
          workoutId: h.provider.workout!.id,
          setId: set.id,
          atMs: Int64(ms),
        ),
      );
      addTearDown(Clock.reset);
      Clock.advance(const Duration(minutes: 20));
      bridge.intents
        ..add(at(began + 60000))
        ..add(at(began + 95000));
      await until(() => h.provider.isSetDone(set.id));
      final done = h.provider.completedSets.singleWhere(
        (c) => c.proposedSetId == set.id,
      );
      expect(done.startedAtMs.toInt(), began + 60000);
      expect(done.endedAtMs.toInt(), began + 95000);
      expect(done.actualReps, set.targetReps);
    });

    test('an end kept by the watch ends the workout when tapped', () async {
      final setId = firstSet();
      await send(complete(setId));
      final ended = h.provider.completedSets.single.endedAtMs.toInt();
      addTearDown(Clock.reset);
      Clock.advance(const Duration(hours: 2));
      await send(
        WearIntent(
          intentId: nextId(),
          endWorkout: EndWorkoutIntent(
            workoutId: h.provider.workout!.id,
            endedAtMs: Int64(ended + 30000),
          ),
        ),
      );
      await until(() => h.provider.isWorkoutEnded);
      expect(h.provider.workout!.endedAtMs.toInt(), ended + 30000);
    });

    test(
      'an end from the watch ends the workout; the watch is told once',
      () async {
        final workoutId = h.provider.workout!.id;
        await send(
          WearIntent(
            intentId: nextId(),
            endWorkout: EndWorkoutIntent(workoutId: workoutId),
          ),
        );
        await until(() => h.provider.isWorkoutEnded);
        // The end notifies listeners several times; the command goes once.
        await pumpEventQueue();
        expect(bridge.ended, [workoutId]);
      },
    );

    test(
      'End tapped twice ends it once, and the late tap is answered',
      () async {
        final workoutId = h.provider.workout!.id;
        var summaries = 0;
        h.provider.onWorkoutEnded = (_) async => summaries++;
        WearIntent end(String id) => WearIntent(
          intentId: id,
          endWorkout: EndWorkoutIntent(workoutId: workoutId),
        );
        bridge.intents
          ..add(end('one'))
          ..add(end('two'));
        await until(() => bridge.snapshots.last.lastIntentId == 'two');
        expect(endsTheWatch(bridge.snapshots.last), isTrue);
        expect(summaries, 1);
      },
    );

    test('a tap for a workout already gone is answered: it is over', () async {
      final set = firstSet();
      final late = complete(set);
      await h.provider.discardWorkout();
      await pumpEventQueue();
      bridge.intents.add(late);
      await until(() => bridge.snapshots.last.lastIntentId == late.intentId);
      expect(endsTheWatch(bridge.snapshots.last), isTrue);
    });

    test('heart rate that comes after the end joins its workout', () async {
      final workout = h.provider.workout!;
      final startMs = workout.startedAtMs.toInt();
      WearSensorBatch beat(String id, int atMs, [String? workoutId]) =>
          WearSensorBatch(
            batchId: id,
            workoutId: workoutId ?? workout.id,
            heartRate: [
              WorkoutHeartRatePoint(sampledAtMs: Int64(atMs), bpm: 120),
            ],
          );
      bridge.sensors.add(beat('live', startMs + 1));
      await until(() => h.provider.wearHeartRateSamples.isNotEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await h.provider.endWorkout(fireEndedCallback: false);
      await pumpEventQueue();
      final before = bridge.snapshots.length;

      // What the watch still held, and one for a workout nobody has.
      bridge.sensors.add(beat('late-1', startMs + 2));
      bridge.sensors.add(beat('late-2', startMs + 3));
      bridge.sensors.add(beat('gone', startMs + 3, 'thrown-away'));
      await pumpEventQueue();
      expect(
        bridge.snapshots.where((s) => s.workoutId == workout.id).length,
        lessThanOrEqualTo(before),
        reason: 'told a moment ago',
      );
      await Future<void>.delayed(
        WearableSyncCoordinator.lateHeartRateWait +
            const Duration(milliseconds: 300),
      );
      final kept = await h.service.getWorkoutHeartRate(workout.id);
      expect(kept.map((s) => s.sampledAtMs.toInt()), [
        startMs + 1,
        startMs + 2,
        startMs + 3,
      ]);
    });

    test('a heart-rate batch for another workout is not taken', () async {
      bridge.sensors.add(
        WearSensorBatch(
          batchId: 'b',
          workoutId: 'another',
          heartRate: [WorkoutHeartRatePoint(sampledAtMs: Int64(1), bpm: 120)],
        ),
      );
      await pumpEventQueue();
      expect(h.provider.wearHeartRateSamples, isEmpty);
    });

    group('arriving before the workout loads (a cold start)', () {
      late WorkoutProvider cold;
      late _FakeBridge coldBridge;
      late WearableSyncCoordinator coldCoordinator;

      setUp(() async {
        cold = WorkoutProvider(h.service, h.settings, sandbox: true);
        coldBridge = _FakeBridge();
        coldCoordinator = coordinate(cold, coldBridge);
        await coldCoordinator.init();
      });

      tearDown(() async {
        await coldCoordinator.dispose();
        cold.dispose();
      });

      test('queued intents are replayed in order once it loads', () async {
        final setId = firstSet();
        final workoutId = h.provider.workout!.id;
        coldBridge.intents.add(
          WearIntent(
            intentId: nextId(),
            startSet: StartSetIntent(workoutId: workoutId, setId: setId),
          ),
        );
        coldBridge.intents.add(complete(setId));
        await pumpEventQueue();
        expect(coldBridge.snapshots, isEmpty);

        await cold.loadActiveWorkout('test');
        await until(() => cold.isSetDone(setId));
        // The start ran first: the done set is no longer the one lifting.
        expect(cold.workout!.liftingSetId, isEmpty);
      });

      test('heart rate heard before is taken once it loads', () async {
        final workout = h.provider.workout!;
        final at = workout.startedAtMs.toInt() + 500;
        coldBridge.sensors.add(
          WearSensorBatch(
            batchId: 'early',
            workoutId: workout.id,
            heartRate: [
              WorkoutHeartRatePoint(sampledAtMs: Int64(at), bpm: 120),
            ],
          ),
        );
        await pumpEventQueue();

        await cold.loadActiveWorkout('test');
        expect(cold.wearHeartRateSamples.map((s) => s.sampledAtMs.toInt()), [
          at,
        ]);
      });
    });
  });

  test('a watch tap that can\'t be right is taken as now', () {
    const now = 1796287149984;
    const since = now - 3600000;
    int? at(int ms) =>
        WearableSyncCoordinator.tapMs(Int64(ms), sinceMs: since, nowMs: now);
    expect(at(now - 300), now - 300, reason: 'a tap a moment ago');
    expect(at(now - 118458), now - 118458, reason: 'one kept by the watch');
    expect(at(0), isNull, reason: 'unset');
    expect(at(since - 1), isNull, reason: 'before what it is about');
    expect(at(now + 60000), isNull, reason: 'ahead of the phone');
  });
}
