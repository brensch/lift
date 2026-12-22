/// A workout's shape: which lifts it has, in what order, and which of
/// them are done together (supersets, circuits), and how many working sets
/// each has. Not its weights or reps: following a partner copies the shape
/// and nothing else.
library;

import 'package:fixnum/fixnum.dart';
import 'package:flutter/foundation.dart' show listEquals, mapEquals;

import '../gen/workout/v1/workout.pb.dart';
import 'exercise_blocks.dart' show isWorkingSet;

class WorkoutShape {
  /// The lifts still in it, in the order it does them. A lift removed (its
  /// sets not done are cancelled) is out.
  final List<String> lifts;

  /// The lifts with sets still to do.
  final Set<String> pending;

  /// Each group of two lifts or more, its lifts in the workout's order.
  final List<List<String>> groups;

  /// Each lift's working sets (not warmups or ramp rungs), done or to do;
  /// a lift still ramping has none.
  final Map<String, int> sets;

  /// Each lift's working sets done.
  final Map<String, int> doneSets;

  const WorkoutShape._(
    this.lifts,
    this.pending,
    this.groups,
    this.sets,
    this.doneSets,
  );

  /// The shape of a workout of [sets], of which [done] (proposed set ids)
  /// are done.
  factory WorkoutShape.of(Iterable<ProposedSet> sets, Set<String> done) {
    final ordered = sets.toList()
      ..sort((a, b) => a.workoutOrder.compareTo(b.workoutOrder));
    final byLift = <String, List<ProposedSet>>{};
    for (final s in ordered) {
      (byLift[s.exercise] ??= []).add(s);
    }
    final lifts = <String>[];
    final pending = <String>{};
    final groupOf = <String, String>{};
    final counts = <String, int>{};
    final doneCounts = <String, int>{};
    for (final MapEntry(key: lift, value: own) in byLift.entries) {
      final notDone = own.where((s) => !done.contains(s.id));
      final removed =
          own.any((s) => s.cancelled) && notDone.every((s) => s.cancelled);
      if (removed) continue;
      lifts.add(lift);
      if (notDone.any((s) => !s.cancelled)) pending.add(lift);
      // Its group is its last set's: a done set keeps the group it was
      // done in, and a lift taken out of one has its sets to do cleared.
      final last = own.lastWhere((s) => !s.cancelled);
      if (last.group.isNotEmpty) groupOf[lift] = last.group;
      final working = own.where((s) => !s.cancelled && isWorkingSet(s));
      counts[lift] = working.length;
      doneCounts[lift] = working.where((s) => done.contains(s.id)).length;
    }
    final groups = <String, List<String>>{};
    for (final lift in lifts) {
      final g = groupOf[lift];
      if (g != null) (groups[g] ??= []).add(lift);
    }
    return WorkoutShape._(
      lifts,
      pending,
      [
        for (final g in groups.values)
          if (g.length >= 2) g,
      ],
      counts,
      doneCounts,
    );
  }

  /// The ids of [completed] that are done (not just started).
  static Set<String> doneIds(Iterable<CompletedSet> completed) => {
    for (final c in completed)
      if (c.endedAtMs != Int64.ZERO) c.proposedSetId,
  };

  @override
  bool operator ==(Object other) =>
      other is WorkoutShape &&
      listEquals(lifts, other.lifts) &&
      mapEquals(sets, other.sets) &&
      groups.length == other.groups.length &&
      [
        for (var i = 0; i < groups.length; i++)
          listEquals(groups[i], other.groups[i]),
      ].every((same) => same);

  @override
  int get hashCode => Object.hashAll(lifts);
}
