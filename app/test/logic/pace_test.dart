import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/pace.dart';
import 'package:schlift/logic/session_state.dart';

/// The same numbers are tested on the watch (`PaceTest.kt`): change one,
/// change both.
const vectors = [
  // (ms after Start, reps shown, reps a tap logs) at 4 s a rep, 5 reps
  (0, 0, 0),
  (2999, 0, 0),
  (3000, 0, 0),
  (4999, 0, 0),
  (5000, 0, 1),
  (6999, 0, 1),
  (7000, 1, 1),
  (8999, 1, 1),
  (9000, 1, 2),
  (19000, 4, 4),
  (21000, 4, 5),
  (23000, 5, 5),
  (60000, 5, 5),
];

void main() {
  const start = 1700000000000;
  ProposedSet set({SetRole role = SetRole.SET_ROLE_UNSPECIFIED}) =>
      ProposedSet(id: 's', targetReps: 5, repMs: 4000, role: role);

  test('reps come due from the start, never from the tick before', () {
    final pace = Pace.of(set(), start)!;
    for (final (ms, shown, logged) in vectors) {
      expect(pace.repsDue(start + ms), shown, reason: '$ms shown');
      expect(pace.repsAt(start + ms), logged, reason: '$ms logged');
    }
    expect(pace.endMs, start + 23000);
  });

  test('as many as they can goes on past the target', () {
    final pace = Pace.of(set(role: SetRole.SET_ROLE_AMRAP), start)!;
    expect(pace.repsDue(start + 27000), 6);
    expect(pace.repsAt(start + 29000), 7);
    expect(pace.nextMs(start + 27000), start + 31000);
    expect(pace.nextMs(start + 10 * 60 * 1000), isNull);
  });

  test('the circle fills through each rep', () {
    final pace = Pace.of(set(), start)!;
    const fills = {
      0: 0.0,
      2999: 0.0,
      3000: 0.25,
      3999: 0.25,
      4000: 0.5,
      6000: 1.0,
      7000: 0.25,
      21999: 0.75,
      22000: 1.0,
      23000: 1.0,
      60000: 1.0,
    };
    fills.forEach(
      (ms, fill) => expect(pace.fill(start + ms), fill, reason: '$ms'),
    );
    // As many as they can: on past the ones asked for.
    final open = Pace.of(set(role: SetRole.SET_ROLE_AMRAP), start)!;
    expect(open.fill(start + 25000), 0.75);
    // A rep of a part of a second: on the clock's seconds, and at each rep.
    final part = Pace.of(set()..repMs = 2500, start)!;
    expect(
      [3000, 4000, 5000, 5500, 6000, 7000].map((ms) => part.fill(start + ms)),
      [0.4, 0.8, 1.0, 0.2, 0.6, 1.0],
    );
  });

  test('each moment is the next one due', () {
    final pace = Pace.of(set(), start)!;
    final moments = <int>[];
    int? at = start;
    while (at != null) {
      moments.add(at - start);
      at = pace.nextMs(at);
    }
    expect(moments, [0, 1000, 2000, 3000, 7000, 11000, 15000, 19000, 23000]);
    expect(
      [0, 1, 1000, 1001, 2999, 3000].map((ms) => pace.countIn(start + ms)),
      [3, 3, 2, 2, 1, 0],
    );
    // Late by any amount, the one after is on time.
    expect(pace.nextMs(start + 7350), start + 11000);
  });

  test('ticks: not at Start, nor over the end cue', () {
    List<int> ticks(Pace pace, int until) => [
      for (int? at = start - 1; (at = pace.nextMs(at!)) != null;)
        if (at! > start + until) ...[] else if (pace.cues(at)) at - start,
    ];
    expect(ticks(Pace.of(set(), start)!, 99000), [
      1000, 2000, 3000, 7000, 11000, 15000, 19000, //
    ]);
    // 5 reps at 1 s: done at 8 s, and the end's cue plays to 9.5 s.
    final quick = Pace.of(
      set(role: SetRole.SET_ROLE_AMRAP)..repMs = 1000,
      start,
    )!;
    expect(ticks(quick, 11000), [
      1000, 2000, 3000, 4000, 5000, 6000, 7000, 10000, 11000, //
    ]);
  });

  test('a tap: nothing at once, the start back before a rep, then reps', () {
    bool soon(int ms) =>
        tappedTooSoon(set(), startedAtMs: start, atMs: start + ms);
    bool back(int ms) =>
        takesStartBack(set(), startedAtMs: start, atMs: start + ms);
    int got(int ms) => repsGot(set(), startedAtMs: start, atMs: start + ms);
    expect((soon(500), soon(1000)), (true, false));
    expect((back(1000), back(4999), back(5000)), (true, true, false));
    expect((got(5000), got(23000)), (1, 5));
    // A clock behind the start has nothing to go by: every rep.
    expect(repsGot(set(), startedAtMs: start, atMs: start - 5), 5);
  });

  test('a set with no pace, or that counts seconds, has none', () {
    expect(Pace.of(ProposedSet(targetReps: 5), start), isNull);
    expect(Pace.of(set()..measure = Measure.MEASURE_SECONDS, start), isNull);
    expect(Pace.of(set(), 0), isNull);
  });
}
