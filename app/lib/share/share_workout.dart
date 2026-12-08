/// A finished workout as the share cards draw it: only what a card shows,
/// worked out once from what the finished page already holds.
library;

import '../gen/workout/v1/settings.pb.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/exercise_blocks.dart';
import '../logic/exercises.dart';

/// One lift of the workout: its working sets rolled up, and its top set.
class ShareLift {
  final String exercise;
  final String name;
  final int sets;
  final int reps;

  /// Working volume, lb.
  final double volumeLb;

  /// The heaviest working set's weight (lb; 0 for bodyweight) and its reps.
  final double topWeightLb;
  final int topReps;
  final bool barbell;

  const ShareLift({
    required this.exercise,
    required this.name,
    required this.sets,
    required this.reps,
    required this.volumeLb,
    required this.topWeightLb,
    required this.topReps,
    this.barbell = false,
  });
}

/// The set a card puts first: a lift's new best when there is one, its
/// heaviest set otherwise.
class ShareHighlight {
  final ShareLift lift;

  /// Its estimated max beats every earlier session's.
  final bool record;

  const ShareHighlight(this.lift, {required this.record});
}

class ShareWorkout {
  final String id;
  final String name;
  final DateTime startedAt;
  final int durationMs;
  final double volumeLb;
  final int sets;
  final int reps;
  final double kcal;
  final WeightUnit unit;

  /// Heaviest first, as the summary has them.
  final List<ShareLift> lifts;
  final ShareHighlight? highlight;

  /// Working sets each muscle got (a set's share by its lift's weights),
  /// most first.
  final List<(String name, double sets)> muscles;

  /// The heart rate through the workout, in order.
  final List<int> bpm;

  /// Who trained alongside: first names.
  final List<String> friends;

  const ShareWorkout({
    required this.id,
    required this.name,
    required this.startedAt,
    required this.durationMs,
    required this.volumeLb,
    required this.sets,
    required this.reps,
    required this.kcal,
    required this.unit,
    required this.lifts,
    required this.highlight,
    required this.muscles,
    required this.bpm,
    required this.friends,
  });

  /// The same workout with [exercise] the lift its cards put first (a
  /// record only if it was this workout's record); itself for null or a
  /// lift it hasn't.
  ShareWorkout featuring(String? exercise) {
    if (exercise == null || exercise == highlight?.lift.exercise) return this;
    final lift = lifts.where((l) => l.exercise == exercise).firstOrNull;
    if (lift == null) return this;
    return ShareWorkout(
      id: id,
      name: name,
      startedAt: startedAt,
      durationMs: durationMs,
      volumeLb: volumeLb,
      sets: sets,
      reps: reps,
      kcal: kcal,
      unit: unit,
      lifts: lifts,
      highlight: ShareHighlight(lift, record: false),
      muscles: muscles,
      bpm: bpm,
      friends: friends,
    );
  }

  int? get avgBpm =>
      bpm.isEmpty ? null : (bpm.reduce((a, b) => a + b) / bpm.length).round();
  int? get maxBpm => bpm.isEmpty ? null : bpm.reduce((a, b) => a > b ? a : b);

  /// Put together from a finished workout. [progress] (every lift's
  /// sessions) finds a record; without it the highlight is the heaviest
  /// set.
  factory ShareWorkout.from({
    required GetWorkoutResponse response,
    required WeightUnit unit,
    List<WorkoutHeartRatePoint> heartRate = const [],
    List<String> friends = const [],
    GetExerciseProgressResponse? progress,
  }) {
    final workout = response.workout;
    final working = <String, ProposedSet>{
      for (final p in response.proposedSets)
        if (p.workoutId == workout.id &&
            !p.warmup &&
            !p.calibration &&
            !p.cancelled)
          p.id: p,
    };
    final top = <String, (double, int)>{};
    final reps = <String, int>{};
    final muscleSets = <String, double>{};
    var totalReps = 0;
    for (final c in response.completedSets) {
      final p = working[c.proposedSetId];
      if (p == null || c.workoutId != workout.id) continue;
      totalReps += c.actualReps;
      reps[p.exercise] = (reps[p.exercise] ?? 0) + c.actualReps;
      final best = top[p.exercise];
      if (best == null ||
          c.actualWeight > best.$1 ||
          (c.actualWeight == best.$1 && c.actualReps > best.$2)) {
        top[p.exercise] = (c.actualWeight, c.actualReps);
      }
      for (final w in ExerciseCatalog.of(p.exercise)?.weights ?? const []) {
        muscleSets[w.muscle] = (muscleSets[w.muscle] ?? 0) + w.sets;
      }
    }
    final lifts = [
      for (final e in response.summary.exercises)
        if (e.totalSets > 0)
          ShareLift(
            exercise: e.exercise,
            name: e.name.isNotEmpty ? e.name : exerciseName(e.exercise),
            sets: e.totalSets,
            reps: reps[e.exercise] ?? e.totalReps,
            volumeLb: e.totalVolume,
            topWeightLb: top[e.exercise]?.$1 ?? e.heaviestSetWeight,
            topReps: top[e.exercise]?.$2 ?? 0,
            barbell:
                ExerciseCatalog.of(e.exercise)?.equipment ==
                EquipmentKind.EQUIPMENT_KIND_BARBELL,
          ),
    ];
    final muscles =
        [
          for (final m in muscleSets.entries)
            if (m.value >= 0.5) (muscleShort(m.key), m.value),
        ]..sort((a, b) {
          final bySets = b.$2.compareTo(a.$2);
          return bySets != 0 ? bySets : a.$1.compareTo(b.$1);
        });
    return ShareWorkout(
      id: workout.id,
      name: workout.name,
      startedAt: DateTime.fromMillisecondsSinceEpoch(
        workout.startedAtMs.toInt(),
      ),
      durationMs: response.summary.durationMs.toInt(),
      volumeLb: response.summary.totalVolume,
      sets: response.summary.workingSets,
      reps: totalReps,
      kcal: response.summary.kcal,
      unit: unit,
      lifts: lifts,
      highlight: _highlight(lifts, workout.id, progress),
      muscles: muscles,
      bpm: [for (final p in heartRate) p.bpm.round()],
      friends: [
        for (final f in friends)
          if (f.trim().isNotEmpty) f.trim().split(RegExp(r'\s+')).first,
      ],
    );
  }
}

/// A lift whose estimated max after this workout beats every session's
/// before it (the heaviest such), else the heaviest weighted set.
ShareHighlight? _highlight(
  List<ShareLift> lifts,
  String workoutId,
  GetExerciseProgressResponse? progress,
) {
  final weighted = [
    for (final l in lifts)
      if (l.topWeightLb > 0 && l.topReps > 0) l,
  ]..sort((a, b) => b.topWeightLb.compareTo(a.topWeightLb));
  if (weighted.isEmpty) return null;
  final records = <String>{};
  for (final e in progress?.exercises ?? const <ExerciseProgress>[]) {
    if (e.bodyweight) continue;
    final at = e.points.indexWhere((p) => p.workoutId == workoutId);
    if (at <= 0) continue;
    final now = e.points[at].estimatedMax;
    final before = e.points
        .take(at)
        .map((p) => p.estimatedMax)
        .fold(0.0, (a, b) => a > b ? a : b);
    if (before > 0 && now > before + 0.01) records.add(e.exercise);
  }
  for (final l in weighted) {
    if (records.contains(l.exercise)) return ShareHighlight(l, record: true);
  }
  return ShareHighlight(weighted.first, record: false);
}
