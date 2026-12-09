/// Heart rate from the watch: batches are taken once, samples kept in time
/// order, every sample heard while the workout ran reaches the account, and
/// no reading a heart can't give (a sensor's 0) is kept or shown.
library;

import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/gen/workout/v1/group.pb.dart';
import 'package:schlift/gen/workout/v1/wearable.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/heart_rate.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/screens/completed_workout_screen.dart';

import '../support/provider_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderHarness h;
  late String workoutId;
  late int startMs;

  setUp(() async {
    h = await ProviderHarness.boot();
    await h.seedHistory({'squat': (185, 5)});
    await h.start(['squat']);
    workoutId = h.provider.workout!.id;
    startMs = h.provider.workout!.startedAtMs.toInt();
  });

  tearDown(() => h.dispose());

  /// A batch of samples at [offsets] ms after the start, bpm 100 + offset.
  WearSensorBatch batch(String id, List<int> offsets, {String? workout}) =>
      WearSensorBatch(
        batchId: id,
        workoutId: workout ?? workoutId,
        heartRate: [
          for (final o in offsets)
            WorkoutHeartRatePoint(
              sampledAtMs: Int64(startMs + o),
              bpm: 100.0 + o,
            ),
        ],
      );

  List<int> offsets(WorkoutProvider p) => p.wearHeartRateSamples
      .map((s) => s.sampledAtMs.toInt() - startMs)
      .toList();

  Future<List<int>> stored() async => (await h.service.getWorkoutHeartRate(
    workoutId,
  )).map((s) => s.sampledAtMs.toInt() - startMs).toList()..sort();

  test('samples are kept in time order, a late one slotted in', () async {
    h.provider.ingestWearHeartRateBatch(batch('a', [10, 30]));
    h.provider.ingestWearHeartRateBatch(batch('b', [20, 40]));
    expect(offsets(h.provider), [10, 20, 30, 40]);
  });

  test('a batch or a sample heard twice is taken once', () async {
    h.provider.ingestWearHeartRateBatch(batch('a', [10, 20]));
    h.provider.ingestWearHeartRateBatch(batch('a', [10, 20]));
    h.provider.ingestWearHeartRateBatch(batch('b', [20, 30]));
    expect(offsets(h.provider), [10, 20, 30]);
  });

  test('a batch for another workout, or with no id, is not taken', () async {
    h.provider.ingestWearHeartRateBatch(batch('a', [10], workout: 'another'));
    h.provider.ingestWearHeartRateBatch(batch('', [20]));
    expect(h.provider.wearHeartRateSamples, isEmpty);
  });

  test('every sample reaches the account by the end', () async {
    // The end is in whole seconds; one after the start keeps the samples in.
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    // The first batch starts a save; the second lands while it is in
    // flight, the third inside the save throttle. The end writes them all.
    h.provider.ingestWearHeartRateBatch(batch('a', [10]));
    h.provider.ingestWearHeartRateBatch(batch('b', [20]));
    h.provider.ingestWearHeartRateBatch(batch('c', [30]));
    await h.provider.endWorkout(fireEndedCallback: false);
    expect(h.provider.isWorkoutEnded, isTrue);
    expect(await stored(), [10, 20, 30]);
  });

  test('a reload mid-workout restores the samples; resends add none', () async {
    h.provider.ingestWearHeartRateBatch(batch('a', [10, 20]));
    // The save is unawaited and the core runs on another thread: poll.
    for (var i = 0; i < 500 && (await stored()).length < 2; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(await stored(), [10, 20]);

    final reloaded = WorkoutProvider(h.service, h.settings, sandbox: true);
    addTearDown(reloaded.dispose);
    await reloaded.loadActiveWorkout('test');
    expect(offsets(reloaded), [10, 20]);
    // The watch resends what it never heard acked, with one new sample.
    reloaded.ingestWearHeartRateBatch(batch('a', [10, 20, 30]));
    expect(offsets(reloaded), [10, 20, 30]);
  });

  group('readings no heart gives', () {
    WearSensorBatch readings(String id, Map<int, double> bpmAt) =>
        WearSensorBatch(
          batchId: id,
          workoutId: workoutId,
          heartRate: [
            for (final MapEntry(key: o, value: bpm) in bpmAt.entries)
              WorkoutHeartRatePoint(sampledAtMs: Int64(startMs + o), bpm: bpm),
          ],
        );

    test('25 to 250 bpm is a heart\'s', () {
      expect(isPlausibleBpm(0), isFalse);
      expect(isPlausibleBpm(24.9), isFalse);
      expect(isPlausibleBpm(25), isTrue);
      expect(isPlausibleBpm(250), isTrue);
      expect(isPlausibleBpm(250.1), isFalse);
      expect(isPlausibleBpm(double.nan), isFalse);
    });

    test('a watch\'s 0 and nonsense are not taken', () async {
      // An older watch sends the sensor's first reading, 0.
      h.provider.ingestWearHeartRateBatch(
        readings('a', {10: 0, 20: 12, 30: 96, 40: 400, 50: 131}),
      );
      expect(h.provider.wearHeartRateSamples.map((s) => s.bpm), [96, 131]);
      expect(h.provider.latestBeat.value!.bpm, 131);
      // A batch of nothing but a 0: nothing shown, nothing to save.
      h.provider.ingestWearHeartRateBatch(readings('b', {60: 0}));
      expect(h.provider.latestBeat.value!.bpm, 131);

      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await h.provider.endWorkout(fireEndedCallback: false);
      expect(await stored(), [30, 50]);
    });

    test('a 0 an older app stored is not charted or counted', () async {
      // Written straight to the account, as an app before this one did.
      await h.service.appendWorkoutHeartRate(workoutId, [
        WorkoutHeartRatePoint(sampledAtMs: Int64(startMs + 10), bpm: 0),
        WorkoutHeartRatePoint(sampledAtMs: Int64(startMs + 20), bpm: 104),
      ]);
      final reloaded = WorkoutProvider(h.service, h.settings, sandbox: true);
      addTearDown(reloaded.dispose);
      await reloaded.loadActiveWorkout('test');
      expect(reloaded.wearHeartRateSamples.map((s) => s.bpm), [104]);

      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await reloaded.endWorkout(fireEndedCallback: false);
      // The summary's chart, Min and Avg read these.
      final loaded = await loadCompletedWorkout(h.service, workoutId);
      expect(loaded.heartRate.map((s) => s.bpm), [104]);
    });
  });

  test(
    'a workout ended with readings keeps them, and is not asked for',
    () async {
      h.provider.ingestWearHeartRateBatch(batch('a', [10, 30]));
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await h.provider.endWorkout(fireEndedCallback: false);
      expect(
        await h.service.workoutsWithoutHeartRate(),
        isNot(contains(workoutId)),
      );
      final loaded = await loadCompletedWorkout(h.service, workoutId);
      expect(loaded.heartRate.length, 2);
    },
  );

  test('a workout ended without readings is asked for until kept', () async {
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await h.provider.endWorkout(fireEndedCallback: false);
    expect(await h.service.workoutsWithoutHeartRate(), contains(workoutId));
    // Just ended: too soon for the server's "none" to be the last word.
    await h.service.keepHeartRates(none: [workoutId]);
    expect(await h.service.workoutsWithoutHeartRate(), contains(workoutId));
  });

  test('rosters are kept, one the server left out as nobody', () async {
    await h.service.keepSessionRosters(
      ['s1', 's2'],
      [
        SessionRoster(
          sessionId: 's1',
          partners: [User(name: 'Sam')],
        ),
      ],
    );
    final kept = await h.service.keptSessionRosters(['s1', 's2', 's3']);
    expect(kept.map((r) => r.sessionId), ['s1', 's2']);
    expect(kept.first.partners.single.name, 'Sam');
    expect(kept.last.partners, isEmpty);
  });
}
