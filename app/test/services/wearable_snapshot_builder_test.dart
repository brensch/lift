/// The watch's snapshot, built from a real provider on the real core.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/wearable.pb.dart';
import 'package:schlift/logic/exercises.dart' show exerciseName;
import 'package:schlift/providers/multiplayer_provider.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/multiplayer_service.dart';
import 'package:schlift/services/wearable_snapshot_builder.dart';

import '../support/provider_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderHarness h;
  late MultiplayerProvider multiplayer;

  setUp(() async {
    h = await ProviderHarness.boot();
    multiplayer = MultiplayerProvider(
      MultiplayerServiceWrapper(GrpcClient(host: '127.0.0.1', port: 1)),
    );
  });

  tearDown(() {
    multiplayer.dispose();
    h.dispose();
  });

  test('a first-time set: the usual band, "Open phone!" for the weight, '
      'and the usual card once it is started', () async {
    // Never done: its first set is a calibration set with nothing known.
    await h.start(['deadlift']);
    final first = h.provider.doneTargetSet!;
    expect(first.calibration, isTrue);

    final waiting = WearableSnapshotBuilder.build(
      workoutProvider: h.provider,
      multiplayerProvider: multiplayer,
      myUserId: 'me',
    )!.youCard;
    expect(waiting.firstTime, isTrue);
    expect(waiting.firstTimeText, copy.workout.watchFirstTimeStatus);
    expect(waiting.stateLabel, copy.workout.ready);
    expect(waiting.yappingLabel, copy.workout.yapping);
    expect(waiting.weightText, isEmpty);
    expect(waiting.repsText, isEmpty);

    // "Test me" on the phone starts it: the watch finishes it as usual.
    await h.provider.startSet(first.id);
    final lifting = WearableSnapshotBuilder.build(
      workoutProvider: h.provider,
      multiplayerProvider: multiplayer,
      myUserId: 'me',
    )!.youCard;
    expect(lifting.firstTime, isFalse);
    expect(lifting.firstTimeText, isEmpty);
    expect(lifting.stateLabel, copy.workout.lifting);
    expect(lifting.repsText, '${first.targetReps}');
  });

  test('a ramp set done in full: the usual card, and the banner\'s '
      'question as buttons, until answered', () async {
    await h.start(['deadlift']);
    final first = h.provider.doneTargetSet!;
    WearWorkoutSnapshot snapshot() => WearableSnapshotBuilder.build(
      workoutProvider: h.provider,
      multiplayerProvider: multiplayer,
      myUserId: 'me',
    )!;

    await h.provider.startSet(first.id);
    await h.provider.completeSet(
      first.id,
      first.targetReps,
      first.targetWeight,
    );
    final asking = snapshot();
    expect(h.provider.questionSetId, first.id);
    expect(asking.youCard.firstTime, isFalse, reason: 'the watch answers it');
    expect(asking.question.setId, first.id);
    expect(asking.question.answers.map((a) => a.answer), [
      QuickAnswer.QUICK_ANSWER_EASY,
      QuickAnswer.QUICK_ANSWER_PERFECT,
      QuickAnswer.QUICK_ANSWER_HARD,
      QuickAnswer.QUICK_ANSWER_ONE_LESS,
    ]);
    expect(asking.question.answers.last.label, '${first.targetReps}');
    // One lift and its next rung not loaded yet: nothing is next, and the
    // workout reads all done, but the face is the asked set's all the same
    // (its lift, its circles, its reps in the rep circle).
    expect(asking.youCard.exerciseName, isNotEmpty);
    expect(asking.youCard.repsText, '${first.targetReps}');
    expect(asking.circles.map((c) => c.setId), contains(first.id));

    await h.provider.answerQuick(first.id, QuickAnswer.QUICK_ANSWER_EASY);
    expect(snapshot().hasQuestion(), isFalse);
  });

  test('the question about a set just done comes before the next lift\'s '
      'first time', () async {
    // A new lifter's first workout: two lifts never done. The first's ramp
    // set done in full asks how it went, while the set up next is the
    // second lift's first, which waits on the phone.
    await h.start(['deadlift', 'squat']);
    final first = h.provider.doneTargetSet!;
    expect(first.exercise, 'deadlift');
    await h.provider.startSet(first.id);
    await h.provider.completeSet(
      first.id,
      first.targetReps,
      first.targetWeight,
    );
    expect(h.provider.questionSetId, first.id);
    final next = h.provider.doneTargetSet!;
    expect(next.exercise, 'squat');
    expect(h.provider.firstTimeSetIds, contains(next.id));

    final asking = WearableSnapshotBuilder.build(
      workoutProvider: h.provider,
      multiplayerProvider: multiplayer,
      myUserId: 'me',
    )!;
    expect(asking.question.setId, first.id);
    // The face is the asked set's: no "Open phone!" over its answers.
    expect(asking.youCard.firstTime, isFalse);
    expect(asking.youCard.firstTimeText, isEmpty);
    expect(asking.youCard.exerciseName, exerciseName('deadlift'));
    expect(asking.youCard.repsText, '${first.targetReps}');
    expect(asking.circles.map((c) => c.setId), contains(first.id));
    expect(asking.circles.map((c) => c.setId), isNot(contains(next.id)));
    // And nothing on the watch starts the new lift's first set.
    expect(asking.actions.map((a) => a.setId), isNot(contains(next.id)));

    // Answered: the face is the set up next's.
    await h.provider.answerQuick(first.id, QuickAnswer.QUICK_ANSWER_HARD);
    final after = WearableSnapshotBuilder.build(
      workoutProvider: h.provider,
      multiplayerProvider: multiplayer,
      myUserId: 'me',
    )!;
    expect(after.hasQuestion(), isFalse);
    final up = h.provider.doneTargetSet!;
    expect(after.youCard.exerciseName, exerciseName(up.exercise));
    expect(after.youCard.firstTime, h.provider.firstTimeSetIds.contains(up.id));
  });

  test('a missed ramp set or the next set started: the usual card', () async {
    await h.start(['deadlift']);
    final first = h.provider.doneTargetSet!;
    await h.provider.completeSet(
      first.id,
      first.targetReps,
      first.targetWeight,
    );
    // A full rung waits for its answer before the next one loads.
    await h.provider.answerQuick(first.id, QuickAnswer.QUICK_ANSWER_EASY);
    await h.provider.startSet(h.provider.doneTargetSet!.id);
    WearStatusCard card() => WearableSnapshotBuilder.build(
      workoutProvider: h.provider,
      multiplayerProvider: multiplayer,
      myUserId: 'me',
    )!.youCard;
    expect(card().firstTimeText, isEmpty, reason: 'next set started');

    final rung = h.provider.doneTargetSet!;
    await h.provider.completeSet(rung.id, 3, rung.targetWeight);
    expect(card().firstTimeText, isEmpty, reason: 'a miss asks nothing');
  });
}
