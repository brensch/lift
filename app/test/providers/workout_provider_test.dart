/// The provider is a view over the core: every action is one call, and
/// what's on screen is the core's answer. These drive it against the real
/// core (in memory) — the rules themselves are tested in Rust
/// (core/tests/api.rs, the reducer and planner tests).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/gen/workout/v1/wearable.pb.dart' show QuickAnswer;
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/weight_units.dart' show Dumbbells;

import '../support/provider_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderHarness h;

  setUp(() async {
    h = await ProviderHarness.boot();
    await h.seedHistory({'squat': (185, 5), 'lateral_raise': (20, 10)});
  });

  tearDown(() => h.dispose());

  const squat = 'squat';
  const raise = 'lateral_raise';

  test('a start lays out the planned blocks, warmups first', () async {
    await h.start([squat, raise]);
    final p = h.provider;
    expect(p.hasActiveWorkout, isTrue);
    expect(p.exerciseBlocks.map((b) => b.exercise), [squat, raise]);
    // Every rep last time: the same weight, the max nudged up.
    expect(h.working(squat).map((s) => s.targetWeight).toSet(), {185.0});
    final decision = p.logFor(squat)!.decision;
    expect(h.working(squat).map((s) => s.targetReps).toSet(), {decision.reps});
    // Against last time first, then the max's step.
    expect(
      decision.reasons.map((r) => r.kind),
      contains(PlanReasonKind.PLAN_REASON_KIND_MAX_UP),
    );
    expect(h.working(squat).length, decision.sets);
    expect(p.proposedSets.first.warmup, isTrue);
    expect(
      p.stateSnapshot!.state,
      WorkoutState.WORKOUT_STATE_READY,
      reason: 'nothing done yet',
    );
  });

  test('start and done: lifting, then resting, the next set up', () async {
    await h.start([raise]);
    final first = h.working(raise).first;
    await h.provider.startSet(first.id);
    expect(h.provider.stateSnapshot!.state, WorkoutState.WORKOUT_STATE_LIFTING);
    await h.provider.completeSet(first.id, 10, 20);
    expect(h.provider.isSetDone(first.id), isTrue);
    expect(h.provider.stateSnapshot!.state, WorkoutState.WORKOUT_STATE_RESTING);
    expect(h.provider.doneTargetSet!.id, h.working(raise)[1].id);
  });

  test('tapping a done set takes a rep off, then undoes it', () async {
    await h.start([raise]);
    final first = h.working(raise).first;
    await h.provider.completeSet(first.id, 1, 20);
    final done = h.provider.completedSets.single;
    await h.provider.tapDoneSet(done.id);
    expect(h.provider.completedSets.single.actualReps, 0);
    await h.provider.tapDoneSet(done.id);
    expect(h.provider.completedSets, isEmpty);
  });

  test('a reorder shows at once, before the core answers', () async {
    await h.start([squat, raise]);
    final done = h.provider.reorderExercises([raise, squat]);
    expect(h.provider.exerciseBlocks.map((b) => b.exercise), [raise, squat]);
    await done;
    expect(h.provider.exerciseBlocks.map((b) => b.exercise), [raise, squat]);
  });

  test('skipping warmups puts them behind you, kept', () async {
    await h.start([squat]);
    final warmups = h.provider.proposedSets.where((s) => s.warmup).toList();
    expect(warmups, isNotEmpty);
    for (final s in warmups) {
      await h.provider.skipWarmup(s);
    }
    expect(warmups.every(h.provider.isPassedWarmup), isTrue);
    expect(h.provider.doneTargetSet!.warmup, isFalse);
  });

  test(
    'skipping one warmup moves to the next, and sets can be changed',
    () async {
      await h.start([squat]);
      final warmups = h.provider.proposedSets.where((s) => s.warmup).toList();
      expect(warmups.length, greaterThan(1));
      await h.provider.skipWarmup(warmups.first);
      expect(h.provider.isPassedWarmup(warmups.first), isTrue);
      expect(h.provider.isPassedWarmup(warmups[1]), isFalse);
      expect(h.provider.doneTargetSet!.id, warmups[1].id);

      int working() => h.provider.proposedSets
          .where((s) => !s.warmup && !s.calibration && !s.cancelled)
          .length;
      final before = working();
      final weight = h.provider.proposedSets
          .lastWhere((s) => !s.warmup)
          .targetWeight
          .toDouble();
      await h.provider.adjustExerciseWeight(squat, weight, sets: before + 2);
      expect(working(), before + 2);
      await h.provider.adjustExerciseWeight(squat, weight, sets: 1);
      expect(working(), 1);
    },
  );

  test('ending moves the plan on, and home shows it once left', () async {
    await h.start([raise]);
    final started = h.provider.planFor(raise)!.lastPerformedAtMs;
    final maxBefore = h.provider.planFor(raise)!.decision.max;
    final weightBefore = h.working(raise).last.targetWeight;
    for (final set in h.working(raise)) {
      await h.provider.completeSet(set.id, 15, set.targetWeight);
    }
    await h.provider.endWorkout(fireEndedCallback: false);
    expect(h.provider.isWorkoutEnded, isTrue);
    // The summary is up: home moves on when it is left, not under it.
    expect(h.provider.planFor(raise)!.lastPerformedAtMs, started);
    await h.provider.dismissEndedWorkout();
    expect(h.provider.home!.activeWorkoutId, isEmpty);
    final plan = h.provider.planFor(raise)!;
    expect(plan.lastPerformedAtMs, greaterThan(started));
    expect(
      plan.decision.reasons.map((r) => r.kind),
      containsAllInOrder([
        PlanReasonKind.PLAN_REASON_KIND_WEIGHT_UP,
        PlanReasonKind.PLAN_REASON_KIND_MAX_UP,
      ]),
    );
    expect(plan.decision.max, greaterThan(maxBefore), reason: 'every rep hit');
    expect(
      plan.decision.weight,
      weightBefore + 2.5,
      reason: 'past the top: the next dumbbell, 2.5 lb up',
    );
    expect(h.provider.dumbbellsOf(raise), Dumbbells.pair);
    expect(h.provider.dumbbellsOf('goblet_squat'), Dumbbells.one);
    expect(h.provider.dumbbellsOf(squat), Dumbbells.none);
  });

  test('a template workout, even with a lift added, offers nothing', () async {
    await h.provider.saveTemplate(
      WorkoutTemplate(name: 'Legs', exercises: [squat]),
    );
    final template = h.provider.templates.singleWhere((t) => t.name == 'Legs');
    await h.provider.startWorkout(
      template.name,
      templateId: template.id,
      exercises: template.exercises,
    );
    await h.provider.addPrescribedExercises([raise]);
    for (final exercise in [squat, raise]) {
      final set = h.working(exercise).first;
      await h.provider.completeSet(set.id, set.targetReps, set.targetWeight);
    }
    await h.provider.endWorkout(fireEndedCallback: false);
    expect(h.provider.takePendingTemplateOffer(), isNull);
  });

  test('a workout started from no template offers a new one', () async {
    await h.start([squat]);
    final set = h.working(squat).first;
    await h.provider.completeSet(set.id, set.targetReps, set.targetWeight);
    await h.provider.endWorkout(fireEndedCallback: false);
    final offer = h.provider.takePendingTemplateOffer();
    expect(offer, isNotNull);
    expect(offer!.templateId, isEmpty);
    expect(offer.exercises, [squat]);
    expect(h.provider.takePendingTemplateOffer(), isNull, reason: 'taken');
  });

  test('an override is the next plan, and removing it goes back', () async {
    await h.provider.setOverride(exercise: squat, weightLb: 135, reps: 8);
    var plan = h.provider.planFor(squat)!;
    expect(plan.overridden, isTrue);
    expect(plan.decision.weight, 135);
    expect(plan.decision.reps, 8);
    expect(
      plan.decision.reasons.first.kind,
      PlanReasonKind.PLAN_REASON_KIND_USER_SET,
    );
    await h.provider.removeOverride(squat);
    plan = h.provider.planFor(squat)!;
    expect(plan.overridden, isFalse);
    expect(plan.decision.weight, 185);
  });

  test('the session a workout is in is recorded on it', () async {
    await h.start([raise]);
    await h.provider.recordSession('s1');
    expect(h.provider.workout!.sessionId, 's1');
  });

  test('an adjusted weight moves the pending sets', () async {
    await h.start([squat]);
    await h.provider.adjustExerciseWeight(squat, 195, targetReps: 7);
    expect(
      h.working(squat).every((s) => s.targetWeight == 195 && s.targetReps == 7),
      isTrue,
    );
  });

  test('closing the summary keeps the home', () async {
    await h.start([raise]);
    await h.provider.endWorkout(fireEndedCallback: false);
    await h.provider.dismissEndedWorkout();
    expect(h.provider.workout, isNull);
    expect(h.provider.home, isNotNull, reason: 'home has something to show');
  });

  test(
    'a ramp set done in full asks how it went; the answer is sent',
    () async {
      // Never done: a ramp. Squat and the raise have history, so no ramp.
      const deadlift = 'deadlift';
      await h.start([raise, deadlift]);
      final p = h.provider;

      // A working set never asks.
      final working = h.working(raise).first;
      await p.completeSet(working.id, 10, 20);
      expect(p.questionSetId, isEmpty);

      ProposedSet rung() =>
          p.proposedSets.firstWhere((s) => s.calibration && !p.isSetDone(s.id));
      final first = rung();
      await p.completeSet(first.id, first.targetReps, first.targetWeight);
      expect(p.questionSetId, first.id, reason: 'every rep: asked');

      // A change that leaves it open leaves it open.
      await p.reorderExercises([deadlift, raise]);
      expect(p.questionSetId, first.id);

      // Hard: the ramp ends there and the question is gone.
      await p.answerQuick(first.id, QuickAnswer.QUICK_ANSWER_HARD);
      expect(p.questionSetId, isEmpty);
      expect(
        p.completedSets.firstWhere((c) => c.proposedSetId == first.id).repsLeft,
        RepsLeft.REPS_LEFT_ZERO_TO_ONE,
      );
      expect(
        p.proposedSets.where((s) => s.exercise == deadlift && s.calibration),
        hasLength(1),
        reason: 'no rung after it',
      );
      expect(h.working(deadlift), isNotEmpty, reason: 'the working sets');
    },
  );

  test('one less takes a rep off per tap; the circle stays until the '
      'next set starts', () async {
    await h.start(['deadlift']);
    final p = h.provider;
    final first = p.doneTargetSet!;
    await p.completeSet(first.id, first.targetReps, first.targetWeight);
    int reps() => p.completedSets
        .firstWhere((c) => c.proposedSetId == first.id)
        .actualReps;

    await p.answerQuick(first.id, QuickAnswer.QUICK_ANSWER_ONE_LESS);
    expect(reps(), first.targetReps - 1);
    expect(p.questionSetId, isEmpty, reason: 'a miss asks nothing');
    expect(p.askingSetId, first.id, reason: 'its circle stays');
    expect(p.watchAskingSetId, first.id, reason: 'the watch keeps it too');
    final window = p.askingUntil!;
    expect(window.isAfter(DateTime.now()), isTrue, reason: 'counting down');
    expect(p.askingReps, first.targetReps - 1);

    await p.answerQuick(first.id, QuickAnswer.QUICK_ANSWER_ONE_LESS);
    expect(reps(), first.targetReps - 2);
    expect(p.watchAskingSetId, first.id);
    expect(
      p.askingUntil!.isBefore(window),
      isFalse,
      reason: 'each tap starts the window again',
    );
    // Easy and Hard are for the open question only.
    await p.answerQuick(first.id, QuickAnswer.QUICK_ANSWER_EASY);
    expect(reps(), first.targetReps - 2);

    await p.startSet(p.doneTargetSet!.id);
    expect(p.askingSetId, isEmpty, reason: 'the next set started');
    expect(p.watchAskingSetId, isEmpty);
  });

  test('any set done stays in the banner a moment, its reps to tap down; '
      'starting the next set moves on', () async {
    await h.start([raise]);
    final p = h.provider;
    final working = h.working(raise).first;
    await p.completeSet(working.id, 10, 20);
    expect(p.questionSetId, isEmpty, reason: 'nothing to ask');
    expect(p.askingSetId, working.id);
    expect(p.askingUntil, isNotNull);
    await p.answerQuick(working.id, QuickAnswer.QUICK_ANSWER_ONE_LESS);
    expect(p.askingReps, 9);
    expect(
      p.watchAskingSetId,
      isEmpty,
      reason: 'with no question, the watch holds it by itself',
    );
    await p.startSet(p.doneTargetSet!.id);
    expect(p.askingSetId, isEmpty);
  });

  test('easy or hard puts the question away', () async {
    await h.start(['deadlift']);
    final p = h.provider;
    final first = p.doneTargetSet!;
    await p.completeSet(first.id, first.targetReps, first.targetWeight);
    await p.answerQuick(first.id, QuickAnswer.QUICK_ANSWER_EASY);
    expect(p.askingSetId, isEmpty);
  });

  test('a session is recorded once while the first is in flight', () async {
    await h.start([raise]);
    final before = await h.core.pendingCount();
    // The sync stream notifies several times on joining.
    await Future.wait([
      h.provider.recordSession('s1'),
      h.provider.recordSession('s1'),
      h.provider.recordSession('s1'),
    ]);
    expect(h.provider.workout!.sessionId, 's1');
    expect(await h.core.pendingCount() - before, 1);
  });

  test('a missed ramp set never asks', () async {
    await h.start(['deadlift']);
    final first = h.provider.doneTargetSet!;
    expect(first.calibration, isTrue);
    await h.provider.completeSet(
      first.id,
      first.targetReps - 1,
      first.targetWeight,
    );
    expect(h.provider.questionSetId, isEmpty);
  });
}
