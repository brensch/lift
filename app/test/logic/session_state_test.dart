import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/gen/workout/v1/group.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/session_state.dart';

/// Who lifts next in a group: the phone's bar and the watch both mark them.
void main() {
  const now = 10000000;
  const resting = WorkoutState.WORKOUT_STATE_RESTING;
  const lifting = WorkoutState.WORKOUT_STATE_LIFTING;
  final mySet = ProposedSet(id: 'mine');

  ParticipantStatus partner(
    String id, {
    WorkoutState state = resting,
    int restUntilMs = 0,
    bool hasNext = true,
    bool ended = false,
    String name = '',
  }) => ParticipantStatus(
    user: User(id: id, name: name),
    activeWorkout: Workout(endedAtMs: Int64(ended ? now - 60000 : 0)),
    nextUpSet: hasNext ? ProposedSet(id: '$id-next') : null,
    stateSnapshot: WorkoutStateSnapshot(
      state: state,
      restUntilMs: Int64(restUntilMs),
    ),
  );

  String? next(
    List<ParticipantStatus> participants, {
    WorkoutState state = resting,
    int restUntilMs = now + 60000,
    ProposedSet? nextSet,
  }) => computeNextToLiftUserId(
    myUserId: 'me',
    participants: participants,
    nowMs: now,
    state: state,
    restUntilMs: restUntilMs,
    nextSet: nextSet ?? mySet,
  );

  group('next to lift', () {
    test('nobody else in the session: no one', () {
      expect(next([]), isNull);
      expect(next([partner('me')]), isNull, reason: "I'm not an other");
    });

    test('the rest that ends first', () {
      expect(next([partner('b', restUntilMs: now + 30000)]), 'b');
      expect(next([partner('b', restUntilMs: now + 90000)]), 'me');
    });

    test('a partner lifting, done or ended is not waiting', () {
      expect(next([partner('b', state: lifting)]), 'me');
      expect(
        next([partner('b', hasNext: false, restUntilMs: now + 1000)]),
        'me',
      );
      expect(next([partner('b', ended: true, restUntilMs: now + 1000)]), 'me');
      expect(
        next([partner('b', state: lifting)], state: lifting),
        isNull,
        reason: 'nobody waiting',
      );
    });

    test('a rest that ran out (yapping) counts from when it ended', () {
      expect(
        next([
          partner('b', restUntilMs: now + 10000),
          partner('c', restUntilMs: now - 30000),
        ]),
        'c',
      );
    });

    test('no rest running is due now', () {
      expect(
        next([
          partner('b', state: WorkoutState.WORKOUT_STATE_READY),
        ], restUntilMs: now - 5000),
        'me',
        reason: 'my rest ended 5 s ago, before now',
      );
    });

    test('a tie goes to the smaller user id, me included', () {
      expect(
        next([
          partner('d', restUntilMs: now + 30000),
          partner('c', restUntilMs: now + 30000),
        ]),
        'c',
      );
      expect(next([partner('a', restUntilMs: now + 60000)]), 'a');
      expect(next([partner('z', restUntilMs: now + 60000)]), 'me');
    });
  });

  test('partners sort by when they are due, then by name, then id', () {
    final order = [
      partner('x', name: 'zed', state: lifting),
      partner('y', name: 'Amy', state: lifting),
      partner('w', name: 'amy', state: lifting),
      partner('v', name: 'late', restUntilMs: now + 60000),
      partner('u', name: 'soon', restUntilMs: now + 10000),
    ]..sort((a, b) => compareParticipantsByNextWorkout(a, b, nowMs: now));
    expect(order.map((p) => p.user.id), ['u', 'v', 'w', 'y', 'x']);
  });

  test('a display name falls back to the id, then Unknown', () {
    expect(participantDisplayName(partner('id', name: ' Bo ')), 'Bo');
    expect(participantDisplayName(partner('id')), 'id');
    expect(participantDisplayName(ParticipantStatus()), 'Unknown');
  });

  test('clocks', () {
    expect(formatElapsedClock(3725), '1:02:05');
    expect(formatElapsedClock(65), '1:05');
    expect(formatDurationShort(3900), '1h 5m');
    expect(formatDurationShort(2700), '45m');
    expect(formatRestClock(-75), '1:15');
  });

  test('a short workout\'s times keep their seconds', () {
    expect(formatDurationSummary(0), '0s');
    expect(formatDurationSummary(3), '3s');
    expect(formatDurationSummary(55), '55s');
    expect(formatDurationSummary(120), '2m');
    expect(formatDurationSummary(168), '2m 48s');
    expect(formatDurationSummary(599), '9m 59s');
    expect(formatDurationSummary(2700), '45m');
    expect(formatDurationSummary(3900), '1h 5m');
  });

  test('clocks count whole seconds from the moment, not the second', () {
    // Rest ends 30.4 s from now: 0:31 shows until 30 s are left.
    final rest = WorkoutStateSnapshot(
      state: resting,
      restUntilMs: Int64(now + 30400),
    );
    expect(stageOf(rest, now).timer, '0:31');
    expect(stageOf(rest, now + 400).timer, '0:30');
    expect(stageOf(rest, now + 30399).timer, '0:01');
    expect(
      stageOf(rest, now + 30400).state,
      WorkoutState.WORKOUT_STATE_YAPPING,
    );
    expect(stageOf(rest, now + 31399).timer, '0:00');
    expect(stageOf(rest, now + 31400).timer, '0:01');
  });

  test('the rest-end cue is for a rest that ended just now', () {
    final rest = WorkoutStateSnapshot(state: resting, restUntilMs: Int64(now));
    expect(restEndedJustNow(rest, now), isTrue);
    expect(restEndedJustNow(rest, now + 1000), isTrue);
    expect(restEndedJustNow(rest, now + 2000), isTrue);
    expect(
      restEndedJustNow(rest, now + 120000),
      isFalse,
      reason: 'back two minutes later: the notification rang at the end',
    );
  });

  test('each clock turns over on its own origin\'s second', () {
    // Started 1_000_250: shows its seconds turn at …250.
    expect(msToNextSecond(1_000_250, [1_000_250]), 1000);
    expect(msToNextSecond(1_000_900, [1_000_250]), 350);
    // A countdown to 2_000_700 turns at …700, and the soonest of two wins.
    expect(msToNextSecond(1_000_900, [1_000_250, 2_000_700]), 350);
    expect(msToNextSecond(1_000_600, [1_000_250, 2_000_700]), 100);
    // An origin still ahead counts the same way.
    expect(msToNextSecond(1_000_000, [5_000_400]), 400);
    expect(msToNextSecond(1_000_000, const []), isNull);
    // Turning where the shown second changes, up and down.
    const start = 1_000_250;
    final turn = 1_000_900 + msToNextSecond(1_000_900, [start])!;
    expect(secondsUp(turn - 1 - start), 0);
    expect(secondsUp(turn - start), 1);
    const end = 2_000_700;
    final down = 1_000_600 + msToNextSecond(1_000_600, [end])!;
    expect(secondsDown(end - (down - 1)), secondsDown(end - down) + 1);
  });

  test('a stage counts from the set\'s start and the rest end', () {
    expect(stageOrigins(null), isEmpty);
    expect(
      stageOrigins(
        WorkoutStateSnapshot(
          liftingStartedAtMs: Int64(1_000_250),
          restUntilMs: Int64(2_000_700),
        ),
      ),
      [1_000_250, 2_000_700],
    );
  });
}
