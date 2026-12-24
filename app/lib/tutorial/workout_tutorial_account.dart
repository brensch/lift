/// The workout tutorial's sandbox: an in-memory account run by the same core
/// as the user's, part way through a workout. Squat with its warmups done and
/// a note under it, bench, deadlift, and curls and kickbacks as a
/// superset, each five by five. Its programme rests longer after a missed
/// set, so missing one there does what the tutorial says it does.
library;

import 'dart:convert';

import 'package:fixnum/fixnum.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/account.pb.dart';
import '../gen/workout/v1/settings.pb.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/clock.dart';
import '../logic/weight_units.dart';
import '../services/local_core.dart';
import '../services/workout_service.dart';

/// Each lift's weight in lb, and in kg for someone who lifts in those: what
/// loads on their plates, not 183.7.
const _lifts = {
  'squat': (lb: 405.0, kg: 180.0),
  'bench_press': (lb: 225.0, kg: 100.0),
  'deadlift': (lb: 450.0, kg: 200.0),
  'dumbbell_curl': (lb: 15.0, kg: 8.0),
  'tricep_kickback': (lb: 15.0, kg: 8.0),
};
const _superset = ['dumbbell_curl', 'tricep_kickback'];
const _sets = 5;
const _reps = 5;

/// A working set's rest, and after a missed one.
const _rest = 180;
const _restAfterMiss = 300;

/// The superset's: a round's, and a lift's own. The planned time counts the
/// lifts as if done one after the other, and the time left counts the rounds;
/// these make the two the same, so only the miss comes between them.
const _restAfterRound = 70;
const _supersetRest = 30;

/// The account, its workout under way with squat's first working set up next.
Future<LocalCore> createWorkoutTutorialAccount(WeightUnit unit) async {
  final core = await LocalCore.memory('workout-tutorial');
  final service = WorkoutServiceWrapper(FixedCore(core));
  double pounds(String lift) => unit == WeightUnit.WEIGHT_UNIT_KG
      ? poundsFromDisplayWeight(_lifts[lift]!.kg, unit)
      : _lifts[lift]!.lb;

  await service.updateSetting(
    UserSetting(weightUnit: WeightUnitConfig(unit: unit)),
  );
  final now = Clock.nowMs();
  await service.importHistory(
    ImportHistory(workouts: [_lastWeek(now - 7 * 86400000, pounds)]),
  );
  final program = await service.setProgram(
    jsonEncode(
      _programme(jsonDecode((await service.getProgram()).programJson), pounds),
    ),
  );
  final wrong = program.problems.where((p) => p.error);
  if (wrong.isNotEmpty) throw StateError('The tutorial programme: $wrong');
  // Begun as long ago as its warmups take, and they are done: the squat's
  // first real set is up, with nothing left to rest.
  final began = now - 270000;
  final workout = await service.startWorkout(
    copy.workoutTutorial.workout,
    templateId: _workoutId,
    startedAtMs: began,
  );
  final warmups = workout.proposedSets.where((s) => s.warmup).toList();
  final each = (now - began) ~/ (warmups.length + 1);
  await service.appendWorkoutMutations([
    WorkoutMutation(
      planSets: PlanSetsRequest(
        workoutId: workout.id,
        sets: [SetPlan(proposedSetId: warmups.last.id, restSeconds: 0)],
      ),
    ),
    for (final (i, set) in warmups.indexed) ...[
      WorkoutMutation(
        startSet: StartSetRequest(
          workoutId: workout.id,
          proposedSetId: set.id,
          startedAtMs: Int64(began + (i + 1) * each - 20000),
        ),
      ),
      WorkoutMutation(
        completeSet: CompleteSetRequest(
          workoutId: workout.id,
          proposedSetId: set.id,
          actualReps: set.targetReps,
          actualWeight: set.targetWeight,
          completedAtMs: Int64(began + (i + 1) * each),
        ),
      ),
    ],
  ]);
  return core;
}

const _workoutId = 'tutorial';

/// The built-in programme with this one workout, its lifts five by five and
/// a longer rest after a miss.
Map<String, dynamic> _programme(
  dynamic builtin,
  double Function(String lift) pounds,
) {
  final document = builtin as Map<String, dynamic>;
  (document['schemes'] as Map<String, dynamic>)['tutorial'] = {
    'steps': [
      {
        'role': 'working',
        'count': 'rest',
        'on_miss': {'rest_seconds': _restAfterMiss},
      },
    ],
  };
  document['workouts'] = [
    {
      'id': _workoutId,
      'name': copy.workoutTutorial.workout,
      'rotation': true,
      'notes': '',
      'exercises': _lifts.keys.toList(),
      'groups': [
        {'exercises': _superset, 'rest_seconds': _restAfterRound},
      ],
      'lifts': {
        for (final lift in _lifts.keys)
          lift: {
            'sets': _sets,
            'reps': _reps,
            'rest_seconds': _superset.contains(lift) ? _supersetRest : _rest,
            'warmups': lift == 'squat',
            'scheme': 'tutorial',
            'progression': {'kind': 'fixed', 'weight_lb': pounds(lift)},
            if (lift == 'squat') 'hint': copy.workoutTutorial.squatNote,
          },
      },
    },
  ];
  return document;
}

/// Last week's: every rep of every lift, so none has its weight to find.
ImportedWorkout _lastWeek(int at, double Function(String lift) pounds) {
  const id = 'last-week';
  final proposed = <ProposedSet>[];
  final completed = <CompletedSet>[];
  var t = at;
  for (final lift in _lifts.keys) {
    for (var i = 0; i < _sets; i++) {
      final setId = '$id-${proposed.length}';
      proposed.add(
        ProposedSet(
          id: setId,
          workoutId: id,
          workoutOrder: proposed.length,
          exercise: lift,
          targetReps: _reps,
          targetWeight: pounds(lift),
          restSeconds: _rest,
        ),
      );
      t += (_rest + 40) * 1000;
      completed.add(
        CompletedSet(
          id: '$setId-done',
          workoutId: id,
          proposedSetId: setId,
          actualReps: _reps,
          actualWeight: pounds(lift),
          endedAtMs: Int64(t),
          restUntilMs: Int64(t + _rest * 1000),
        ),
      );
    }
  }
  return ImportedWorkout(
    workout: Workout(
      id: id,
      name: copy.workoutTutorial.workout,
      startedAtMs: Int64(at),
      endedAtMs: Int64(t + 60000),
    ),
    proposedSets: proposed,
    completedSets: completed,
  );
}
