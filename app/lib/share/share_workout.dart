/// A finished workout as the share cards draw it: only what a card shows,
/// worked out once from what the finished page already holds.
library;

import '../logic/motivation.dart';
import '../gen/workout/v1/settings.pb.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/exercise_blocks.dart';
import '../logic/exercises.dart';

/// One working set as done: its weight (lb; 0 for bodyweight), its reps,
/// and whether it got the reps it was after.
class ShareSet {
  final double weightLb;

  /// What it counts (see [measure]): reps, or seconds or metres.
  final int reps;
  final bool hit;

  /// What [reps] counts.
  final Measure measure;

  /// A drop or a mini-set (rest-pause, myo-reps, clusters): part of the
  /// set before it rather than a set of its own.
  final bool follows;

  const ShareSet(
    this.weightLb,
    this.reps, {
    this.hit = true,
    this.measure = Measure.MEASURE_UNSPECIFIED,
    this.follows = false,
  });

  /// [reps] as said in a circle: "5", "30s", "20m".
  String get figure => switch (measure) {
    Measure.MEASURE_SECONDS => '${reps}s',
    Measure.MEASURE_METRES => '${reps}m',
    _ => '$reps',
  };
}

/// The kinds of record a workout can set, each against every session of
/// the lift (or every workout) before it.
enum RecordKind {
  /// A heavier top set than ever.
  heaviest,

  /// A higher estimated max than ever.
  estimatedMax,

  /// More reps at the top set's weight, or heavier, than ever.
  reps,

  /// More volume on the lift in one session than ever.
  liftVolume,

  /// More volume in one workout than ever.
  workoutVolume,
}

/// A record this workout set: what kind, on which lift (none for the
/// workout's own), and the figure it set and the one it beat (lb, or reps
/// for [RecordKind.reps]).
class WorkoutRecord {
  final RecordKind kind;
  final ShareLift? lift;
  final double value;
  final double previous;

  const WorkoutRecord(this.kind, this.value, this.previous, {this.lift});

  /// Which record it is, to leave one off a card: its kind and lift.
  String get key => '${kind.name}:${lift?.exercise ?? ''}';
}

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

  /// Its working sets in the order they were done, warmups left out.
  final List<ShareSet> done;

  /// Its warmups (and calibration rungs) done, in order.
  final List<ShareSet> warmups;

  /// The superset or circuit it was in with other lifts; "" for none.
  final String group;

  /// When its first working set began and its last ended (unix ms; 0 when
  /// unknown): where it falls on the heart rate.
  final int fromMs;
  final int toMs;

  const ShareLift({
    required this.exercise,
    required this.name,
    required this.sets,
    required this.reps,
    required this.volumeLb,
    required this.topWeightLb,
    required this.topReps,
    this.barbell = false,
    this.done = const [],
    this.warmups = const [],
    this.group = '',
    this.fromMs = 0,
    this.toMs = 0,
  });

  /// The same lift with its warmups left off.
  ShareLift withoutWarmups() => ShareLift(
    exercise: exercise,
    name: name,
    sets: sets,
    reps: reps,
    volumeLb: volumeLb,
    topWeightLb: topWeightLb,
    topReps: topReps,
    barbell: barbell,
    done: done,
    group: group,
    fromMs: fromMs,
    toMs: toMs,
  );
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

  /// The records it set, the biggest news first: none when it set none, or
  /// when no lift history was to hand to tell.
  final List<WorkoutRecord> records;

  /// Working sets each muscle got (a set's share by its lift's weights),
  /// most first.
  final List<(String name, double sets)> muscles;

  /// The heart rate through the workout, in order.
  final List<int> bpm;

  /// When each of [bpm] was read (unix ms).
  final List<int> bpmAtMs;

  /// Who trained alongside: first names.
  final List<String> friends;

  /// The workout's time as the app splits it: doing sets, resting the rest
  /// a set asks, and past it (yapping). Ms; all 0 when not known.
  final int liftingMs;
  final int restingMs;
  final int yappingMs;

  /// The workout's motivational quote.
  final String motivation;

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
    this.records = const [],
    required this.muscles,
    required this.bpm,
    this.bpmAtMs = const [],
    required this.friends,
    this.liftingMs = 0,
    this.restingMs = 0,
    this.yappingMs = 0,
    this.motivation = '',
  });

  ShareWorkout _with({
    ShareHighlight? highlight,
    List<WorkoutRecord>? records,
    List<int>? bpm,
    List<int>? bpmAtMs,
  }) => ShareWorkout(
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
    highlight: highlight ?? this.highlight,
    records: records ?? this.records,
    muscles: muscles,
    bpm: bpm ?? this.bpm,
    bpmAtMs: bpmAtMs ?? this.bpmAtMs,
    friends: friends,
    liftingMs: liftingMs,
    restingMs: restingMs,
    yappingMs: yappingMs,
    motivation: motivation,
  );

  /// The same workout without the records [hidden] names ([WorkoutRecord.key]).
  ShareWorkout withoutRecords(Set<String> hidden) => hidden.isEmpty
      ? this
      : _with(
          records: [
            for (final r in records)
              if (!hidden.contains(r.key)) r,
          ],
        );

  /// Whether the lifting, resting and yapping split is known.
  bool get hasSplit => liftingMs + restingMs + yappingMs > 0;

  /// The same workout as if no heart rate was read: for a card told not to
  /// show it.
  ShareWorkout withoutHeart() =>
      bpm.isEmpty ? this : _with(bpm: const [], bpmAtMs: const []);

  /// The same workout with [exercise] the lift its cards put first (a
  /// record only if it was this workout's record); itself for null or a
  /// lift it hasn't.
  ShareWorkout featuring(String? exercise) {
    if (exercise == null || exercise == highlight?.lift.exercise) return this;
    final lift = lifts.where((l) => l.exercise == exercise).firstOrNull;
    if (lift == null) return this;
    return _with(highlight: ShareHighlight(lift, record: false));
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
    final warming = <String, ProposedSet>{
      for (final p in response.proposedSets)
        if (p.workoutId == workout.id &&
            (p.warmup || p.calibration) &&
            !p.cancelled)
          p.id: p,
    };
    final groups = <String, String>{
      for (final p in response.proposedSets)
        if (p.workoutId == workout.id && p.group.isNotEmpty)
          p.exercise: p.group,
    };
    final warmups = <String, List<(int, int, ShareSet)>>{};
    for (final c in response.completedSets) {
      final p = warming[c.proposedSetId];
      if (p == null || c.workoutId != workout.id) continue;
      warmups.putIfAbsent(p.exercise, () => []).add((
        p.workoutOrder,
        c.endedAtMs.toInt(),
        ShareSet(c.actualWeight, c.actualReps, measure: p.measure),
      ));
    }
    List<ShareSet> inOrder(List<(int, int, ShareSet)>? sets) => [
      for (final d
          in [...?sets]..sort((a, b) {
            final byOrder = a.$1.compareTo(b.$1);
            return byOrder != 0 ? byOrder : a.$2.compareTo(b.$2);
          }))
        d.$3,
    ];
    final top = <String, (double, int)>{};
    final done = <String, List<(int, int, ShareSet)>>{};
    final spans = <String, (int, int)>{};
    final reps = <String, int>{};
    final muscleSets = <String, double>{};
    var totalReps = 0;
    for (final c in response.completedSets) {
      final p = working[c.proposedSetId];
      if (p == null || c.workoutId != workout.id) continue;
      totalReps += c.actualReps;
      final ended = c.endedAtMs.toInt();
      // A set done without a start: its lifting, about half a minute.
      final began = c.startedAtMs > 0 ? c.startedAtMs.toInt() : ended - 30000;
      final span = spans[p.exercise];
      spans[p.exercise] = span == null
          ? (began, ended)
          : (
              began < span.$1 ? began : span.$1,
              ended > span.$2 ? ended : span.$2,
            );
      done.putIfAbsent(p.exercise, () => []).add((
        p.workoutOrder,
        c.endedAtMs.toInt(),
        ShareSet(
          c.actualWeight,
          c.actualReps,
          hit: c.actualReps >= p.targetReps,
          measure: p.measure,
          follows:
              p.role == SetRole.SET_ROLE_DROP ||
              p.role == SetRole.SET_ROLE_MINI,
        ),
      ));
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
            fromMs: spans[e.exercise]?.$1 ?? 0,
            toMs: spans[e.exercise]?.$2 ?? 0,
            done: inOrder(done[e.exercise]),
            warmups: inOrder(warmups[e.exercise]),
            group: groups[e.exercise] ?? '',
          ),
    ];
    final records = workoutRecords(
      lifts,
      workout.id,
      response.summary.totalVolume,
      progress,
    );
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
      liftingMs: response.summary.liftingMs.toInt(),
      restingMs: response.summary.restingMs.toInt(),
      yappingMs: response.summary.yappingMs.toInt(),
      motivation: motivationFor(workout),
      unit: unit,
      lifts: lifts,
      highlight: _highlight(lifts, records),
      records: records,
      muscles: muscles,
      bpm: [for (final p in heartRate) p.bpm.round()],
      bpmAtMs: [for (final p in heartRate) p.sampledAtMs.toInt()],
      friends: [
        for (final f in friends)
          if (f.trim().isNotEmpty) f.trim().split(RegExp(r'\s+')).first,
      ],
    );
  }
}

/// The records [workoutId] set, from every lift's sessions in [progress]:
/// each lift's heaviest, estimated max, reps and volume, and the workout's
/// own volume, each against everything before it. A lift done for the
/// first time sets none: there is nothing it beat. The biggest news first:
/// by kind, then the heaviest lift.
List<WorkoutRecord> workoutRecords(
  List<ShareLift> lifts,
  String workoutId,
  double workoutVolumeLb,
  GetExerciseProgressResponse? progress,
) {
  if (progress == null) return const [];
  const eps = 0.01;
  double most(Iterable<double> xs) => xs.fold(0.0, (a, b) => a > b ? a : b);
  final byExercise = {for (final l in lifts) l.exercise: l};
  final out = <WorkoutRecord>[];
  // Every workout's volume, summed over its lifts, by the day it began.
  final volumes = <String, double>{};
  final starts = <String, int>{};
  for (final e in progress.exercises) {
    for (final p in e.points) {
      volumes[p.workoutId] = (volumes[p.workoutId] ?? 0) + p.volume;
      starts[p.workoutId] = p.dateMs.toInt();
    }
    final lift = byExercise[e.exercise];
    if (lift == null || e.bodyweight) continue;
    final at = e.points.indexWhere((p) => p.workoutId == workoutId);
    if (at <= 0) continue;
    final now = e.points[at];
    final before = e.points.take(at).toList();
    void beat(RecordKind kind, double value, double previous) {
      if (previous > 0 && value > previous + eps) {
        out.add(WorkoutRecord(kind, value, previous, lift: lift));
      }
    }

    beat(
      RecordKind.heaviest,
      now.topWeight,
      most(before.map((p) => p.topWeight)),
    );
    beat(
      RecordKind.estimatedMax,
      now.estimatedMax,
      most(before.map((p) => p.estimatedMax)),
    );
    // Reps: against every session whose top set was as heavy or heavier.
    final asHeavy = before.where((p) => p.topWeight >= now.topWeight - eps);
    if (asHeavy.isNotEmpty) {
      beat(
        RecordKind.reps,
        now.topReps.toDouble(),
        most(asHeavy.map((p) => p.topReps.toDouble())),
      );
    }
    beat(RecordKind.liftVolume, now.volume, most(before.map((p) => p.volume)));
  }
  final began = starts[workoutId];
  if (began != null) {
    final earlier = [
      for (final w in volumes.entries)
        if (w.key != workoutId && (starts[w.key] ?? 0) < began) w.value,
    ];
    if (earlier.isNotEmpty) {
      final previous = most(earlier);
      if (previous > 0 && workoutVolumeLb > previous + eps) {
        out.add(
          WorkoutRecord(RecordKind.workoutVolume, workoutVolumeLb, previous),
        );
      }
    }
  }
  out.sort((a, b) {
    final byKind = a.kind.index.compareTo(b.kind.index);
    if (byKind != 0) return byKind;
    return (b.lift?.topWeightLb ?? 0).compareTo(a.lift?.topWeightLb ?? 0);
  });
  return out;
}

/// The heaviest lift that set a strength record (heaviest, estimated max
/// or reps), else the heaviest weighted set.
ShareHighlight? _highlight(List<ShareLift> lifts, List<WorkoutRecord> records) {
  final weighted = [
    for (final l in lifts)
      if (l.topWeightLb > 0 && l.topReps > 0) l,
  ]..sort((a, b) => b.topWeightLb.compareTo(a.topWeightLb));
  if (weighted.isEmpty) return null;
  final strong = {
    for (final r in records)
      if (r.kind != RecordKind.liftVolume && r.kind != RecordKind.workoutVolume)
        r.lift?.exercise,
  };
  for (final l in weighted) {
    if (strong.contains(l.exercise)) return ShareHighlight(l, record: true);
  }
  return ShareHighlight(weighted.first, record: false);
}
