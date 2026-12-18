import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/group.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/theme/schlift_spec.dart';
import 'package:schlift/logic/session_state.dart';
import 'package:schlift/widgets/participant_ticker.dart';

void main() {
  const nowMs = 10000000;

  ParticipantStatus resting({required int restUntilMs}) => ParticipantStatus(
    nextUpSet: ProposedSet(id: 's2', targetReps: 5, targetWeight: 135),
    stateSnapshot: WorkoutStateSnapshot(
      state: WorkoutState.WORKOUT_STATE_RESTING,
      restUntilMs: Int64(restUntilMs),
    ),
  );

  test('a partner still resting counts down', () {
    final status = describeParticipantStatus(
      resting(restUntilMs: nowMs + 30000),
      tokens: schliftSpec,
      nowMs: nowMs,
    );
    expect(status.stateLabel, copy.workout.resting);
    expect(status.timerText, '0:30');
  });

  test('rest left runs from the last Done to the rest end', () {
    final done = [CompletedSet(endedAtMs: Int64(nowMs - 30000))];
    expect(restLeftFraction(done, nowMs + 90000, nowMs), closeTo(0.75, 1e-9));
    expect(restLeftFraction(done, nowMs - 1000, nowMs), 0.0);
    expect(restLeftFraction(const [], nowMs + 90000, nowMs), isNull);
  });

  test('a timed set being lifted drains as its seconds run out', () {
    WorkoutStateSnapshot lifting(ProposedSet set) => WorkoutStateSnapshot(
      state: WorkoutState.WORKOUT_STATE_LIFTING,
      liftingStartedAtMs: Int64(nowMs - 15000),
      displaySet: set,
    );
    final plank = lifting(
      ProposedSet(targetReps: 60, measure: Measure.MEASURE_SECONDS),
    );
    expect(timedSetLeftFraction(plank, nowMs), closeTo(0.75, 1e-9));
    expect(timedSetLeftFraction(plank, nowMs + 60000), 0.0);
    // Reps: nothing runs out.
    expect(
      timedSetLeftFraction(lifting(ProposedSet(targetReps: 5)), nowMs),
      isNull,
    );
  });

  test('a partner who has joined but not started is choosing', () {
    final status = describeParticipantStatus(
      ParticipantStatus(),
      tokens: schliftSpec,
      nowMs: nowMs,
    );
    expect(status.stateLabel, copy.workout.choosing);
  });

  test('a partner whose workout has ended is all done', () {
    final status = describeParticipantStatus(
      ParticipantStatus(
        activeWorkout: Workout(endedAtMs: Int64(nowMs - 60000)),
      ),
      tokens: schliftSpec,
      nowMs: nowMs,
    );
    expect(status.stateLabel, copy.workout.allDone);
  });

  test("a partner's rest that ran out since their last change is yapping", () {
    final status = describeParticipantStatus(
      resting(restUntilMs: nowMs - 75000),
      tokens: schliftSpec,
      nowMs: nowMs,
    );
    expect(status.stateLabel, copy.workout.yapping);
    expect(status.timerText, '1:15', reason: 'counting up from the rest end');
  });
}
