/// A finished workout as the share cards draw it: only what a card shows,
/// worked out once from what the finished page already holds.
library;

import 'dart:math' as math;

import '../logic/motivation.dart';
import '../gen/workout/v1/settings.pb.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/exercise_blocks.dart';
import '../logic/exercises.dart';
import '../logic/muscles.dart';
import '../widgets/heart_rate/models.dart' show PhaseBand, phaseBands;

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

/// A record this workout set, as the core found it ([PersonalRecord]):
/// what kind, on which lift (none for the workout's own), and the figure it
/// set and the one it beat (lb, or reps for [RecordKind.RECORD_KIND_REPS]).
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

  /// When its first set began, warmups and all, and its last ended (unix
  /// ms; 0 when unknown): where it falls on the heart rate.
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

  /// The achievements it won, by key.
  final List<String> achievements;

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

  /// Every stretch of it in order, warmups and all: lifting, resting or
  /// yapping.
  final List<PhaseBand> phases;

  /// The workout's motivational quote.
  final Motivation motivation;

  /// No workout at all: an achievement shared by itself.
  final bool alone;

  /// The achievement [key] by itself.
  ShareWorkout.achievement(String key)
    : this(
        id: key,
        name: '',
        startedAt: DateTime.fromMillisecondsSinceEpoch(0),
        durationMs: 0,
        volumeLb: 0,
        sets: 0,
        reps: 0,
        kcal: 0,
        unit: WeightUnit.WEIGHT_UNIT_UNSPECIFIED,
        lifts: const [],
        highlight: null,
        achievements: [key],
        muscles: const [],
        bpm: const [],
        friends: const [],
        alone: true,
      );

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
    this.achievements = const [],
    required this.muscles,
    required this.bpm,
    this.bpmAtMs = const [],
    required this.friends,
    this.liftingMs = 0,
    this.restingMs = 0,
    this.yappingMs = 0,
    this.phases = const [],
    this.motivation = (text: '', by: ''),
    this.alone = false,
  });

  ShareWorkout _with({
    ShareHighlight? highlight,
    List<WorkoutRecord>? records,
    List<String>? achievements,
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
    achievements: achievements ?? this.achievements,
    muscles: muscles,
    bpm: bpm ?? this.bpm,
    bpmAtMs: bpmAtMs ?? this.bpmAtMs,
    friends: friends,
    liftingMs: liftingMs,
    restingMs: restingMs,
    yappingMs: yappingMs,
    phases: phases,
    motivation: motivation,
    alone: alone,
  );

  /// The same workout with [achievement] the only one it won.
  ShareWorkout winning(String achievement) =>
      _with(achievements: [achievement]);

  /// The same workout without the records ([WorkoutRecord.key]) [hidden]
  /// names.
  ShareWorkout without(Set<String> hidden) => hidden.isEmpty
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

  /// Put together from a finished workout: its records are the core's,
  /// in [response].
  factory ShareWorkout.from({
    required GetWorkoutResponse response,
    required WeightUnit unit,
    List<WorkoutHeartRatePoint> heartRate = const [],
    List<String> friends = const [],
    List<String> achievements = const [],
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
    final spans = <String, (int, int)>{};
    void spanned(String exercise, CompletedSet c) {
      final ended = c.endedAtMs.toInt();
      // A set done without a start: its lifting, about half a minute.
      final began = c.startedAtMs > 0 ? c.startedAtMs.toInt() : ended - 30000;
      final span = spans[exercise] ?? (began, ended);
      spans[exercise] = (math.min(began, span.$1), math.max(ended, span.$2));
    }

    final warmups = <String, List<(int, int, ShareSet)>>{};
    for (final c in response.completedSets) {
      final p = warming[c.proposedSetId];
      if (p == null || c.workoutId != workout.id) continue;
      spanned(p.exercise, c);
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
    final reps = <String, int>{};
    final muscleSets = <String, double>{};
    var totalReps = 0;
    for (final c in response.completedSets) {
      final p = working[c.proposedSetId];
      if (p == null || c.workoutId != workout.id) continue;
      // Seconds or metres in place of its reps say nothing of its best, or
      // of how many reps there were.
      if (p.measure == Measure.MEASURE_UNSPECIFIED) totalReps += c.actualReps;
      spanned(p.exercise, c);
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
      if (!p.offMeasure) {
        reps[p.exercise] = (reps[p.exercise] ?? 0) + c.actualReps;
      }
      final best = top[p.exercise];
      if (p.offMeasure) {
        // Not one to go by.
      } else if (best == null ||
          c.actualWeight > best.$1 ||
          (c.actualWeight == best.$1 && c.actualReps > best.$2)) {
        top[p.exercise] = (c.actualWeight, c.actualReps);
      }
      for (final w in ExerciseCatalog.of(p.exercise)?.weights ?? const []) {
        // Of the person's groups, those they look at.
        if (MuscleCatalog.small &&
            !(Muscles.group(w.muscle)?.onHome ?? false)) {
          continue;
        }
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
    final records = workoutRecords(lifts, response.records);
    final muscles =
        [
          for (final m in muscleSets.entries)
            if (m.value >= 0.5) (muscleShort(m.key), m.value),
        ]..sort((a, b) {
          final bySets = b.$2.compareTo(a.$2);
          return bySets != 0 ? bySets : a.$1.compareTo(b.$1);
        });
    return ShareWorkout(
      achievements: achievements,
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
      phases: phaseBands([
        for (final c in response.completedSets)
          if (c.workoutId == workout.id) c,
      ], startMs: workout.startedAtMs.toInt()),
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

/// The records the core says the workout set ([PersonalRecord]), each on
/// its lift among [lifts] (none for the workout's own volume), in the
/// core's order. One on a lift not among them, or of a kind this app
/// doesn't know (from a newer core), is left out.
List<WorkoutRecord> workoutRecords(
  List<ShareLift> lifts,
  List<PersonalRecord> records,
) {
  final byExercise = {for (final l in lifts) l.exercise: l};
  return [
    for (final r in records)
      if (r.kind != RecordKind.RECORD_KIND_UNSPECIFIED)
        if (r.exercise.isEmpty)
          WorkoutRecord(r.kind, r.value, r.previous)
        else if (byExercise[r.exercise] case final lift?)
          WorkoutRecord(r.kind, r.value, r.previous, lift: lift),
  ];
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
      if (r.kind != RecordKind.RECORD_KIND_LIFT_VOLUME &&
          r.kind != RecordKind.RECORD_KIND_WORKOUT_VOLUME)
        r.lift?.exercise,
  };
  for (final l in weighted) {
    if (strong.contains(l.exercise)) return ShareHighlight(l, record: true);
  }
  return ShareHighlight(weighted.first, record: false);
}
