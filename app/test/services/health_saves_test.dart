/// A finished workout owes Health its write until the write is done: the
/// debt outlives the app closing, a retry writes what the first try would
/// have, and a Health that won't take it isn't asked forever.
library;

import 'dart:async';

import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/gen/workout/v1/wearable.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/exercises.dart' show exerciseShortName;
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/services/health_saves.dart';
import 'package:schlift/services/health_service.dart';
import 'package:schlift/logic/clock.dart';

import '../support/provider_harness.dart';

/// Health as the test has it: answers each write with [answer] and keeps
/// what it was given.
class FakeHealth {
  HealthWriteResult answer;
  final writes = <HealthWorkoutRecord>[];
  FakeHealth(this.answer);

  Future<HealthWriteResult> write(HealthWorkoutRecord record) async {
    writes.add(record);
    return answer;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const user = 'test';
  late ProviderHarness h;
  final opened = <WorkoutProvider>[];

  setUp(() async {
    h = await ProviderHarness.boot();
    await h.seedHistory({'squat': (185, 5)});
  });

  tearDown(() {
    for (final p in opened) {
      p.dispose();
    }
    opened.clear();
    h.dispose();
  });

  /// The app opening on the account, writing to [health], with Health's
  /// body weight [bodyWeightKg]: a provider over the same core and the same
  /// device storage.
  Future<(WorkoutProvider, HealthSaves)> open(
    FakeHealth health, {
    double bodyWeightKg = 0,
  }) async {
    final saves = HealthSaves(h.service, write: health.write);
    final p = WorkoutProvider(
      h.service,
      h.settings,
      sandbox: true,
      healthSaves: saves,
    );
    opened.add(p);
    p.setBodyWeightKg(bodyWeightKg);
    await p.loadActiveWorkout(user);
    await saves.settled;
    return (p, saves);
  }

  /// A squat workout with heart rate at [offsets] ms from its start,
  /// ended; its id and start.
  Future<(String, int)> train(
    WorkoutProvider p,
    HealthSaves saves,
    List<int> offsets, {
    List<String> exercises = const ['squat'],
    double Function(int offset)? bpm,
    bool lift = true,
  }) async {
    await p.startWorkout('Test', exercises: exercises);
    final workout = p.workout!;
    final startMs = workout.startedAtMs.toInt();
    // A squat set lifted: the workout is named after it.
    if (lift) {
      final set = p.proposedSets.firstWhere(
        (s) => s.exercise == 'squat' && !s.warmup,
      );
      await p.startSet(set.id);
      await p.completeSet(set.id, set.targetReps, set.targetWeight);
    }
    p.ingestWearHeartRateBatch(
      WearSensorBatch(
        batchId: 'a',
        workoutId: workout.id,
        heartRate: [
          for (final o in offsets)
            WorkoutHeartRatePoint(
              sampledAtMs: Int64(startMs + o),
              bpm: bpm?.call(o) ?? 100.0 + o % 50,
            ),
        ],
      ),
    );
    // The end is in whole seconds; one after the start keeps the beats in.
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await p.endWorkout(fireEndedCallback: false);
    await saves.settled;
    return (workout.id, startMs);
  }

  test('a write that lands clears the debt', () async {
    final health = FakeHealth(HealthWriteResult.stored);
    final (p, saves) = await open(health);
    final (id, _) = await train(p, saves, [10, 20]);
    expect(health.writes.map((w) => w.workoutId), [id]);
    expect(await HealthSaves.owed(user), isEmpty);
  });

  test('a workout ended somewhere else is written too', () async {
    final health = FakeHealth(HealthWriteResult.stored);
    final (p, saves) = await open(health);
    await p.startWorkout('Test', exercises: const ['squat']);
    final id = p.workout!.id;
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    // Their assistant ends it: the core, not this provider.
    await h.service.endWorkout(id, endedAtMs: Clock.nowMs());
    await p.loadActiveWorkout(user);
    await saves.settled;
    expect(p.workout, isNull);
    expect(health.writes.map((w) => w.workoutId), [id]);
  });

  test(
    'a workout ended elsewhere while the app was closed is written',
    () async {
      final first = FakeHealth(HealthWriteResult.stored);
      final (p, _) = await open(first);
      await p.startWorkout('Test', exercises: const ['squat']);
      final id = p.workout!.id;
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      // The app is closed; their assistant ends it; the app opens again.
      await h.service.endWorkout(id, endedAtMs: Clock.nowMs());
      final second = FakeHealth(HealthWriteResult.stored);
      final (q, saves) = await open(second);
      await saves.settled;
      expect(q.workout, isNull);
      expect(second.writes.map((w) => w.workoutId), [id]);
      expect(await HealthSaves.owed(user), isEmpty);
    },
  );

  test('a workout thrown away somewhere else is owed nothing', () async {
    final health = FakeHealth(HealthWriteResult.stored);
    final (p, saves) = await open(health);
    await p.startWorkout('Test', exercises: const ['squat']);
    await h.service.discardWorkout(p.workout!.id);
    await p.loadActiveWorkout(user);
    await saves.settled;
    expect(health.writes, isEmpty);
    expect(await HealthSaves.owed(user), isEmpty);
  });

  test('a write cut off is owed after a restart, and tried again', () async {
    final first = FakeHealth(HealthWriteResult.failed);
    final (p, saves) = await open(first);
    final (id, _) = await train(p, saves, [10, 20]);
    expect(first.writes, hasLength(1));
    final owed = await HealthSaves.owed(user);
    expect(owed.map((o) => o.workoutId), [id]);
    expect(owed.single.attempts, 1);

    // The app closed; it opens again over the same storage.
    final second = FakeHealth(HealthWriteResult.stored);
    await open(second);
    expect(second.writes.map((w) => w.workoutId), [id]);
    expect(await HealthSaves.owed(user), isEmpty);
  });

  test('a retry writes what the first try would have', () async {
    final first = FakeHealth(HealthWriteResult.failed);
    final (p, saves) = await open(first, bodyWeightKg: 80);
    // A beat before the start and one long after the end: neither is the
    // workout's.
    final (id, startMs) = await train(p, saves, [-5000, 10, 20, 600000]);

    // A new body weight by then counts nothing different.
    final second = FakeHealth(HealthWriteResult.stored);
    await open(second, bodyWeightKg: 120);
    final a = first.writes.single;
    final b = second.writes.single;

    final ended = (await h.service.getWorkout(id)).workout;
    expect(a.startedAtMs, startMs);
    expect(a.endedAtMs, ended.endedAtMs.toInt());
    expect(a.heartRateAtMs, [startMs + 10, startMs + 20]);
    expect(a.heartRateBpm, [110, 120]);
    expect(
      a.activeKcal,
      HealthService.estimateActiveCalories(
        durationMinutes: (a.endedAtMs - a.startedAtMs) / 60000,
        bodyWeightKg: 80,
      ),
    );
    expect(a.title, isNotEmpty);

    expect(b.workoutId, a.workoutId);
    expect(b.startedAtMs, a.startedAtMs);
    expect(b.endedAtMs, a.endedAtMs);
    expect(b.title, a.title);
    expect(b.activeKcal, a.activeKcal);
    expect(b.heartRateAtMs, a.heartRateAtMs);
    expect(b.heartRateBpm, a.heartRateBpm);
  });

  test('the title is the lifts done, not every one planned', () async {
    final health = FakeHealth(HealthWriteResult.stored);
    final (p, saves) = await open(health);
    await train(p, saves, [10], exercises: ['squat', 'deadlift']);
    expect(health.writes.single.title, exerciseShortName('squat'));
  });

  test('a workout ended with nothing lifted keeps its own name', () async {
    final health = FakeHealth(HealthWriteResult.stored);
    final (p, saves) = await open(health);
    await train(p, saves, [10], lift: false);
    expect(health.writes.single.title, 'Test');
  });

  test('no reading a heart can\'t give is written', () async {
    final health = FakeHealth(HealthWriteResult.stored);
    final (p, saves) = await open(health);
    final (id, startMs) = await train(p, saves, [10, 20]);
    // An older app stored a watch's 0 with the workout's beats.
    await h.service.appendWorkoutHeartRate(id, [
      WorkoutHeartRatePoint(sampledAtMs: Int64(startMs + 15), bpm: 0),
    ]);
    expect((await h.service.getWorkoutHeartRate(id)).map((s) => s.bpm), [
      110,
      0,
      120,
    ]);
    final record = (await HealthSaves.recordFor(
      h.service,
      id,
      bodyWeightKg: 0,
    ))!;
    expect(record.heartRateAtMs, [startMs + 10, startMs + 20]);
  });

  test('a workout owed but not yet ended waits, untried', () async {
    final health = FakeHealth(HealthWriteResult.stored);
    final (p, saves) = await open(health);
    await p.startWorkout('Test', exercises: ['squat']);
    final id = p.workout!.id;
    // The app closed between owing it and recording the end.
    await saves.owe(user, id, bodyWeightKg: 80);
    await saves.flush(user);
    expect(health.writes, isEmpty);
    final owed = await HealthSaves.owed(user);
    expect(owed.map((o) => o.workoutId), [id]);
    expect(owed.single.attempts, 0);
    // Ended later, it is written.
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await p.endWorkout(fireEndedCallback: false);
    await saves.settled;
    expect(health.writes.map((w) => w.workoutId), [id]);
    expect(await HealthSaves.owed(user), isEmpty);
  });

  test('a refused write is dropped, not asked again', () async {
    final health = FakeHealth(HealthWriteResult.refused);
    final (p, saves) = await open(health);
    await train(p, saves, [10]);
    expect(await HealthSaves.owed(user), isEmpty);
    await open(health);
    expect(health.writes, hasLength(1));
  });

  test('a write that keeps failing is given up on', () async {
    final health = FakeHealth(HealthWriteResult.failed);
    final (p, saves) = await open(health);
    await train(p, saves, [10]);
    for (var i = 1; i < HealthSaves.maxAttempts; i++) {
      await saves.flush(user);
    }
    expect(health.writes, hasLength(HealthSaves.maxAttempts));
    expect(await HealthSaves.owed(user), isEmpty);
    await saves.flush(user);
    expect(health.writes, hasLength(HealthSaves.maxAttempts));
  });

  test('a write never answered fails, and holds up nothing', () async {
    final asked = <String>[];
    var answers = false;
    final saves = HealthSaves(
      h.service,
      patience: const Duration(milliseconds: 20),
      write: (record) {
        asked.add(record.workoutId);
        return answers
            ? Future.value(HealthWriteResult.stored)
            : Completer<HealthWriteResult>().future;
      },
    );
    final p = WorkoutProvider(
      h.service,
      h.settings,
      sandbox: true,
      healthSaves: saves,
    );
    opened.add(p);
    await p.loadActiveWorkout(user);
    final (id, _) = await train(p, saves, [10]);
    expect(asked, [id]);
    expect((await HealthSaves.owed(user)).single.attempts, 1);

    // The same app, never closed: the next try goes through.
    answers = true;
    await saves.flush(user);
    expect(asked, [id, id]);
    expect(await HealthSaves.owed(user), isEmpty);
  });

  test('only the workout just ended is spoken of', () async {
    final said = <bool>[];
    final health = FakeHealth(HealthWriteResult.failed);
    final saves = HealthSaves(
      h.service,
      write: health.write,
      say: (_, {required ok}) => said.add(ok),
    );
    final p = WorkoutProvider(
      h.service,
      h.settings,
      sandbox: true,
      healthSaves: saves,
    );
    opened.add(p);
    await p.loadActiveWorkout(user);
    await train(p, saves, [10]);
    expect(said, [false]);

    // Written later, as the app opens again: nothing said.
    health.answer = HealthWriteResult.stored;
    await saves.flush(user);
    expect(await HealthSaves.owed(user), isEmpty);
    expect(said, [false]);

    // The next one goes straight in, and says so.
    await train(p, saves, [10]);
    expect(said, [false, true]);
  });

  /// A provider over [saves], open on this account.
  Future<WorkoutProvider> over(HealthSaves saves) async {
    final p = WorkoutProvider(
      h.service,
      h.settings,
      sandbox: true,
      healthSaves: saves,
    );
    opened.add(p);
    await p.loadActiveWorkout(user);
    return p;
  }

  test(
    'someone who said no to Health is not told after each workout',
    () async {
      final said = <bool>[];
      final saves = HealthSaves(
        h.service,
        write: FakeHealth(HealthWriteResult.refused).write,
        say: (_, {required ok}) => said.add(ok),
      );
      await train(await over(saves), saves, [10]);
      expect(said, isEmpty);
    },
  );

  test('the workout just ended goes before those owed from earlier', () async {
    final health = FakeHealth(HealthWriteResult.failed);
    final saves = HealthSaves(h.service, write: health.write);
    final p = await over(saves);
    final (first, _) = await train(p, saves, [10]);
    health.writes.clear();
    final (second, _) = await train(p, saves, [10]);
    // Its start flushes nothing; its end writes it, then the first again.
    expect(health.writes.map((w) => w.workoutId).toList(), [second, first]);
  });

  test("another account open leaves this one's owed", () async {
    final health = FakeHealth(HealthWriteResult.failed);
    final saves = HealthSaves(h.service, write: health.write);
    final (id, _) = await train(await over(saves), saves, [10]);
    health.writes.clear();
    await saves.flush(user, isOpen: () => false);
    expect(health.writes, isEmpty);
    expect((await HealthSaves.owed(user)).map((o) => o.workoutId), [id]);
  });
}
