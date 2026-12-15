import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';

import '../support/packed.dart';
import '../support/provider_harness.dart';

/// A change a friend sent, as the server places it in the account.
Map<String, Object> _proposed(
  int seq,
  String id,
  List<Map<String, Object>> ops, {
  String title = 'A change',
}) => {
  'seq': seq,
  'id': id,
  'at_ms': DateTime.now().millisecondsSinceEpoch,
  'ChangeProposed': {
    'ops': ops,
    'title': title,
    'from': 'person:u2',
    'from_name': 'Sam',
    'via': 'Claude',
  },
};

/// Changes sent to the account come from the core, and answering them
/// goes through it: what waits, then what was used.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a change sent is read, used, and then shows as used', () async {
    final h = await ProviderHarness.boot();
    addTearDown(h.dispose);
    await h.core.receive(
      packed([
        _proposed(1, 'c1', [
          {
            'SetByHand': {'exercise': 'squat', 'weight': 225.0, 'reps': 5},
          },
        ]),
        _proposed(2, 'c2', [
          {
            'BodyWeight': {
              'weight_kg': 80.0,
              'measured_at_ms': DateTime.now().millisecondsSinceEpoch,
            },
          },
        ]),
      ]),
    );
    await h.provider.refreshChanges();
    final waiting = h.provider.pendingChanges;
    expect(waiting.map((c) => c.id), ['c1', 'c2']);
    expect(waiting.first.fromName, 'Sam');
    expect(waiting.first.via, 'Claude');
    expect(waiting.first.problem, isEmpty);
    expect(waiting.first.steps.single.kind, 'set_by_hand');
    expect(waiting.first.steps.single.exercise, 'squat');

    expect(await h.provider.answerChanges(waiting, true), isNull);
    expect(h.provider.pendingChanges, isEmpty);
    expect(
      h.provider.changes.map((c) => c.state),
      everyElement(ChangeState.CHANGE_STATE_ACCEPTED),
    );
  });

  test('declined, nothing of it is done', () async {
    final h = await ProviderHarness.boot();
    addTearDown(h.dispose);
    await h.core.receive(
      packed([
        _proposed(1, 'c1', [
          {
            'SetByHand': {'exercise': 'squat', 'weight': 225.0, 'reps': 5},
          },
        ]),
      ]),
    );
    await h.provider.refreshChanges();
    expect(
      await h.provider.answerChanges(h.provider.pendingChanges, false),
      isNull,
    );
    expect(h.provider.changes.single.state, ChangeState.CHANGE_STATE_DECLINED);
  });

  test(
    'a change to the workout under way is offered, and used, on it',
    () async {
      final h = await ProviderHarness.boot();
      addTearDown(h.dispose);
      await h.seedHistory({'squat': (200, 5)});
      await h.start(['squat']);
      final workoutId = h.provider.workout!.id;
      final before = h.working('squat').first.targetWeight;
      await h.core.receive(
        packed([
          _proposed(1, 'w1', [
            {
              'Workout': {
                'workout_id': workoutId,
                'mutations': [
                  {
                    'mutation': {
                      'AdjustExerciseWeight': {
                        'workout_id': workoutId,
                        'exercise': 'squat',
                        'working_weight': before + 20,
                        'target_reps': 5,
                      },
                    },
                  },
                ],
              },
            },
          ]),
        ]),
      );
      await h.provider.refreshChanges();
      final change = h.provider.workoutChange;
      expect(change?.id, 'w1');
      expect(change!.steps.single.exercises, ['squat']);
      expect(change.steps.single.lines.single, contains('→'));

      expect(await h.provider.answerChanges([change], true), isNull);
      expect(h.provider.workoutChange, isNull);
      expect(h.working('squat').first.targetWeight, before + 20);
    },
  );

  test('one that no longer applies says why and is not used', () async {
    final h = await ProviderHarness.boot();
    addTearDown(h.dispose);
    await h.core.receive(
      packed([
        _proposed(1, 'gone', [
          {
            'Discard': {'workout_id': 'nope'},
          },
        ]),
      ]),
    );
    await h.provider.refreshChanges();
    final change = h.provider.pendingChanges.single;
    expect(change.problem, isNotEmpty);
    expect(change.steps.single.kind, 'discard');
    expect(await h.provider.answerChanges([change], true), isNotNull);
    expect(h.provider.pendingChanges, hasLength(1));
    expect(change.atMs, greaterThan(Int64.ZERO));
  });
}
