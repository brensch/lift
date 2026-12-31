// This is a generated file - do not edit.
//
// Generated from workout/v1/events.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports

import 'dart:core' as $core;

import 'package:fixnum/fixnum.dart' as $fixnum;
import 'package:protobuf/protobuf.dart' as $pb;

import 'account.pb.dart' as $2;
import 'settings.pb.dart' as $1;
import 'workout.pb.dart' as $0;

export 'package:protobuf/protobuf.dart' show GeneratedMessageGenericExtensions;

class Event extends $pb.GeneratedMessage {
  factory Event({
    $fixnum.Int64? seq,
    $core.String? id,
    $fixnum.Int64? atMs,
    Fact? fact,
  }) {
    final result = create();
    if (seq != null) result.seq = seq;
    if (id != null) result.id = id;
    if (atMs != null) result.atMs = atMs;
    if (fact != null) result.fact = fact;
    return result;
  }

  Event._();

  factory Event.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory Event.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Event',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aInt64(1, _omitFieldNames ? '' : 'seq')
    ..aOS(2, _omitFieldNames ? '' : 'id')
    ..aInt64(3, _omitFieldNames ? '' : 'atMs')
    ..aOM<Fact>(4, _omitFieldNames ? '' : 'fact', subBuilder: Fact.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Event clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Event copyWith(void Function(Event) updates) =>
      super.copyWith((message) => updates(message as Event)) as Event;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static Event create() => Event._();
  @$core.override
  Event createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static Event getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<Event>(create);
  static Event? _defaultInstance;

  /// Its place in the account's history, given by the server: 1, 2, 3…, no
  /// gaps. 0 while it is still only on the device that recorded it.
  @$pb.TagNumber(1)
  $fixnum.Int64 get seq => $_getI64(0);
  @$pb.TagNumber(1)
  set seq($fixnum.Int64 value) => $_setInt64(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSeq() => $_has(0);
  @$pb.TagNumber(1)
  void clearSeq() => $_clearField(1);

  /// Unique, made by the device. Ids of what the event creates derive from it.
  @$pb.TagNumber(2)
  $core.String get id => $_getSZ(1);
  @$pb.TagNumber(2)
  set id($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasId() => $_has(1);
  @$pb.TagNumber(2)
  void clearId() => $_clearField(2);

  /// Unix ms, on the recording device's clock.
  @$pb.TagNumber(3)
  $fixnum.Int64 get atMs => $_getI64(2);
  @$pb.TagNumber(3)
  set atMs($fixnum.Int64 value) => $_setInt64(2, value);
  @$pb.TagNumber(3)
  $core.bool hasAtMs() => $_has(2);
  @$pb.TagNumber(3)
  void clearAtMs() => $_clearField(3);

  @$pb.TagNumber(4)
  Fact get fact => $_getN(3);
  @$pb.TagNumber(4)
  set fact(Fact value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasFact() => $_has(3);
  @$pb.TagNumber(4)
  void clearFact() => $_clearField(4);
  @$pb.TagNumber(4)
  Fact ensureFact() => $_ensure(3);
}

enum Fact_Kind {
  setCompleted,
  setStarted,
  workoutStarted,
  workoutEnded,
  heartRateRecorded,
  rungAnswered,
  liftAnswered,
  setsPlanned,
  exerciseAdjusted,
  warmupsSkipped,
  setEdited,
  setUndone,
  bodyWeightMeasured,
  workoutNoted,
  exercisesAdded,
  exerciseRemoved,
  exercisesReordered,
  exercisesGrouped,
  exercisesUngrouped,
  sessionSet,
  workoutDiscarded,
  workoutEndMoved,
  effortAnswered,
  programSet,
  programEdited,
  overrideSet,
  settingUpdated,
  bodyMeasured,
  bodyMeasureAdded,
  bodyMeasureEdited,
  bodyMeasureRemoved,
  phaseStarted,
  changeProposed,
  changeAnswered,
  onboarded,
  historyImported,
  retired,
  changeReverted,
  exerciseEdited,
  ownExerciseRemoved,
  muscleGroupEdited,
  muscleGroupRemoved,
  muscleGroupsOrdered,
  notSet
}

/// What happened: one of these. Numbered by how often each is stored (a
/// number up to 15 is a one-byte tag): the sets of a workout are most of
/// every account. A reader that doesn't know a kind reads none set, and folds
/// it as nothing.
class Fact extends $pb.GeneratedMessage {
  factory Fact({
    SetCompleted? setCompleted,
    SetStarted? setStarted,
    WorkoutStarted? workoutStarted,
    WorkoutEnded? workoutEnded,
    HeartRateRecorded? heartRateRecorded,
    RungAnswered? rungAnswered,
    LiftAnswered? liftAnswered,
    SetsPlanned? setsPlanned,
    ExerciseAdjusted? exerciseAdjusted,
    WarmupsSkipped? warmupsSkipped,
    SetEdited? setEdited,
    SetUndone? setUndone,
    BodyWeightMeasured? bodyWeightMeasured,
    WorkoutNoted? workoutNoted,
    ExercisesAdded? exercisesAdded,
    ExerciseRemoved? exerciseRemoved,
    ExercisesReordered? exercisesReordered,
    ExercisesGrouped? exercisesGrouped,
    ExercisesUngrouped? exercisesUngrouped,
    SessionSet? sessionSet,
    WorkoutDiscarded? workoutDiscarded,
    WorkoutEndMoved? workoutEndMoved,
    EffortAnswered? effortAnswered,
    ProgramSet? programSet,
    ProgramEdited? programEdited,
    OverrideSet? overrideSet,
    SettingUpdated? settingUpdated,
    BodyMeasured? bodyMeasured,
    BodyMeasureAdded? bodyMeasureAdded,
    BodyMeasureEdited? bodyMeasureEdited,
    BodyMeasureRemoved? bodyMeasureRemoved,
    PhaseStarted? phaseStarted,
    ChangeProposed? changeProposed,
    ChangeAnswered? changeAnswered,
    Onboarded? onboarded,
    HistoryImported? historyImported,
    Retired? retired,
    ChangeReverted? changeReverted,
    ExerciseEdited? exerciseEdited,
    OwnExerciseRemoved? ownExerciseRemoved,
    MuscleGroupEdited? muscleGroupEdited,
    MuscleGroupRemoved? muscleGroupRemoved,
    MuscleGroupsOrdered? muscleGroupsOrdered,
  }) {
    final result = create();
    if (setCompleted != null) result.setCompleted = setCompleted;
    if (setStarted != null) result.setStarted = setStarted;
    if (workoutStarted != null) result.workoutStarted = workoutStarted;
    if (workoutEnded != null) result.workoutEnded = workoutEnded;
    if (heartRateRecorded != null) result.heartRateRecorded = heartRateRecorded;
    if (rungAnswered != null) result.rungAnswered = rungAnswered;
    if (liftAnswered != null) result.liftAnswered = liftAnswered;
    if (setsPlanned != null) result.setsPlanned = setsPlanned;
    if (exerciseAdjusted != null) result.exerciseAdjusted = exerciseAdjusted;
    if (warmupsSkipped != null) result.warmupsSkipped = warmupsSkipped;
    if (setEdited != null) result.setEdited = setEdited;
    if (setUndone != null) result.setUndone = setUndone;
    if (bodyWeightMeasured != null)
      result.bodyWeightMeasured = bodyWeightMeasured;
    if (workoutNoted != null) result.workoutNoted = workoutNoted;
    if (exercisesAdded != null) result.exercisesAdded = exercisesAdded;
    if (exerciseRemoved != null) result.exerciseRemoved = exerciseRemoved;
    if (exercisesReordered != null)
      result.exercisesReordered = exercisesReordered;
    if (exercisesGrouped != null) result.exercisesGrouped = exercisesGrouped;
    if (exercisesUngrouped != null)
      result.exercisesUngrouped = exercisesUngrouped;
    if (sessionSet != null) result.sessionSet = sessionSet;
    if (workoutDiscarded != null) result.workoutDiscarded = workoutDiscarded;
    if (workoutEndMoved != null) result.workoutEndMoved = workoutEndMoved;
    if (effortAnswered != null) result.effortAnswered = effortAnswered;
    if (programSet != null) result.programSet = programSet;
    if (programEdited != null) result.programEdited = programEdited;
    if (overrideSet != null) result.overrideSet = overrideSet;
    if (settingUpdated != null) result.settingUpdated = settingUpdated;
    if (bodyMeasured != null) result.bodyMeasured = bodyMeasured;
    if (bodyMeasureAdded != null) result.bodyMeasureAdded = bodyMeasureAdded;
    if (bodyMeasureEdited != null) result.bodyMeasureEdited = bodyMeasureEdited;
    if (bodyMeasureRemoved != null)
      result.bodyMeasureRemoved = bodyMeasureRemoved;
    if (phaseStarted != null) result.phaseStarted = phaseStarted;
    if (changeProposed != null) result.changeProposed = changeProposed;
    if (changeAnswered != null) result.changeAnswered = changeAnswered;
    if (onboarded != null) result.onboarded = onboarded;
    if (historyImported != null) result.historyImported = historyImported;
    if (retired != null) result.retired = retired;
    if (changeReverted != null) result.changeReverted = changeReverted;
    if (exerciseEdited != null) result.exerciseEdited = exerciseEdited;
    if (ownExerciseRemoved != null)
      result.ownExerciseRemoved = ownExerciseRemoved;
    if (muscleGroupEdited != null) result.muscleGroupEdited = muscleGroupEdited;
    if (muscleGroupRemoved != null)
      result.muscleGroupRemoved = muscleGroupRemoved;
    if (muscleGroupsOrdered != null)
      result.muscleGroupsOrdered = muscleGroupsOrdered;
    return result;
  }

  Fact._();

  factory Fact.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory Fact.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static const $core.Map<$core.int, Fact_Kind> _Fact_KindByTag = {
    1: Fact_Kind.setCompleted,
    2: Fact_Kind.setStarted,
    3: Fact_Kind.workoutStarted,
    4: Fact_Kind.workoutEnded,
    5: Fact_Kind.heartRateRecorded,
    6: Fact_Kind.rungAnswered,
    7: Fact_Kind.liftAnswered,
    8: Fact_Kind.setsPlanned,
    9: Fact_Kind.exerciseAdjusted,
    10: Fact_Kind.warmupsSkipped,
    11: Fact_Kind.setEdited,
    12: Fact_Kind.setUndone,
    13: Fact_Kind.bodyWeightMeasured,
    14: Fact_Kind.workoutNoted,
    15: Fact_Kind.exercisesAdded,
    16: Fact_Kind.exerciseRemoved,
    17: Fact_Kind.exercisesReordered,
    18: Fact_Kind.exercisesGrouped,
    19: Fact_Kind.exercisesUngrouped,
    20: Fact_Kind.sessionSet,
    21: Fact_Kind.workoutDiscarded,
    22: Fact_Kind.workoutEndMoved,
    23: Fact_Kind.effortAnswered,
    24: Fact_Kind.programSet,
    25: Fact_Kind.programEdited,
    26: Fact_Kind.overrideSet,
    27: Fact_Kind.settingUpdated,
    28: Fact_Kind.bodyMeasured,
    29: Fact_Kind.bodyMeasureAdded,
    30: Fact_Kind.bodyMeasureEdited,
    31: Fact_Kind.bodyMeasureRemoved,
    32: Fact_Kind.phaseStarted,
    33: Fact_Kind.changeProposed,
    34: Fact_Kind.changeAnswered,
    35: Fact_Kind.onboarded,
    36: Fact_Kind.historyImported,
    37: Fact_Kind.retired,
    38: Fact_Kind.changeReverted,
    39: Fact_Kind.exerciseEdited,
    40: Fact_Kind.ownExerciseRemoved,
    41: Fact_Kind.muscleGroupEdited,
    42: Fact_Kind.muscleGroupRemoved,
    43: Fact_Kind.muscleGroupsOrdered,
    0: Fact_Kind.notSet
  };
  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Fact',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..oo(0, [
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
      25,
      26,
      27,
      28,
      29,
      30,
      31,
      32,
      33,
      34,
      35,
      36,
      37,
      38,
      39,
      40,
      41,
      42,
      43
    ])
    ..aOM<SetCompleted>(1, _omitFieldNames ? '' : 'setCompleted',
        subBuilder: SetCompleted.create)
    ..aOM<SetStarted>(2, _omitFieldNames ? '' : 'setStarted',
        subBuilder: SetStarted.create)
    ..aOM<WorkoutStarted>(3, _omitFieldNames ? '' : 'workoutStarted',
        subBuilder: WorkoutStarted.create)
    ..aOM<WorkoutEnded>(4, _omitFieldNames ? '' : 'workoutEnded',
        subBuilder: WorkoutEnded.create)
    ..aOM<HeartRateRecorded>(5, _omitFieldNames ? '' : 'heartRateRecorded',
        subBuilder: HeartRateRecorded.create)
    ..aOM<RungAnswered>(6, _omitFieldNames ? '' : 'rungAnswered',
        subBuilder: RungAnswered.create)
    ..aOM<LiftAnswered>(7, _omitFieldNames ? '' : 'liftAnswered',
        subBuilder: LiftAnswered.create)
    ..aOM<SetsPlanned>(8, _omitFieldNames ? '' : 'setsPlanned',
        subBuilder: SetsPlanned.create)
    ..aOM<ExerciseAdjusted>(9, _omitFieldNames ? '' : 'exerciseAdjusted',
        subBuilder: ExerciseAdjusted.create)
    ..aOM<WarmupsSkipped>(10, _omitFieldNames ? '' : 'warmupsSkipped',
        subBuilder: WarmupsSkipped.create)
    ..aOM<SetEdited>(11, _omitFieldNames ? '' : 'setEdited',
        subBuilder: SetEdited.create)
    ..aOM<SetUndone>(12, _omitFieldNames ? '' : 'setUndone',
        subBuilder: SetUndone.create)
    ..aOM<BodyWeightMeasured>(13, _omitFieldNames ? '' : 'bodyWeightMeasured',
        subBuilder: BodyWeightMeasured.create)
    ..aOM<WorkoutNoted>(14, _omitFieldNames ? '' : 'workoutNoted',
        subBuilder: WorkoutNoted.create)
    ..aOM<ExercisesAdded>(15, _omitFieldNames ? '' : 'exercisesAdded',
        subBuilder: ExercisesAdded.create)
    ..aOM<ExerciseRemoved>(16, _omitFieldNames ? '' : 'exerciseRemoved',
        subBuilder: ExerciseRemoved.create)
    ..aOM<ExercisesReordered>(17, _omitFieldNames ? '' : 'exercisesReordered',
        subBuilder: ExercisesReordered.create)
    ..aOM<ExercisesGrouped>(18, _omitFieldNames ? '' : 'exercisesGrouped',
        subBuilder: ExercisesGrouped.create)
    ..aOM<ExercisesUngrouped>(19, _omitFieldNames ? '' : 'exercisesUngrouped',
        subBuilder: ExercisesUngrouped.create)
    ..aOM<SessionSet>(20, _omitFieldNames ? '' : 'sessionSet',
        subBuilder: SessionSet.create)
    ..aOM<WorkoutDiscarded>(21, _omitFieldNames ? '' : 'workoutDiscarded',
        subBuilder: WorkoutDiscarded.create)
    ..aOM<WorkoutEndMoved>(22, _omitFieldNames ? '' : 'workoutEndMoved',
        subBuilder: WorkoutEndMoved.create)
    ..aOM<EffortAnswered>(23, _omitFieldNames ? '' : 'effortAnswered',
        subBuilder: EffortAnswered.create)
    ..aOM<ProgramSet>(24, _omitFieldNames ? '' : 'programSet',
        subBuilder: ProgramSet.create)
    ..aOM<ProgramEdited>(25, _omitFieldNames ? '' : 'programEdited',
        subBuilder: ProgramEdited.create)
    ..aOM<OverrideSet>(26, _omitFieldNames ? '' : 'overrideSet',
        subBuilder: OverrideSet.create)
    ..aOM<SettingUpdated>(27, _omitFieldNames ? '' : 'settingUpdated',
        subBuilder: SettingUpdated.create)
    ..aOM<BodyMeasured>(28, _omitFieldNames ? '' : 'bodyMeasured',
        subBuilder: BodyMeasured.create)
    ..aOM<BodyMeasureAdded>(29, _omitFieldNames ? '' : 'bodyMeasureAdded',
        subBuilder: BodyMeasureAdded.create)
    ..aOM<BodyMeasureEdited>(30, _omitFieldNames ? '' : 'bodyMeasureEdited',
        subBuilder: BodyMeasureEdited.create)
    ..aOM<BodyMeasureRemoved>(31, _omitFieldNames ? '' : 'bodyMeasureRemoved',
        subBuilder: BodyMeasureRemoved.create)
    ..aOM<PhaseStarted>(32, _omitFieldNames ? '' : 'phaseStarted',
        subBuilder: PhaseStarted.create)
    ..aOM<ChangeProposed>(33, _omitFieldNames ? '' : 'changeProposed',
        subBuilder: ChangeProposed.create)
    ..aOM<ChangeAnswered>(34, _omitFieldNames ? '' : 'changeAnswered',
        subBuilder: ChangeAnswered.create)
    ..aOM<Onboarded>(35, _omitFieldNames ? '' : 'onboarded',
        subBuilder: Onboarded.create)
    ..aOM<HistoryImported>(36, _omitFieldNames ? '' : 'historyImported',
        subBuilder: HistoryImported.create)
    ..aOM<Retired>(37, _omitFieldNames ? '' : 'retired',
        subBuilder: Retired.create)
    ..aOM<ChangeReverted>(38, _omitFieldNames ? '' : 'changeReverted',
        subBuilder: ChangeReverted.create)
    ..aOM<ExerciseEdited>(39, _omitFieldNames ? '' : 'exerciseEdited',
        subBuilder: ExerciseEdited.create)
    ..aOM<OwnExerciseRemoved>(40, _omitFieldNames ? '' : 'ownExerciseRemoved',
        subBuilder: OwnExerciseRemoved.create)
    ..aOM<MuscleGroupEdited>(41, _omitFieldNames ? '' : 'muscleGroupEdited',
        subBuilder: MuscleGroupEdited.create)
    ..aOM<MuscleGroupRemoved>(42, _omitFieldNames ? '' : 'muscleGroupRemoved',
        subBuilder: MuscleGroupRemoved.create)
    ..aOM<MuscleGroupsOrdered>(43, _omitFieldNames ? '' : 'muscleGroupsOrdered',
        subBuilder: MuscleGroupsOrdered.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Fact clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Fact copyWith(void Function(Fact) updates) =>
      super.copyWith((message) => updates(message as Fact)) as Fact;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static Fact create() => Fact._();
  @$core.override
  Fact createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static Fact getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<Fact>(create);
  static Fact? _defaultInstance;

  @$pb.TagNumber(1)
  @$pb.TagNumber(2)
  @$pb.TagNumber(3)
  @$pb.TagNumber(4)
  @$pb.TagNumber(5)
  @$pb.TagNumber(6)
  @$pb.TagNumber(7)
  @$pb.TagNumber(8)
  @$pb.TagNumber(9)
  @$pb.TagNumber(10)
  @$pb.TagNumber(11)
  @$pb.TagNumber(12)
  @$pb.TagNumber(13)
  @$pb.TagNumber(14)
  @$pb.TagNumber(15)
  @$pb.TagNumber(16)
  @$pb.TagNumber(17)
  @$pb.TagNumber(18)
  @$pb.TagNumber(19)
  @$pb.TagNumber(20)
  @$pb.TagNumber(21)
  @$pb.TagNumber(22)
  @$pb.TagNumber(23)
  @$pb.TagNumber(24)
  @$pb.TagNumber(25)
  @$pb.TagNumber(26)
  @$pb.TagNumber(27)
  @$pb.TagNumber(28)
  @$pb.TagNumber(29)
  @$pb.TagNumber(30)
  @$pb.TagNumber(31)
  @$pb.TagNumber(32)
  @$pb.TagNumber(33)
  @$pb.TagNumber(34)
  @$pb.TagNumber(35)
  @$pb.TagNumber(36)
  @$pb.TagNumber(37)
  @$pb.TagNumber(38)
  @$pb.TagNumber(39)
  @$pb.TagNumber(40)
  @$pb.TagNumber(41)
  @$pb.TagNumber(42)
  @$pb.TagNumber(43)
  Fact_Kind whichKind() => _Fact_KindByTag[$_whichOneof(0)]!;
  @$pb.TagNumber(1)
  @$pb.TagNumber(2)
  @$pb.TagNumber(3)
  @$pb.TagNumber(4)
  @$pb.TagNumber(5)
  @$pb.TagNumber(6)
  @$pb.TagNumber(7)
  @$pb.TagNumber(8)
  @$pb.TagNumber(9)
  @$pb.TagNumber(10)
  @$pb.TagNumber(11)
  @$pb.TagNumber(12)
  @$pb.TagNumber(13)
  @$pb.TagNumber(14)
  @$pb.TagNumber(15)
  @$pb.TagNumber(16)
  @$pb.TagNumber(17)
  @$pb.TagNumber(18)
  @$pb.TagNumber(19)
  @$pb.TagNumber(20)
  @$pb.TagNumber(21)
  @$pb.TagNumber(22)
  @$pb.TagNumber(23)
  @$pb.TagNumber(24)
  @$pb.TagNumber(25)
  @$pb.TagNumber(26)
  @$pb.TagNumber(27)
  @$pb.TagNumber(28)
  @$pb.TagNumber(29)
  @$pb.TagNumber(30)
  @$pb.TagNumber(31)
  @$pb.TagNumber(32)
  @$pb.TagNumber(33)
  @$pb.TagNumber(34)
  @$pb.TagNumber(35)
  @$pb.TagNumber(36)
  @$pb.TagNumber(37)
  @$pb.TagNumber(38)
  @$pb.TagNumber(39)
  @$pb.TagNumber(40)
  @$pb.TagNumber(41)
  @$pb.TagNumber(42)
  @$pb.TagNumber(43)
  void clearKind() => $_clearField($_whichOneof(0));

  @$pb.TagNumber(1)
  SetCompleted get setCompleted => $_getN(0);
  @$pb.TagNumber(1)
  set setCompleted(SetCompleted value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasSetCompleted() => $_has(0);
  @$pb.TagNumber(1)
  void clearSetCompleted() => $_clearField(1);
  @$pb.TagNumber(1)
  SetCompleted ensureSetCompleted() => $_ensure(0);

  @$pb.TagNumber(2)
  SetStarted get setStarted => $_getN(1);
  @$pb.TagNumber(2)
  set setStarted(SetStarted value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasSetStarted() => $_has(1);
  @$pb.TagNumber(2)
  void clearSetStarted() => $_clearField(2);
  @$pb.TagNumber(2)
  SetStarted ensureSetStarted() => $_ensure(1);

  @$pb.TagNumber(3)
  WorkoutStarted get workoutStarted => $_getN(2);
  @$pb.TagNumber(3)
  set workoutStarted(WorkoutStarted value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasWorkoutStarted() => $_has(2);
  @$pb.TagNumber(3)
  void clearWorkoutStarted() => $_clearField(3);
  @$pb.TagNumber(3)
  WorkoutStarted ensureWorkoutStarted() => $_ensure(2);

  @$pb.TagNumber(4)
  WorkoutEnded get workoutEnded => $_getN(3);
  @$pb.TagNumber(4)
  set workoutEnded(WorkoutEnded value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasWorkoutEnded() => $_has(3);
  @$pb.TagNumber(4)
  void clearWorkoutEnded() => $_clearField(4);
  @$pb.TagNumber(4)
  WorkoutEnded ensureWorkoutEnded() => $_ensure(3);

  @$pb.TagNumber(5)
  HeartRateRecorded get heartRateRecorded => $_getN(4);
  @$pb.TagNumber(5)
  set heartRateRecorded(HeartRateRecorded value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasHeartRateRecorded() => $_has(4);
  @$pb.TagNumber(5)
  void clearHeartRateRecorded() => $_clearField(5);
  @$pb.TagNumber(5)
  HeartRateRecorded ensureHeartRateRecorded() => $_ensure(4);

  @$pb.TagNumber(6)
  RungAnswered get rungAnswered => $_getN(5);
  @$pb.TagNumber(6)
  set rungAnswered(RungAnswered value) => $_setField(6, value);
  @$pb.TagNumber(6)
  $core.bool hasRungAnswered() => $_has(5);
  @$pb.TagNumber(6)
  void clearRungAnswered() => $_clearField(6);
  @$pb.TagNumber(6)
  RungAnswered ensureRungAnswered() => $_ensure(5);

  @$pb.TagNumber(7)
  LiftAnswered get liftAnswered => $_getN(6);
  @$pb.TagNumber(7)
  set liftAnswered(LiftAnswered value) => $_setField(7, value);
  @$pb.TagNumber(7)
  $core.bool hasLiftAnswered() => $_has(6);
  @$pb.TagNumber(7)
  void clearLiftAnswered() => $_clearField(7);
  @$pb.TagNumber(7)
  LiftAnswered ensureLiftAnswered() => $_ensure(6);

  @$pb.TagNumber(8)
  SetsPlanned get setsPlanned => $_getN(7);
  @$pb.TagNumber(8)
  set setsPlanned(SetsPlanned value) => $_setField(8, value);
  @$pb.TagNumber(8)
  $core.bool hasSetsPlanned() => $_has(7);
  @$pb.TagNumber(8)
  void clearSetsPlanned() => $_clearField(8);
  @$pb.TagNumber(8)
  SetsPlanned ensureSetsPlanned() => $_ensure(7);

  @$pb.TagNumber(9)
  ExerciseAdjusted get exerciseAdjusted => $_getN(8);
  @$pb.TagNumber(9)
  set exerciseAdjusted(ExerciseAdjusted value) => $_setField(9, value);
  @$pb.TagNumber(9)
  $core.bool hasExerciseAdjusted() => $_has(8);
  @$pb.TagNumber(9)
  void clearExerciseAdjusted() => $_clearField(9);
  @$pb.TagNumber(9)
  ExerciseAdjusted ensureExerciseAdjusted() => $_ensure(8);

  @$pb.TagNumber(10)
  WarmupsSkipped get warmupsSkipped => $_getN(9);
  @$pb.TagNumber(10)
  set warmupsSkipped(WarmupsSkipped value) => $_setField(10, value);
  @$pb.TagNumber(10)
  $core.bool hasWarmupsSkipped() => $_has(9);
  @$pb.TagNumber(10)
  void clearWarmupsSkipped() => $_clearField(10);
  @$pb.TagNumber(10)
  WarmupsSkipped ensureWarmupsSkipped() => $_ensure(9);

  @$pb.TagNumber(11)
  SetEdited get setEdited => $_getN(10);
  @$pb.TagNumber(11)
  set setEdited(SetEdited value) => $_setField(11, value);
  @$pb.TagNumber(11)
  $core.bool hasSetEdited() => $_has(10);
  @$pb.TagNumber(11)
  void clearSetEdited() => $_clearField(11);
  @$pb.TagNumber(11)
  SetEdited ensureSetEdited() => $_ensure(10);

  @$pb.TagNumber(12)
  SetUndone get setUndone => $_getN(11);
  @$pb.TagNumber(12)
  set setUndone(SetUndone value) => $_setField(12, value);
  @$pb.TagNumber(12)
  $core.bool hasSetUndone() => $_has(11);
  @$pb.TagNumber(12)
  void clearSetUndone() => $_clearField(12);
  @$pb.TagNumber(12)
  SetUndone ensureSetUndone() => $_ensure(11);

  @$pb.TagNumber(13)
  BodyWeightMeasured get bodyWeightMeasured => $_getN(12);
  @$pb.TagNumber(13)
  set bodyWeightMeasured(BodyWeightMeasured value) => $_setField(13, value);
  @$pb.TagNumber(13)
  $core.bool hasBodyWeightMeasured() => $_has(12);
  @$pb.TagNumber(13)
  void clearBodyWeightMeasured() => $_clearField(13);
  @$pb.TagNumber(13)
  BodyWeightMeasured ensureBodyWeightMeasured() => $_ensure(12);

  @$pb.TagNumber(14)
  WorkoutNoted get workoutNoted => $_getN(13);
  @$pb.TagNumber(14)
  set workoutNoted(WorkoutNoted value) => $_setField(14, value);
  @$pb.TagNumber(14)
  $core.bool hasWorkoutNoted() => $_has(13);
  @$pb.TagNumber(14)
  void clearWorkoutNoted() => $_clearField(14);
  @$pb.TagNumber(14)
  WorkoutNoted ensureWorkoutNoted() => $_ensure(13);

  @$pb.TagNumber(15)
  ExercisesAdded get exercisesAdded => $_getN(14);
  @$pb.TagNumber(15)
  set exercisesAdded(ExercisesAdded value) => $_setField(15, value);
  @$pb.TagNumber(15)
  $core.bool hasExercisesAdded() => $_has(14);
  @$pb.TagNumber(15)
  void clearExercisesAdded() => $_clearField(15);
  @$pb.TagNumber(15)
  ExercisesAdded ensureExercisesAdded() => $_ensure(14);

  @$pb.TagNumber(16)
  ExerciseRemoved get exerciseRemoved => $_getN(15);
  @$pb.TagNumber(16)
  set exerciseRemoved(ExerciseRemoved value) => $_setField(16, value);
  @$pb.TagNumber(16)
  $core.bool hasExerciseRemoved() => $_has(15);
  @$pb.TagNumber(16)
  void clearExerciseRemoved() => $_clearField(16);
  @$pb.TagNumber(16)
  ExerciseRemoved ensureExerciseRemoved() => $_ensure(15);

  @$pb.TagNumber(17)
  ExercisesReordered get exercisesReordered => $_getN(16);
  @$pb.TagNumber(17)
  set exercisesReordered(ExercisesReordered value) => $_setField(17, value);
  @$pb.TagNumber(17)
  $core.bool hasExercisesReordered() => $_has(16);
  @$pb.TagNumber(17)
  void clearExercisesReordered() => $_clearField(17);
  @$pb.TagNumber(17)
  ExercisesReordered ensureExercisesReordered() => $_ensure(16);

  @$pb.TagNumber(18)
  ExercisesGrouped get exercisesGrouped => $_getN(17);
  @$pb.TagNumber(18)
  set exercisesGrouped(ExercisesGrouped value) => $_setField(18, value);
  @$pb.TagNumber(18)
  $core.bool hasExercisesGrouped() => $_has(17);
  @$pb.TagNumber(18)
  void clearExercisesGrouped() => $_clearField(18);
  @$pb.TagNumber(18)
  ExercisesGrouped ensureExercisesGrouped() => $_ensure(17);

  @$pb.TagNumber(19)
  ExercisesUngrouped get exercisesUngrouped => $_getN(18);
  @$pb.TagNumber(19)
  set exercisesUngrouped(ExercisesUngrouped value) => $_setField(19, value);
  @$pb.TagNumber(19)
  $core.bool hasExercisesUngrouped() => $_has(18);
  @$pb.TagNumber(19)
  void clearExercisesUngrouped() => $_clearField(19);
  @$pb.TagNumber(19)
  ExercisesUngrouped ensureExercisesUngrouped() => $_ensure(18);

  @$pb.TagNumber(20)
  SessionSet get sessionSet => $_getN(19);
  @$pb.TagNumber(20)
  set sessionSet(SessionSet value) => $_setField(20, value);
  @$pb.TagNumber(20)
  $core.bool hasSessionSet() => $_has(19);
  @$pb.TagNumber(20)
  void clearSessionSet() => $_clearField(20);
  @$pb.TagNumber(20)
  SessionSet ensureSessionSet() => $_ensure(19);

  @$pb.TagNumber(21)
  WorkoutDiscarded get workoutDiscarded => $_getN(20);
  @$pb.TagNumber(21)
  set workoutDiscarded(WorkoutDiscarded value) => $_setField(21, value);
  @$pb.TagNumber(21)
  $core.bool hasWorkoutDiscarded() => $_has(20);
  @$pb.TagNumber(21)
  void clearWorkoutDiscarded() => $_clearField(21);
  @$pb.TagNumber(21)
  WorkoutDiscarded ensureWorkoutDiscarded() => $_ensure(20);

  @$pb.TagNumber(22)
  WorkoutEndMoved get workoutEndMoved => $_getN(21);
  @$pb.TagNumber(22)
  set workoutEndMoved(WorkoutEndMoved value) => $_setField(22, value);
  @$pb.TagNumber(22)
  $core.bool hasWorkoutEndMoved() => $_has(21);
  @$pb.TagNumber(22)
  void clearWorkoutEndMoved() => $_clearField(22);
  @$pb.TagNumber(22)
  WorkoutEndMoved ensureWorkoutEndMoved() => $_ensure(21);

  @$pb.TagNumber(23)
  EffortAnswered get effortAnswered => $_getN(22);
  @$pb.TagNumber(23)
  set effortAnswered(EffortAnswered value) => $_setField(23, value);
  @$pb.TagNumber(23)
  $core.bool hasEffortAnswered() => $_has(22);
  @$pb.TagNumber(23)
  void clearEffortAnswered() => $_clearField(23);
  @$pb.TagNumber(23)
  EffortAnswered ensureEffortAnswered() => $_ensure(22);

  @$pb.TagNumber(24)
  ProgramSet get programSet => $_getN(23);
  @$pb.TagNumber(24)
  set programSet(ProgramSet value) => $_setField(24, value);
  @$pb.TagNumber(24)
  $core.bool hasProgramSet() => $_has(23);
  @$pb.TagNumber(24)
  void clearProgramSet() => $_clearField(24);
  @$pb.TagNumber(24)
  ProgramSet ensureProgramSet() => $_ensure(23);

  @$pb.TagNumber(25)
  ProgramEdited get programEdited => $_getN(24);
  @$pb.TagNumber(25)
  set programEdited(ProgramEdited value) => $_setField(25, value);
  @$pb.TagNumber(25)
  $core.bool hasProgramEdited() => $_has(24);
  @$pb.TagNumber(25)
  void clearProgramEdited() => $_clearField(25);
  @$pb.TagNumber(25)
  ProgramEdited ensureProgramEdited() => $_ensure(24);

  @$pb.TagNumber(26)
  OverrideSet get overrideSet => $_getN(25);
  @$pb.TagNumber(26)
  set overrideSet(OverrideSet value) => $_setField(26, value);
  @$pb.TagNumber(26)
  $core.bool hasOverrideSet() => $_has(25);
  @$pb.TagNumber(26)
  void clearOverrideSet() => $_clearField(26);
  @$pb.TagNumber(26)
  OverrideSet ensureOverrideSet() => $_ensure(25);

  @$pb.TagNumber(27)
  SettingUpdated get settingUpdated => $_getN(26);
  @$pb.TagNumber(27)
  set settingUpdated(SettingUpdated value) => $_setField(27, value);
  @$pb.TagNumber(27)
  $core.bool hasSettingUpdated() => $_has(26);
  @$pb.TagNumber(27)
  void clearSettingUpdated() => $_clearField(27);
  @$pb.TagNumber(27)
  SettingUpdated ensureSettingUpdated() => $_ensure(26);

  @$pb.TagNumber(28)
  BodyMeasured get bodyMeasured => $_getN(27);
  @$pb.TagNumber(28)
  set bodyMeasured(BodyMeasured value) => $_setField(28, value);
  @$pb.TagNumber(28)
  $core.bool hasBodyMeasured() => $_has(27);
  @$pb.TagNumber(28)
  void clearBodyMeasured() => $_clearField(28);
  @$pb.TagNumber(28)
  BodyMeasured ensureBodyMeasured() => $_ensure(27);

  @$pb.TagNumber(29)
  BodyMeasureAdded get bodyMeasureAdded => $_getN(28);
  @$pb.TagNumber(29)
  set bodyMeasureAdded(BodyMeasureAdded value) => $_setField(29, value);
  @$pb.TagNumber(29)
  $core.bool hasBodyMeasureAdded() => $_has(28);
  @$pb.TagNumber(29)
  void clearBodyMeasureAdded() => $_clearField(29);
  @$pb.TagNumber(29)
  BodyMeasureAdded ensureBodyMeasureAdded() => $_ensure(28);

  @$pb.TagNumber(30)
  BodyMeasureEdited get bodyMeasureEdited => $_getN(29);
  @$pb.TagNumber(30)
  set bodyMeasureEdited(BodyMeasureEdited value) => $_setField(30, value);
  @$pb.TagNumber(30)
  $core.bool hasBodyMeasureEdited() => $_has(29);
  @$pb.TagNumber(30)
  void clearBodyMeasureEdited() => $_clearField(30);
  @$pb.TagNumber(30)
  BodyMeasureEdited ensureBodyMeasureEdited() => $_ensure(29);

  @$pb.TagNumber(31)
  BodyMeasureRemoved get bodyMeasureRemoved => $_getN(30);
  @$pb.TagNumber(31)
  set bodyMeasureRemoved(BodyMeasureRemoved value) => $_setField(31, value);
  @$pb.TagNumber(31)
  $core.bool hasBodyMeasureRemoved() => $_has(30);
  @$pb.TagNumber(31)
  void clearBodyMeasureRemoved() => $_clearField(31);
  @$pb.TagNumber(31)
  BodyMeasureRemoved ensureBodyMeasureRemoved() => $_ensure(30);

  @$pb.TagNumber(32)
  PhaseStarted get phaseStarted => $_getN(31);
  @$pb.TagNumber(32)
  set phaseStarted(PhaseStarted value) => $_setField(32, value);
  @$pb.TagNumber(32)
  $core.bool hasPhaseStarted() => $_has(31);
  @$pb.TagNumber(32)
  void clearPhaseStarted() => $_clearField(32);
  @$pb.TagNumber(32)
  PhaseStarted ensurePhaseStarted() => $_ensure(31);

  @$pb.TagNumber(33)
  ChangeProposed get changeProposed => $_getN(32);
  @$pb.TagNumber(33)
  set changeProposed(ChangeProposed value) => $_setField(33, value);
  @$pb.TagNumber(33)
  $core.bool hasChangeProposed() => $_has(32);
  @$pb.TagNumber(33)
  void clearChangeProposed() => $_clearField(33);
  @$pb.TagNumber(33)
  ChangeProposed ensureChangeProposed() => $_ensure(32);

  @$pb.TagNumber(34)
  ChangeAnswered get changeAnswered => $_getN(33);
  @$pb.TagNumber(34)
  set changeAnswered(ChangeAnswered value) => $_setField(34, value);
  @$pb.TagNumber(34)
  $core.bool hasChangeAnswered() => $_has(33);
  @$pb.TagNumber(34)
  void clearChangeAnswered() => $_clearField(34);
  @$pb.TagNumber(34)
  ChangeAnswered ensureChangeAnswered() => $_ensure(33);

  @$pb.TagNumber(35)
  Onboarded get onboarded => $_getN(34);
  @$pb.TagNumber(35)
  set onboarded(Onboarded value) => $_setField(35, value);
  @$pb.TagNumber(35)
  $core.bool hasOnboarded() => $_has(34);
  @$pb.TagNumber(35)
  void clearOnboarded() => $_clearField(35);
  @$pb.TagNumber(35)
  Onboarded ensureOnboarded() => $_ensure(34);

  @$pb.TagNumber(36)
  HistoryImported get historyImported => $_getN(35);
  @$pb.TagNumber(36)
  set historyImported(HistoryImported value) => $_setField(36, value);
  @$pb.TagNumber(36)
  $core.bool hasHistoryImported() => $_has(35);
  @$pb.TagNumber(36)
  void clearHistoryImported() => $_clearField(36);
  @$pb.TagNumber(36)
  HistoryImported ensureHistoryImported() => $_ensure(35);

  @$pb.TagNumber(37)
  Retired get retired => $_getN(36);
  @$pb.TagNumber(37)
  set retired(Retired value) => $_setField(37, value);
  @$pb.TagNumber(37)
  $core.bool hasRetired() => $_has(36);
  @$pb.TagNumber(37)
  void clearRetired() => $_clearField(37);
  @$pb.TagNumber(37)
  Retired ensureRetired() => $_ensure(36);

  @$pb.TagNumber(38)
  ChangeReverted get changeReverted => $_getN(37);
  @$pb.TagNumber(38)
  set changeReverted(ChangeReverted value) => $_setField(38, value);
  @$pb.TagNumber(38)
  $core.bool hasChangeReverted() => $_has(37);
  @$pb.TagNumber(38)
  void clearChangeReverted() => $_clearField(38);
  @$pb.TagNumber(38)
  ChangeReverted ensureChangeReverted() => $_ensure(37);

  /// Written only once every app knows them (`program::SMALL_MUSCLES`).
  @$pb.TagNumber(39)
  ExerciseEdited get exerciseEdited => $_getN(38);
  @$pb.TagNumber(39)
  set exerciseEdited(ExerciseEdited value) => $_setField(39, value);
  @$pb.TagNumber(39)
  $core.bool hasExerciseEdited() => $_has(38);
  @$pb.TagNumber(39)
  void clearExerciseEdited() => $_clearField(39);
  @$pb.TagNumber(39)
  ExerciseEdited ensureExerciseEdited() => $_ensure(38);

  @$pb.TagNumber(40)
  OwnExerciseRemoved get ownExerciseRemoved => $_getN(39);
  @$pb.TagNumber(40)
  set ownExerciseRemoved(OwnExerciseRemoved value) => $_setField(40, value);
  @$pb.TagNumber(40)
  $core.bool hasOwnExerciseRemoved() => $_has(39);
  @$pb.TagNumber(40)
  void clearOwnExerciseRemoved() => $_clearField(40);
  @$pb.TagNumber(40)
  OwnExerciseRemoved ensureOwnExerciseRemoved() => $_ensure(39);

  @$pb.TagNumber(41)
  MuscleGroupEdited get muscleGroupEdited => $_getN(40);
  @$pb.TagNumber(41)
  set muscleGroupEdited(MuscleGroupEdited value) => $_setField(41, value);
  @$pb.TagNumber(41)
  $core.bool hasMuscleGroupEdited() => $_has(40);
  @$pb.TagNumber(41)
  void clearMuscleGroupEdited() => $_clearField(41);
  @$pb.TagNumber(41)
  MuscleGroupEdited ensureMuscleGroupEdited() => $_ensure(40);

  @$pb.TagNumber(42)
  MuscleGroupRemoved get muscleGroupRemoved => $_getN(41);
  @$pb.TagNumber(42)
  set muscleGroupRemoved(MuscleGroupRemoved value) => $_setField(42, value);
  @$pb.TagNumber(42)
  $core.bool hasMuscleGroupRemoved() => $_has(41);
  @$pb.TagNumber(42)
  void clearMuscleGroupRemoved() => $_clearField(42);
  @$pb.TagNumber(42)
  MuscleGroupRemoved ensureMuscleGroupRemoved() => $_ensure(41);

  @$pb.TagNumber(43)
  MuscleGroupsOrdered get muscleGroupsOrdered => $_getN(42);
  @$pb.TagNumber(43)
  set muscleGroupsOrdered(MuscleGroupsOrdered value) => $_setField(43, value);
  @$pb.TagNumber(43)
  $core.bool hasMuscleGroupsOrdered() => $_has(42);
  @$pb.TagNumber(43)
  void clearMuscleGroupsOrdered() => $_clearField(43);
  @$pb.TagNumber(43)
  MuscleGroupsOrdered ensureMuscleGroupsOrdered() => $_ensure(42);
}

/// Events as sync carries them (core/src/sync.rs), zstd-compressed.
class EventBatch extends $pb.GeneratedMessage {
  factory EventBatch({
    $core.Iterable<Event>? events,
  }) {
    final result = create();
    if (events != null) result.events.addAll(events);
    return result;
  }

  EventBatch._();

  factory EventBatch.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory EventBatch.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'EventBatch',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<Event>(1, _omitFieldNames ? '' : 'events', subBuilder: Event.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EventBatch clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EventBatch copyWith(void Function(EventBatch) updates) =>
      super.copyWith((message) => updates(message as EventBatch)) as EventBatch;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static EventBatch create() => EventBatch._();
  @$core.override
  EventBatch createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static EventBatch getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<EventBatch>(create);
  static EventBatch? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<Event> get events => $_getList(0);
}

/// An EventBatch, its events left as their bytes: the same bytes on the
/// wire. A phone keeps each event as the server sent it, so one of a kind it
/// doesn't know yet reads as that kind once it does.
class RawBatch extends $pb.GeneratedMessage {
  factory RawBatch({
    $core.Iterable<$core.List<$core.int>>? events,
  }) {
    final result = create();
    if (events != null) result.events.addAll(events);
    return result;
  }

  RawBatch._();

  factory RawBatch.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RawBatch.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RawBatch',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..p<$core.List<$core.int>>(
        1, _omitFieldNames ? '' : 'events', $pb.PbFieldType.PY)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RawBatch clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RawBatch copyWith(void Function(RawBatch) updates) =>
      super.copyWith((message) => updates(message as RawBatch)) as RawBatch;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RawBatch create() => RawBatch._();
  @$core.override
  RawBatch createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RawBatch getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<RawBatch>(create);
  static RawBatch? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<$core.List<$core.int>> get events => $_getList(0);
}

/// A workout began, its id the event's: each lift's decision, in order,
/// planned when it started. Everything it needs to fold is in its own events
/// (its name and unit too), so a session partner's phone folds it from those
/// alone.
class WorkoutStarted extends $pb.GeneratedMessage {
  factory WorkoutStarted({
    $core.String? name,
    $1.WeightUnit? unit,
    $fixnum.Int64? startedAtMs,
    $core.String? templateId,
    $core.Iterable<$0.ExerciseDecision>? decisions,
    $core.String? motivation,
    $core.String? motivationBy,
    $core.String? rulesJson,
    $core.bool? doneInOrder,
  }) {
    final result = create();
    if (name != null) result.name = name;
    if (unit != null) result.unit = unit;
    if (startedAtMs != null) result.startedAtMs = startedAtMs;
    if (templateId != null) result.templateId = templateId;
    if (decisions != null) result.decisions.addAll(decisions);
    if (motivation != null) result.motivation = motivation;
    if (motivationBy != null) result.motivationBy = motivationBy;
    if (rulesJson != null) result.rulesJson = rulesJson;
    if (doneInOrder != null) result.doneInOrder = doneInOrder;
    return result;
  }

  WorkoutStarted._();

  factory WorkoutStarted.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WorkoutStarted.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WorkoutStarted',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'name')
    ..aE<$1.WeightUnit>(2, _omitFieldNames ? '' : 'unit',
        enumValues: $1.WeightUnit.values)
    ..aInt64(3, _omitFieldNames ? '' : 'startedAtMs')
    ..aOS(4, _omitFieldNames ? '' : 'templateId')
    ..pPM<$0.ExerciseDecision>(5, _omitFieldNames ? '' : 'decisions',
        subBuilder: $0.ExerciseDecision.create)
    ..aOS(6, _omitFieldNames ? '' : 'motivation')
    ..aOS(7, _omitFieldNames ? '' : 'motivationBy')
    ..aOS(8, _omitFieldNames ? '' : 'rulesJson')
    ..aOB(9, _omitFieldNames ? '' : 'doneInOrder')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutStarted clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutStarted copyWith(void Function(WorkoutStarted) updates) =>
      super.copyWith((message) => updates(message as WorkoutStarted))
          as WorkoutStarted;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WorkoutStarted create() => WorkoutStarted._();
  @$core.override
  WorkoutStarted createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WorkoutStarted getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WorkoutStarted>(create);
  static WorkoutStarted? _defaultInstance;

  /// The template's name then, or "Workout" without one.
  @$pb.TagNumber(1)
  $core.String get name => $_getSZ(0);
  @$pb.TagNumber(1)
  set name($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasName() => $_has(0);
  @$pb.TagNumber(1)
  void clearName() => $_clearField(1);

  /// The unit it was planned in.
  @$pb.TagNumber(2)
  $1.WeightUnit get unit => $_getN(1);
  @$pb.TagNumber(2)
  set unit($1.WeightUnit value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasUnit() => $_has(1);
  @$pb.TagNumber(2)
  void clearUnit() => $_clearField(2);

  @$pb.TagNumber(3)
  $fixnum.Int64 get startedAtMs => $_getI64(2);
  @$pb.TagNumber(3)
  set startedAtMs($fixnum.Int64 value) => $_setInt64(2, value);
  @$pb.TagNumber(3)
  $core.bool hasStartedAtMs() => $_has(2);
  @$pb.TagNumber(3)
  void clearStartedAtMs() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.String get templateId => $_getSZ(3);
  @$pb.TagNumber(4)
  set templateId($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasTemplateId() => $_has(3);
  @$pb.TagNumber(4)
  void clearTemplateId() => $_clearField(4);

  @$pb.TagNumber(5)
  $pb.PbList<$0.ExerciseDecision> get decisions => $_getList(4);

  /// The workout's motivational quote, as picked at the start.
  @$pb.TagNumber(6)
  $core.String get motivation => $_getSZ(5);
  @$pb.TagNumber(6)
  set motivation($core.String value) => $_setString(5, value);
  @$pb.TagNumber(6)
  $core.bool hasMotivation() => $_has(5);
  @$pb.TagNumber(6)
  void clearMotivation() => $_clearField(6);

  /// Who came up with it, by username.
  @$pb.TagNumber(7)
  $core.String get motivationBy => $_getSZ(6);
  @$pb.TagNumber(7)
  set motivationBy($core.String value) => $_setString(6, value);
  @$pb.TagNumber(7)
  $core.bool hasMotivationBy() => $_has(6);
  @$pb.TagNumber(7)
  void clearMotivationBy() => $_clearField(7);

  /// What laying its sets out reads, as that program had it
  /// (`program::Rules`, JSON); empty for the built-in rules.
  @$pb.TagNumber(8)
  $core.String get rulesJson => $_getSZ(7);
  @$pb.TagNumber(8)
  set rulesJson($core.String value) => $_setString(7, value);
  @$pb.TagNumber(8)
  $core.bool hasRulesJson() => $_has(7);
  @$pb.TagNumber(8)
  void clearRulesJson() => $_clearField(8);

  /// Its last set done is the one recorded last, whatever the clock said, and
  /// a step of finding a lift's weight adds its sets once. False for every
  /// workout started before apps read this.
  @$pb.TagNumber(9)
  $core.bool get doneInOrder => $_getBF(8);
  @$pb.TagNumber(9)
  set doneInOrder($core.bool value) => $_setBool(8, value);
  @$pb.TagNumber(9)
  $core.bool hasDoneInOrder() => $_has(8);
  @$pb.TagNumber(9)
  void clearDoneInOrder() => $_clearField(9);
}

/// A set was begun: the lift is under way.
class SetStarted extends $pb.GeneratedMessage {
  factory SetStarted({
    $core.String? workoutId,
    $core.String? proposedSetId,
    $fixnum.Int64? startedAtMs,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (proposedSetId != null) result.proposedSetId = proposedSetId;
    if (startedAtMs != null) result.startedAtMs = startedAtMs;
    return result;
  }

  SetStarted._();

  factory SetStarted.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SetStarted.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SetStarted',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'proposedSetId')
    ..aInt64(3, _omitFieldNames ? '' : 'startedAtMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetStarted clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetStarted copyWith(void Function(SetStarted) updates) =>
      super.copyWith((message) => updates(message as SetStarted)) as SetStarted;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SetStarted create() => SetStarted._();
  @$core.override
  SetStarted createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SetStarted getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SetStarted>(create);
  static SetStarted? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get proposedSetId => $_getSZ(1);
  @$pb.TagNumber(2)
  set proposedSetId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasProposedSetId() => $_has(1);
  @$pb.TagNumber(2)
  void clearProposedSetId() => $_clearField(2);

  @$pb.TagNumber(3)
  $fixnum.Int64 get startedAtMs => $_getI64(2);
  @$pb.TagNumber(3)
  set startedAtMs($fixnum.Int64 value) => $_setInt64(2, value);
  @$pb.TagNumber(3)
  $core.bool hasStartedAtMs() => $_has(2);
  @$pb.TagNumber(3)
  void clearStartedAtMs() => $_clearField(3);
}

class SetCompleted extends $pb.GeneratedMessage {
  factory SetCompleted({
    $core.String? workoutId,
    $core.String? proposedSetId,
    $core.int? actualReps,
    $core.double? actualWeight,
    $fixnum.Int64? completedAtMs,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (proposedSetId != null) result.proposedSetId = proposedSetId;
    if (actualReps != null) result.actualReps = actualReps;
    if (actualWeight != null) result.actualWeight = actualWeight;
    if (completedAtMs != null) result.completedAtMs = completedAtMs;
    return result;
  }

  SetCompleted._();

  factory SetCompleted.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SetCompleted.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SetCompleted',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'proposedSetId')
    ..aI(3, _omitFieldNames ? '' : 'actualReps')
    ..aD(4, _omitFieldNames ? '' : 'actualWeight',
        fieldType: $pb.PbFieldType.OF)
    ..aInt64(5, _omitFieldNames ? '' : 'completedAtMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetCompleted clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetCompleted copyWith(void Function(SetCompleted) updates) =>
      super.copyWith((message) => updates(message as SetCompleted))
          as SetCompleted;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SetCompleted create() => SetCompleted._();
  @$core.override
  SetCompleted createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SetCompleted getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SetCompleted>(create);
  static SetCompleted? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get proposedSetId => $_getSZ(1);
  @$pb.TagNumber(2)
  set proposedSetId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasProposedSetId() => $_has(1);
  @$pb.TagNumber(2)
  void clearProposedSetId() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get actualReps => $_getIZ(2);
  @$pb.TagNumber(3)
  set actualReps($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasActualReps() => $_has(2);
  @$pb.TagNumber(3)
  void clearActualReps() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.double get actualWeight => $_getN(3);
  @$pb.TagNumber(4)
  set actualWeight($core.double value) => $_setFloat(3, value);
  @$pb.TagNumber(4)
  $core.bool hasActualWeight() => $_has(3);
  @$pb.TagNumber(4)
  void clearActualWeight() => $_clearField(4);

  @$pb.TagNumber(5)
  $fixnum.Int64 get completedAtMs => $_getI64(4);
  @$pb.TagNumber(5)
  set completedAtMs($fixnum.Int64 value) => $_setInt64(4, value);
  @$pb.TagNumber(5)
  $core.bool hasCompletedAtMs() => $_has(4);
  @$pb.TagNumber(5)
  void clearCompletedAtMs() => $_clearField(5);
}

/// A done set's reps or weight corrected.
class SetEdited extends $pb.GeneratedMessage {
  factory SetEdited({
    $core.String? workoutId,
    $core.String? completedSetId,
    $core.int? actualReps,
    $core.double? actualWeight,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (completedSetId != null) result.completedSetId = completedSetId;
    if (actualReps != null) result.actualReps = actualReps;
    if (actualWeight != null) result.actualWeight = actualWeight;
    return result;
  }

  SetEdited._();

  factory SetEdited.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SetEdited.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SetEdited',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'completedSetId')
    ..aI(3, _omitFieldNames ? '' : 'actualReps')
    ..aD(4, _omitFieldNames ? '' : 'actualWeight',
        fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetEdited clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetEdited copyWith(void Function(SetEdited) updates) =>
      super.copyWith((message) => updates(message as SetEdited)) as SetEdited;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SetEdited create() => SetEdited._();
  @$core.override
  SetEdited createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SetEdited getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<SetEdited>(create);
  static SetEdited? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get completedSetId => $_getSZ(1);
  @$pb.TagNumber(2)
  set completedSetId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasCompletedSetId() => $_has(1);
  @$pb.TagNumber(2)
  void clearCompletedSetId() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get actualReps => $_getIZ(2);
  @$pb.TagNumber(3)
  set actualReps($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasActualReps() => $_has(2);
  @$pb.TagNumber(3)
  void clearActualReps() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.double get actualWeight => $_getN(3);
  @$pb.TagNumber(4)
  set actualWeight($core.double value) => $_setFloat(3, value);
  @$pb.TagNumber(4)
  $core.bool hasActualWeight() => $_has(3);
  @$pb.TagNumber(4)
  void clearActualWeight() => $_clearField(4);
}

/// A done set taken back.
class SetUndone extends $pb.GeneratedMessage {
  factory SetUndone({
    $core.String? workoutId,
    $core.String? completedSetId,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (completedSetId != null) result.completedSetId = completedSetId;
    return result;
  }

  SetUndone._();

  factory SetUndone.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SetUndone.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SetUndone',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'completedSetId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetUndone clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetUndone copyWith(void Function(SetUndone) updates) =>
      super.copyWith((message) => updates(message as SetUndone)) as SetUndone;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SetUndone create() => SetUndone._();
  @$core.override
  SetUndone createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SetUndone getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<SetUndone>(create);
  static SetUndone? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get completedSetId => $_getSZ(1);
  @$pb.TagNumber(2)
  set completedSetId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasCompletedSetId() => $_has(1);
  @$pb.TagNumber(2)
  void clearCompletedSetId() => $_clearField(2);
}

/// The ramp's question after a full rung: how many more reps were left, or a
/// jump in pounds to take instead.
class RungAnswered extends $pb.GeneratedMessage {
  factory RungAnswered({
    $core.String? workoutId,
    $core.String? proposedSetId,
    $0.RepsLeft? repsLeft,
    $core.double? jumpLb,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (proposedSetId != null) result.proposedSetId = proposedSetId;
    if (repsLeft != null) result.repsLeft = repsLeft;
    if (jumpLb != null) result.jumpLb = jumpLb;
    return result;
  }

  RungAnswered._();

  factory RungAnswered.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RungAnswered.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RungAnswered',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'proposedSetId')
    ..aE<$0.RepsLeft>(3, _omitFieldNames ? '' : 'repsLeft',
        enumValues: $0.RepsLeft.values)
    ..aD(4, _omitFieldNames ? '' : 'jumpLb', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RungAnswered clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RungAnswered copyWith(void Function(RungAnswered) updates) =>
      super.copyWith((message) => updates(message as RungAnswered))
          as RungAnswered;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RungAnswered create() => RungAnswered._();
  @$core.override
  RungAnswered createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RungAnswered getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RungAnswered>(create);
  static RungAnswered? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get proposedSetId => $_getSZ(1);
  @$pb.TagNumber(2)
  set proposedSetId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasProposedSetId() => $_has(1);
  @$pb.TagNumber(2)
  void clearProposedSetId() => $_clearField(2);

  @$pb.TagNumber(3)
  $0.RepsLeft get repsLeft => $_getN(2);
  @$pb.TagNumber(3)
  set repsLeft($0.RepsLeft value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasRepsLeft() => $_has(2);
  @$pb.TagNumber(3)
  void clearRepsLeft() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.double get jumpLb => $_getN(3);
  @$pb.TagNumber(4)
  set jumpLb($core.double value) => $_setFloat(3, value);
  @$pb.TagNumber(4)
  $core.bool hasJumpLb() => $_has(3);
  @$pb.TagNumber(4)
  void clearJumpLb() => $_clearField(4);
}

/// The reps left in the tank after a set, recorded on the done set. Only apps
/// before 26.51.8 asked.
class EffortAnswered extends $pb.GeneratedMessage {
  factory EffortAnswered({
    $core.String? workoutId,
    $core.String? proposedSetId,
    $0.RepsLeft? repsLeft,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (proposedSetId != null) result.proposedSetId = proposedSetId;
    if (repsLeft != null) result.repsLeft = repsLeft;
    return result;
  }

  EffortAnswered._();

  factory EffortAnswered.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory EffortAnswered.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'EffortAnswered',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'proposedSetId')
    ..aE<$0.RepsLeft>(3, _omitFieldNames ? '' : 'repsLeft',
        enumValues: $0.RepsLeft.values)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EffortAnswered clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EffortAnswered copyWith(void Function(EffortAnswered) updates) =>
      super.copyWith((message) => updates(message as EffortAnswered))
          as EffortAnswered;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static EffortAnswered create() => EffortAnswered._();
  @$core.override
  EffortAnswered createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static EffortAnswered getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<EffortAnswered>(create);
  static EffortAnswered? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get proposedSetId => $_getSZ(1);
  @$pb.TagNumber(2)
  set proposedSetId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasProposedSetId() => $_has(1);
  @$pb.TagNumber(2)
  void clearProposedSetId() => $_clearField(2);

  @$pb.TagNumber(3)
  $0.RepsLeft get repsLeft => $_getN(2);
  @$pb.TagNumber(3)
  set repsLeft($0.RepsLeft value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasRepsLeft() => $_has(2);
  @$pb.TagNumber(3)
  void clearRepsLeft() => $_clearField(3);
}

/// How the person said a lift went, once its sets were done with every rep
/// hit. The last one said before the workout ended counts.
class LiftAnswered extends $pb.GeneratedMessage {
  factory LiftAnswered({
    $core.String? workoutId,
    $core.String? exercise,
    $0.LiftAnswer? answer,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (exercise != null) result.exercise = exercise;
    if (answer != null) result.answer = answer;
    return result;
  }

  LiftAnswered._();

  factory LiftAnswered.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory LiftAnswered.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'LiftAnswered',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'exercise')
    ..aE<$0.LiftAnswer>(3, _omitFieldNames ? '' : 'answer',
        enumValues: $0.LiftAnswer.values)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiftAnswered clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiftAnswered copyWith(void Function(LiftAnswered) updates) =>
      super.copyWith((message) => updates(message as LiftAnswered))
          as LiftAnswered;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static LiftAnswered create() => LiftAnswered._();
  @$core.override
  LiftAnswered createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static LiftAnswered getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<LiftAnswered>(create);
  static LiftAnswered? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get exercise => $_getSZ(1);
  @$pb.TagNumber(2)
  set exercise($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasExercise() => $_has(1);
  @$pb.TagNumber(2)
  void clearExercise() => $_clearField(2);

  @$pb.TagNumber(3)
  $0.LiftAnswer get answer => $_getN(2);
  @$pb.TagNumber(3)
  set answer($0.LiftAnswer value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasAnswer() => $_has(2);
  @$pb.TagNumber(3)
  void clearAnswer() => $_clearField(3);
}

class WarmupsSkipped extends $pb.GeneratedMessage {
  factory WarmupsSkipped({
    $core.String? workoutId,
    $core.String? exercise,
    $core.String? proposedSetId,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (exercise != null) result.exercise = exercise;
    if (proposedSetId != null) result.proposedSetId = proposedSetId;
    return result;
  }

  WarmupsSkipped._();

  factory WarmupsSkipped.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WarmupsSkipped.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WarmupsSkipped',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'exercise')
    ..aOS(3, _omitFieldNames ? '' : 'proposedSetId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WarmupsSkipped clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WarmupsSkipped copyWith(void Function(WarmupsSkipped) updates) =>
      super.copyWith((message) => updates(message as WarmupsSkipped))
          as WarmupsSkipped;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WarmupsSkipped create() => WarmupsSkipped._();
  @$core.override
  WarmupsSkipped createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WarmupsSkipped getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WarmupsSkipped>(create);
  static WarmupsSkipped? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get exercise => $_getSZ(1);
  @$pb.TagNumber(2)
  set exercise($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasExercise() => $_has(1);
  @$pb.TagNumber(2)
  void clearExercise() => $_clearField(2);

  /// The one warmup skipped; empty for every undone warmup of the exercise.
  @$pb.TagNumber(3)
  $core.String get proposedSetId => $_getSZ(2);
  @$pb.TagNumber(3)
  set proposedSetId($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasProposedSetId() => $_has(2);
  @$pb.TagNumber(3)
  void clearProposedSetId() => $_clearField(3);
}

/// Lifts added to a workout under way, each planned when added, in order.
class ExercisesAdded extends $pb.GeneratedMessage {
  factory ExercisesAdded({
    $core.String? workoutId,
    $core.Iterable<$0.ExerciseDecision>? decisions,
    $core.Iterable<$core.String>? definitionsJson,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (decisions != null) result.decisions.addAll(decisions);
    if (definitionsJson != null) result.definitionsJson.addAll(definitionsJson);
    return result;
  }

  ExercisesAdded._();

  factory ExercisesAdded.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ExercisesAdded.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ExercisesAdded',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..pPM<$0.ExerciseDecision>(2, _omitFieldNames ? '' : 'decisions',
        subBuilder: $0.ExerciseDecision.create)
    ..pPS(3, _omitFieldNames ? '' : 'definitionsJson')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExercisesAdded clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExercisesAdded copyWith(void Function(ExercisesAdded) updates) =>
      super.copyWith((message) => updates(message as ExercisesAdded))
          as ExercisesAdded;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ExercisesAdded create() => ExercisesAdded._();
  @$core.override
  ExercisesAdded createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ExercisesAdded getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ExercisesAdded>(create);
  static ExercisesAdded? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<$0.ExerciseDecision> get decisions => $_getList(1);

  /// The added lifts as the program defined them (`program::ExerciseDef`,
  /// JSON each), for laying them out.
  @$pb.TagNumber(3)
  $pb.PbList<$core.String> get definitionsJson => $_getList(2);
}

/// A lift's weight (pounds) and reps changed by hand mid-workout.
class ExerciseAdjusted extends $pb.GeneratedMessage {
  factory ExerciseAdjusted({
    $core.String? workoutId,
    $core.String? exercise,
    $core.double? workingWeight,
    $core.int? targetReps,
    $core.int? sets,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (exercise != null) result.exercise = exercise;
    if (workingWeight != null) result.workingWeight = workingWeight;
    if (targetReps != null) result.targetReps = targetReps;
    if (sets != null) result.sets = sets;
    return result;
  }

  ExerciseAdjusted._();

  factory ExerciseAdjusted.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ExerciseAdjusted.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ExerciseAdjusted',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'exercise')
    ..aD(3, _omitFieldNames ? '' : 'workingWeight',
        fieldType: $pb.PbFieldType.OF)
    ..aI(4, _omitFieldNames ? '' : 'targetReps')
    ..aI(5, _omitFieldNames ? '' : 'sets')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseAdjusted clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseAdjusted copyWith(void Function(ExerciseAdjusted) updates) =>
      super.copyWith((message) => updates(message as ExerciseAdjusted))
          as ExerciseAdjusted;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ExerciseAdjusted create() => ExerciseAdjusted._();
  @$core.override
  ExerciseAdjusted createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ExerciseAdjusted getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ExerciseAdjusted>(create);
  static ExerciseAdjusted? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get exercise => $_getSZ(1);
  @$pb.TagNumber(2)
  set exercise($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasExercise() => $_has(1);
  @$pb.TagNumber(2)
  void clearExercise() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.double get workingWeight => $_getN(2);
  @$pb.TagNumber(3)
  set workingWeight($core.double value) => $_setFloat(2, value);
  @$pb.TagNumber(3)
  $core.bool hasWorkingWeight() => $_has(2);
  @$pb.TagNumber(3)
  void clearWorkingWeight() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get targetReps => $_getIZ(3);
  @$pb.TagNumber(4)
  set targetReps($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasTargetReps() => $_has(3);
  @$pb.TagNumber(4)
  void clearTargetReps() => $_clearField(4);

  /// How many working sets the exercise has from here on; 0 leaves them.
  @$pb.TagNumber(5)
  $core.int get sets => $_getIZ(4);
  @$pb.TagNumber(5)
  set sets($core.int value) => $_setSignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasSets() => $_has(4);
  @$pb.TagNumber(5)
  void clearSets() => $_clearField(5);
}

class ExerciseRemoved extends $pb.GeneratedMessage {
  factory ExerciseRemoved({
    $core.String? workoutId,
    $core.String? exercise,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (exercise != null) result.exercise = exercise;
    return result;
  }

  ExerciseRemoved._();

  factory ExerciseRemoved.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ExerciseRemoved.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ExerciseRemoved',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'exercise')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseRemoved clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseRemoved copyWith(void Function(ExerciseRemoved) updates) =>
      super.copyWith((message) => updates(message as ExerciseRemoved))
          as ExerciseRemoved;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ExerciseRemoved create() => ExerciseRemoved._();
  @$core.override
  ExerciseRemoved createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ExerciseRemoved getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ExerciseRemoved>(create);
  static ExerciseRemoved? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get exercise => $_getSZ(1);
  @$pb.TagNumber(2)
  set exercise($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasExercise() => $_has(1);
  @$pb.TagNumber(2)
  void clearExercise() => $_clearField(2);
}

class ExercisesReordered extends $pb.GeneratedMessage {
  factory ExercisesReordered({
    $core.String? workoutId,
    $core.Iterable<$core.String>? exercises,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (exercises != null) result.exercises.addAll(exercises);
    return result;
  }

  ExercisesReordered._();

  factory ExercisesReordered.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ExercisesReordered.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ExercisesReordered',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..pPS(2, _omitFieldNames ? '' : 'exercises')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExercisesReordered clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExercisesReordered copyWith(void Function(ExercisesReordered) updates) =>
      super.copyWith((message) => updates(message as ExercisesReordered))
          as ExercisesReordered;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ExercisesReordered create() => ExercisesReordered._();
  @$core.override
  ExercisesReordered createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ExercisesReordered getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ExercisesReordered>(create);
  static ExercisesReordered? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<$core.String> get exercises => $_getList(1);
}

/// The multiplayer session a workout was trained in.
class SessionSet extends $pb.GeneratedMessage {
  factory SessionSet({
    $core.String? workoutId,
    $core.String? sessionId,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (sessionId != null) result.sessionId = sessionId;
    return result;
  }

  SessionSet._();

  factory SessionSet.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SessionSet.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SessionSet',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'sessionId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SessionSet clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SessionSet copyWith(void Function(SessionSet) updates) =>
      super.copyWith((message) => updates(message as SessionSet)) as SessionSet;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SessionSet create() => SessionSet._();
  @$core.override
  SessionSet createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SessionSet getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SessionSet>(create);
  static SessionSet? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get sessionId => $_getSZ(1);
  @$pb.TagNumber(2)
  set sessionId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSessionId() => $_has(1);
  @$pb.TagNumber(2)
  void clearSessionId() => $_clearField(2);
}

class WorkoutEnded extends $pb.GeneratedMessage {
  factory WorkoutEnded({
    $core.String? workoutId,
    $fixnum.Int64? endedAtMs,
    $core.int? rating,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (endedAtMs != null) result.endedAtMs = endedAtMs;
    if (rating != null) result.rating = rating;
    return result;
  }

  WorkoutEnded._();

  factory WorkoutEnded.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WorkoutEnded.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WorkoutEnded',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aInt64(2, _omitFieldNames ? '' : 'endedAtMs')
    ..aI(3, _omitFieldNames ? '' : 'rating')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutEnded clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutEnded copyWith(void Function(WorkoutEnded) updates) =>
      super.copyWith((message) => updates(message as WorkoutEnded))
          as WorkoutEnded;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WorkoutEnded create() => WorkoutEnded._();
  @$core.override
  WorkoutEnded createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WorkoutEnded getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WorkoutEnded>(create);
  static WorkoutEnded? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $fixnum.Int64 get endedAtMs => $_getI64(1);
  @$pb.TagNumber(2)
  set endedAtMs($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasEndedAtMs() => $_has(1);
  @$pb.TagNumber(2)
  void clearEndedAtMs() => $_clearField(2);

  /// How it went, 0 to 4, as said when it was saved; none when not said.
  @$pb.TagNumber(3)
  $core.int get rating => $_getIZ(2);
  @$pb.TagNumber(3)
  set rating($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasRating() => $_has(2);
  @$pb.TagNumber(3)
  void clearRating() => $_clearField(3);
}

/// A finished workout's heart rate, whole: every reading, in time order,
/// replacing any recorded before. The first reading's time, the gap to each
/// reading after it, and each reading's bpm as its change from the one before
/// (the first's from 0): small numbers, about two bytes a reading.
class HeartRateRecorded extends $pb.GeneratedMessage {
  factory HeartRateRecorded({
    $core.String? workoutId,
    $fixnum.Int64? startMs,
    $core.Iterable<$core.int>? gapsMs,
    $core.Iterable<$core.int>? bpmChanges,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (startMs != null) result.startMs = startMs;
    if (gapsMs != null) result.gapsMs.addAll(gapsMs);
    if (bpmChanges != null) result.bpmChanges.addAll(bpmChanges);
    return result;
  }

  HeartRateRecorded._();

  factory HeartRateRecorded.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory HeartRateRecorded.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'HeartRateRecorded',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aInt64(2, _omitFieldNames ? '' : 'startMs')
    ..p<$core.int>(3, _omitFieldNames ? '' : 'gapsMs', $pb.PbFieldType.KU3)
    ..p<$core.int>(4, _omitFieldNames ? '' : 'bpmChanges', $pb.PbFieldType.KS3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  HeartRateRecorded clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  HeartRateRecorded copyWith(void Function(HeartRateRecorded) updates) =>
      super.copyWith((message) => updates(message as HeartRateRecorded))
          as HeartRateRecorded;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static HeartRateRecorded create() => HeartRateRecorded._();
  @$core.override
  HeartRateRecorded createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static HeartRateRecorded getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<HeartRateRecorded>(create);
  static HeartRateRecorded? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $fixnum.Int64 get startMs => $_getI64(1);
  @$pb.TagNumber(2)
  set startMs($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasStartMs() => $_has(1);
  @$pb.TagNumber(2)
  void clearStartMs() => $_clearField(2);

  @$pb.TagNumber(3)
  $pb.PbList<$core.int> get gapsMs => $_getList(2);

  @$pb.TagNumber(4)
  $pb.PbList<$core.int> get bpmChanges => $_getList(3);
}

/// A workout thrown away, under way or finished: it is gone from the account,
/// as if it never happened. Its events stay in the history.
class WorkoutDiscarded extends $pb.GeneratedMessage {
  factory WorkoutDiscarded({
    $core.String? workoutId,
    $core.String? author,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (author != null) result.author = author;
    return result;
  }

  WorkoutDiscarded._();

  factory WorkoutDiscarded.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WorkoutDiscarded.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WorkoutDiscarded',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'author')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutDiscarded clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutDiscarded copyWith(void Function(WorkoutDiscarded) updates) =>
      super.copyWith((message) => updates(message as WorkoutDiscarded))
          as WorkoutDiscarded;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WorkoutDiscarded create() => WorkoutDiscarded._();
  @$core.override
  WorkoutDiscarded createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WorkoutDiscarded getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WorkoutDiscarded>(create);
  static WorkoutDiscarded? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  /// Who threw it away when it wasn't the person: `person:<name>` for a
  /// change someone sent them that they accepted. Empty: the person.
  @$pb.TagNumber(2)
  $core.String get author => $_getSZ(1);
  @$pb.TagNumber(2)
  set author($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasAuthor() => $_has(1);
  @$pb.TagNumber(2)
  void clearAuthor() => $_clearField(2);
}

/// A finished workout's end moved: a correction, for one left running long
/// after its training. Its heart rate after the new end goes with it.
class WorkoutEndMoved extends $pb.GeneratedMessage {
  factory WorkoutEndMoved({
    $core.String? workoutId,
    $fixnum.Int64? endedAtMs,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (endedAtMs != null) result.endedAtMs = endedAtMs;
    return result;
  }

  WorkoutEndMoved._();

  factory WorkoutEndMoved.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WorkoutEndMoved.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WorkoutEndMoved',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aInt64(2, _omitFieldNames ? '' : 'endedAtMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutEndMoved clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutEndMoved copyWith(void Function(WorkoutEndMoved) updates) =>
      super.copyWith((message) => updates(message as WorkoutEndMoved))
          as WorkoutEndMoved;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WorkoutEndMoved create() => WorkoutEndMoved._();
  @$core.override
  WorkoutEndMoved createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WorkoutEndMoved getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WorkoutEndMoved>(create);
  static WorkoutEndMoved? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $fixnum.Int64 get endedAtMs => $_getI64(1);
  @$pb.TagNumber(2)
  set endedAtMs($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasEndedAtMs() => $_has(1);
  @$pb.TagNumber(2)
  void clearEndedAtMs() => $_clearField(2);
}

/// A note written during a workout, or one changed: `note_id` is the event's
/// own for a new note, another's to replace its text (empty text removes it).
/// A new one was written at the event's time; `set_id` is the proposed set it
/// is about ("" for the whole workout). `draft`: written but not submitted,
/// kept to go back to; a change without it submits it.
class WorkoutNoted extends $pb.GeneratedMessage {
  factory WorkoutNoted({
    $core.String? workoutId,
    $core.String? noteId,
    $core.String? text,
    $core.String? setId,
    $core.bool? draft,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (noteId != null) result.noteId = noteId;
    if (text != null) result.text = text;
    if (setId != null) result.setId = setId;
    if (draft != null) result.draft = draft;
    return result;
  }

  WorkoutNoted._();

  factory WorkoutNoted.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WorkoutNoted.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WorkoutNoted',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'noteId')
    ..aOS(3, _omitFieldNames ? '' : 'text')
    ..aOS(4, _omitFieldNames ? '' : 'setId')
    ..aOB(5, _omitFieldNames ? '' : 'draft')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutNoted clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutNoted copyWith(void Function(WorkoutNoted) updates) =>
      super.copyWith((message) => updates(message as WorkoutNoted))
          as WorkoutNoted;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WorkoutNoted create() => WorkoutNoted._();
  @$core.override
  WorkoutNoted createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WorkoutNoted getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WorkoutNoted>(create);
  static WorkoutNoted? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get noteId => $_getSZ(1);
  @$pb.TagNumber(2)
  set noteId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasNoteId() => $_has(1);
  @$pb.TagNumber(2)
  void clearNoteId() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get text => $_getSZ(2);
  @$pb.TagNumber(3)
  set text($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasText() => $_has(2);
  @$pb.TagNumber(3)
  void clearText() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.String get setId => $_getSZ(3);
  @$pb.TagNumber(4)
  set setId($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasSetId() => $_has(3);
  @$pb.TagNumber(4)
  void clearSetId() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.bool get draft => $_getBF(4);
  @$pb.TagNumber(5)
  set draft($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasDraft() => $_has(4);
  @$pb.TagNumber(5)
  void clearDraft() => $_clearField(5);
}

/// Undone sets of a workout under way changed one by one: what a change leaves
/// out stays. A rest given for a done set is the rest after it.
class SetsPlanned extends $pb.GeneratedMessage {
  factory SetsPlanned({
    $core.String? workoutId,
    $core.Iterable<SetPlanned>? sets,
    $core.Iterable<$0.LiftWeight>? lifts,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (sets != null) result.sets.addAll(sets);
    if (lifts != null) result.lifts.addAll(lifts);
    return result;
  }

  SetsPlanned._();

  factory SetsPlanned.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SetsPlanned.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SetsPlanned',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..pPM<SetPlanned>(2, _omitFieldNames ? '' : 'sets',
        subBuilder: SetPlanned.create)
    ..pPM<$0.LiftWeight>(3, _omitFieldNames ? '' : 'lifts',
        subBuilder: $0.LiftWeight.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetsPlanned clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetsPlanned copyWith(void Function(SetsPlanned) updates) =>
      super.copyWith((message) => updates(message as SetsPlanned))
          as SetsPlanned;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SetsPlanned create() => SetsPlanned._();
  @$core.override
  SetsPlanned createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SetsPlanned getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SetsPlanned>(create);
  static SetsPlanned? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<SetPlanned> get sets => $_getList(1);

  /// PlanSetsRequest.lifts.
  @$pb.TagNumber(3)
  $pb.PbList<$0.LiftWeight> get lifts => $_getList(2);
}

/// One set's changes, by the proposed set's id.
class SetPlanned extends $pb.GeneratedMessage {
  factory SetPlanned({
    $core.String? proposedSetId,
    $core.double? targetWeight,
    $core.int? targetReps,
    $core.int? restSeconds,
    $core.bool? amrap,
    $core.String? tempo,
    $core.bool? skipped,
    $core.bool? cancelled,
    $0.Measure? measure,
    $core.int? everySeconds,
    $core.int? repMs,
    $0.SetStyle? style,
  }) {
    final result = create();
    if (proposedSetId != null) result.proposedSetId = proposedSetId;
    if (targetWeight != null) result.targetWeight = targetWeight;
    if (targetReps != null) result.targetReps = targetReps;
    if (restSeconds != null) result.restSeconds = restSeconds;
    if (amrap != null) result.amrap = amrap;
    if (tempo != null) result.tempo = tempo;
    if (skipped != null) result.skipped = skipped;
    if (cancelled != null) result.cancelled = cancelled;
    if (measure != null) result.measure = measure;
    if (everySeconds != null) result.everySeconds = everySeconds;
    if (repMs != null) result.repMs = repMs;
    if (style != null) result.style = style;
    return result;
  }

  SetPlanned._();

  factory SetPlanned.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SetPlanned.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SetPlanned',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'proposedSetId')
    ..aD(2, _omitFieldNames ? '' : 'targetWeight',
        fieldType: $pb.PbFieldType.OF)
    ..aI(3, _omitFieldNames ? '' : 'targetReps')
    ..aI(4, _omitFieldNames ? '' : 'restSeconds')
    ..aOB(5, _omitFieldNames ? '' : 'amrap')
    ..aOS(6, _omitFieldNames ? '' : 'tempo')
    ..aOB(7, _omitFieldNames ? '' : 'skipped')
    ..aOB(8, _omitFieldNames ? '' : 'cancelled')
    ..aE<$0.Measure>(9, _omitFieldNames ? '' : 'measure',
        enumValues: $0.Measure.values)
    ..aI(10, _omitFieldNames ? '' : 'everySeconds')
    ..aI(11, _omitFieldNames ? '' : 'repMs')
    ..aE<$0.SetStyle>(12, _omitFieldNames ? '' : 'style',
        enumValues: $0.SetStyle.values)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetPlanned clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetPlanned copyWith(void Function(SetPlanned) updates) =>
      super.copyWith((message) => updates(message as SetPlanned)) as SetPlanned;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SetPlanned create() => SetPlanned._();
  @$core.override
  SetPlanned createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SetPlanned getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SetPlanned>(create);
  static SetPlanned? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get proposedSetId => $_getSZ(0);
  @$pb.TagNumber(1)
  set proposedSetId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasProposedSetId() => $_has(0);
  @$pb.TagNumber(1)
  void clearProposedSetId() => $_clearField(1);

  /// Pounds.
  @$pb.TagNumber(2)
  $core.double get targetWeight => $_getN(1);
  @$pb.TagNumber(2)
  set targetWeight($core.double value) => $_setFloat(1, value);
  @$pb.TagNumber(2)
  $core.bool hasTargetWeight() => $_has(1);
  @$pb.TagNumber(2)
  void clearTargetWeight() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get targetReps => $_getIZ(2);
  @$pb.TagNumber(3)
  set targetReps($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasTargetReps() => $_has(2);
  @$pb.TagNumber(3)
  void clearTargetReps() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get restSeconds => $_getIZ(3);
  @$pb.TagNumber(4)
  set restSeconds($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasRestSeconds() => $_has(3);
  @$pb.TagNumber(4)
  void clearRestSeconds() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.bool get amrap => $_getBF(4);
  @$pb.TagNumber(5)
  set amrap($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasAmrap() => $_has(4);
  @$pb.TagNumber(5)
  void clearAmrap() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.String get tempo => $_getSZ(5);
  @$pb.TagNumber(6)
  set tempo($core.String value) => $_setString(5, value);
  @$pb.TagNumber(6)
  $core.bool hasTempo() => $_has(5);
  @$pb.TagNumber(6)
  void clearTempo() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.bool get skipped => $_getBF(6);
  @$pb.TagNumber(7)
  set skipped($core.bool value) => $_setBool(6, value);
  @$pb.TagNumber(7)
  $core.bool hasSkipped() => $_has(6);
  @$pb.TagNumber(7)
  void clearSkipped() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.bool get cancelled => $_getBF(7);
  @$pb.TagNumber(8)
  set cancelled($core.bool value) => $_setBool(7, value);
  @$pb.TagNumber(8)
  $core.bool hasCancelled() => $_has(7);
  @$pb.TagNumber(8)
  void clearCancelled() => $_clearField(8);

  @$pb.TagNumber(9)
  $0.Measure get measure => $_getN(8);
  @$pb.TagNumber(9)
  set measure($0.Measure value) => $_setField(9, value);
  @$pb.TagNumber(9)
  $core.bool hasMeasure() => $_has(8);
  @$pb.TagNumber(9)
  void clearMeasure() => $_clearField(9);

  @$pb.TagNumber(10)
  $core.int get everySeconds => $_getIZ(9);
  @$pb.TagNumber(10)
  set everySeconds($core.int value) => $_setSignedInt32(9, value);
  @$pb.TagNumber(10)
  $core.bool hasEverySeconds() => $_has(9);
  @$pb.TagNumber(10)
  void clearEverySeconds() => $_clearField(10);

  @$pb.TagNumber(11)
  $core.int get repMs => $_getIZ(10);
  @$pb.TagNumber(11)
  set repMs($core.int value) => $_setSignedInt32(10, value);
  @$pb.TagNumber(11)
  $core.bool hasRepMs() => $_has(10);
  @$pb.TagNumber(11)
  void clearRepMs() => $_clearField(11);

  @$pb.TagNumber(12)
  $0.SetStyle get style => $_getN(11);
  @$pb.TagNumber(12)
  set style($0.SetStyle value) => $_setField(12, value);
  @$pb.TagNumber(12)
  $core.bool hasStyle() => $_has(11);
  @$pb.TagNumber(12)
  void clearStyle() => $_clearField(12);
}

/// Lifts of a workout under way made one group (superset, circuit): their
/// undone sets alternate. `rest_seconds` ends the last lift's round (0: its
/// own rest); the others' end on the program's transition rest.
class ExercisesGrouped extends $pb.GeneratedMessage {
  factory ExercisesGrouped({
    $core.String? workoutId,
    $core.Iterable<$core.String>? exercises,
    $core.int? restSeconds,
    $core.bool? setsToCome,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (exercises != null) result.exercises.addAll(exercises);
    if (restSeconds != null) result.restSeconds = restSeconds;
    if (setsToCome != null) result.setsToCome = setsToCome;
    return result;
  }

  ExercisesGrouped._();

  factory ExercisesGrouped.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ExercisesGrouped.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ExercisesGrouped',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..pPS(2, _omitFieldNames ? '' : 'exercises')
    ..aI(3, _omitFieldNames ? '' : 'restSeconds')
    ..aOB(4, _omitFieldNames ? '' : 'setsToCome')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExercisesGrouped clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExercisesGrouped copyWith(void Function(ExercisesGrouped) updates) =>
      super.copyWith((message) => updates(message as ExercisesGrouped))
          as ExercisesGrouped;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ExercisesGrouped create() => ExercisesGrouped._();
  @$core.override
  ExercisesGrouped createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ExercisesGrouped getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ExercisesGrouped>(create);
  static ExercisesGrouped? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<$core.String> get exercises => $_getList(1);

  @$pb.TagNumber(3)
  $core.int get restSeconds => $_getIZ(2);
  @$pb.TagNumber(3)
  set restSeconds($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasRestSeconds() => $_has(2);
  @$pb.TagNumber(3)
  void clearRestSeconds() => $_clearField(3);

  /// A lift still finding its weight has the sets that follow in the group
  /// too. Unset by apps before 26.52.5: those sets came after the group's.
  @$pb.TagNumber(4)
  $core.bool get setsToCome => $_getBF(3);
  @$pb.TagNumber(4)
  set setsToCome($core.bool value) => $_setBool(3, value);
  @$pb.TagNumber(4)
  $core.bool hasSetsToCome() => $_has(3);
  @$pb.TagNumber(4)
  void clearSetsToCome() => $_clearField(4);
}

/// Lifts of a workout under way taken out of their groups.
class ExercisesUngrouped extends $pb.GeneratedMessage {
  factory ExercisesUngrouped({
    $core.String? workoutId,
    $core.Iterable<$core.String>? exercises,
    $core.bool? setsToCome,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (exercises != null) result.exercises.addAll(exercises);
    if (setsToCome != null) result.setsToCome = setsToCome;
    return result;
  }

  ExercisesUngrouped._();

  factory ExercisesUngrouped.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ExercisesUngrouped.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ExercisesUngrouped',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..pPS(2, _omitFieldNames ? '' : 'exercises')
    ..aOB(3, _omitFieldNames ? '' : 'setsToCome')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExercisesUngrouped clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExercisesUngrouped copyWith(void Function(ExercisesUngrouped) updates) =>
      super.copyWith((message) => updates(message as ExercisesUngrouped))
          as ExercisesUngrouped;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ExercisesUngrouped create() => ExercisesUngrouped._();
  @$core.override
  ExercisesUngrouped createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ExercisesUngrouped getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ExercisesUngrouped>(create);
  static ExercisesUngrouped? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<$core.String> get exercises => $_getList(1);

  /// As `ExercisesGrouped.sets_to_come`: out of it too.
  @$pb.TagNumber(3)
  $core.bool get setsToCome => $_getBF(2);
  @$pb.TagNumber(3)
  set setsToCome($core.bool value) => $_setBool(2, value);
  @$pb.TagNumber(3)
  $core.bool hasSetsToCome() => $_has(2);
  @$pb.TagNumber(3)
  void clearSetsToCome() => $_clearField(3);
}

/// A change to the workout under way taken back, whole: the workout is as its
/// other events alone make it. When one of those no longer applies without it
/// (a set it added was done or changed since), or it isn't among them, this
/// changes nothing. What the change kept in the programme is put back by a
/// ProgramSet beside this.
class ChangeReverted extends $pb.GeneratedMessage {
  factory ChangeReverted({
    $core.String? workoutId,
    $core.Iterable<$core.String>? eventIds,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (eventIds != null) result.eventIds.addAll(eventIds);
    return result;
  }

  ChangeReverted._();

  factory ChangeReverted.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ChangeReverted.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ChangeReverted',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..pPS(2, _omitFieldNames ? '' : 'eventIds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeReverted clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeReverted copyWith(void Function(ChangeReverted) updates) =>
      super.copyWith((message) => updates(message as ChangeReverted))
          as ChangeReverted;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ChangeReverted create() => ChangeReverted._();
  @$core.override
  ChangeReverted createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ChangeReverted getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ChangeReverted>(create);
  static ChangeReverted? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  /// Every event the change was recorded as.
  @$pb.TagNumber(2)
  $pb.PbList<$core.String> get eventIds => $_getList(1);
}

/// The account's program, whole, as validated when it was set: every exercise,
/// workout, progression and number the planner reads. The latest one plans;
/// workouts started under an earlier one keep it.
class ProgramSet extends $pb.GeneratedMessage {
  factory ProgramSet({
    $core.String? programJson,
    $core.String? author,
    $core.String? note,
  }) {
    final result = create();
    if (programJson != null) result.programJson = programJson;
    if (author != null) result.author = author;
    if (note != null) result.note = note;
    return result;
  }

  ProgramSet._();

  factory ProgramSet.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ProgramSet.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ProgramSet',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'programJson')
    ..aOS(2, _omitFieldNames ? '' : 'author')
    ..aOS(3, _omitFieldNames ? '' : 'note')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProgramSet clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProgramSet copyWith(void Function(ProgramSet) updates) =>
      super.copyWith((message) => updates(message as ProgramSet)) as ProgramSet;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ProgramSet create() => ProgramSet._();
  @$core.override
  ProgramSet createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ProgramSet getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ProgramSet>(create);
  static ProgramSet? _defaultInstance;

  /// The program document (`program::Program`), JSON.
  @$pb.TagNumber(1)
  $core.String get programJson => $_getSZ(0);
  @$pb.TagNumber(1)
  set programJson($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasProgramJson() => $_has(0);
  @$pb.TagNumber(1)
  void clearProgramJson() => $_clearField(1);

  /// Who set it: `app`, `builtin`, `person:<name>` for a change they sent
  /// (their own assistant's too), or `mcp:<client>`, an assistant's from
  /// before its changes waited for a yes.
  @$pb.TagNumber(2)
  $core.String get author => $_getSZ(1);
  @$pb.TagNumber(2)
  set author($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasAuthor() => $_has(1);
  @$pb.TagNumber(2)
  void clearAuthor() => $_clearField(2);

  /// Their one line on why.
  @$pb.TagNumber(3)
  $core.String get note => $_getSZ(2);
  @$pb.TagNumber(3)
  set note($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasNote() => $_has(2);
  @$pb.TagNumber(3)
  void clearNote() => $_clearField(3);
}

/// The workout as given: in its place when the program has its id, at the
/// end when not.
class ProgramEdited_SaveWorkout extends $pb.GeneratedMessage {
  factory ProgramEdited_SaveWorkout({
    $core.String? workoutJson,
  }) {
    final result = create();
    if (workoutJson != null) result.workoutJson = workoutJson;
    return result;
  }

  ProgramEdited_SaveWorkout._();

  factory ProgramEdited_SaveWorkout.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ProgramEdited_SaveWorkout.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ProgramEdited.SaveWorkout',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutJson')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProgramEdited_SaveWorkout clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProgramEdited_SaveWorkout copyWith(
          void Function(ProgramEdited_SaveWorkout) updates) =>
      super.copyWith((message) => updates(message as ProgramEdited_SaveWorkout))
          as ProgramEdited_SaveWorkout;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ProgramEdited_SaveWorkout create() => ProgramEdited_SaveWorkout._();
  @$core.override
  ProgramEdited_SaveWorkout createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ProgramEdited_SaveWorkout getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ProgramEdited_SaveWorkout>(create);
  static ProgramEdited_SaveWorkout? _defaultInstance;

  /// `program::WorkoutDef`, JSON.
  @$pb.TagNumber(1)
  $core.String get workoutJson => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutJson($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutJson() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutJson() => $_clearField(1);
}

class ProgramEdited_DeleteWorkout extends $pb.GeneratedMessage {
  factory ProgramEdited_DeleteWorkout({
    $core.String? workoutId,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    return result;
  }

  ProgramEdited_DeleteWorkout._();

  factory ProgramEdited_DeleteWorkout.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ProgramEdited_DeleteWorkout.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ProgramEdited.DeleteWorkout',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProgramEdited_DeleteWorkout clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProgramEdited_DeleteWorkout copyWith(
          void Function(ProgramEdited_DeleteWorkout) updates) =>
      super.copyWith(
              (message) => updates(message as ProgramEdited_DeleteWorkout))
          as ProgramEdited_DeleteWorkout;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ProgramEdited_DeleteWorkout create() =>
      ProgramEdited_DeleteWorkout._();
  @$core.override
  ProgramEdited_DeleteWorkout createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ProgramEdited_DeleteWorkout getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ProgramEdited_DeleteWorkout>(create);
  static ProgramEdited_DeleteWorkout? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);
}

/// The workouts in this order (any not named after, as they were); with
/// `rotation_count`, those named in the first that many places are the
/// rotation and the others named are reserves.
class ProgramEdited_ReorderWorkouts extends $pb.GeneratedMessage {
  factory ProgramEdited_ReorderWorkouts({
    $core.Iterable<$core.String>? workoutIds,
    $core.int? rotationCount,
  }) {
    final result = create();
    if (workoutIds != null) result.workoutIds.addAll(workoutIds);
    if (rotationCount != null) result.rotationCount = rotationCount;
    return result;
  }

  ProgramEdited_ReorderWorkouts._();

  factory ProgramEdited_ReorderWorkouts.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ProgramEdited_ReorderWorkouts.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ProgramEdited.ReorderWorkouts',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPS(1, _omitFieldNames ? '' : 'workoutIds')
    ..aI(2, _omitFieldNames ? '' : 'rotationCount')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProgramEdited_ReorderWorkouts clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProgramEdited_ReorderWorkouts copyWith(
          void Function(ProgramEdited_ReorderWorkouts) updates) =>
      super.copyWith(
              (message) => updates(message as ProgramEdited_ReorderWorkouts))
          as ProgramEdited_ReorderWorkouts;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ProgramEdited_ReorderWorkouts create() =>
      ProgramEdited_ReorderWorkouts._();
  @$core.override
  ProgramEdited_ReorderWorkouts createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ProgramEdited_ReorderWorkouts getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ProgramEdited_ReorderWorkouts>(create);
  static ProgramEdited_ReorderWorkouts? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<$core.String> get workoutIds => $_getList(0);

  @$pb.TagNumber(2)
  $core.int get rotationCount => $_getIZ(1);
  @$pb.TagNumber(2)
  set rotationCount($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasRotationCount() => $_has(1);
  @$pb.TagNumber(2)
  void clearRotationCount() => $_clearField(2);
}

/// Copies (of library entries) at the end; one whose id the program has
/// already is skipped.
class ProgramEdited_AddWorkouts extends $pb.GeneratedMessage {
  factory ProgramEdited_AddWorkouts({
    $core.Iterable<$core.String>? workoutsJson,
  }) {
    final result = create();
    if (workoutsJson != null) result.workoutsJson.addAll(workoutsJson);
    return result;
  }

  ProgramEdited_AddWorkouts._();

  factory ProgramEdited_AddWorkouts.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ProgramEdited_AddWorkouts.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ProgramEdited.AddWorkouts',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPS(1, _omitFieldNames ? '' : 'workoutsJson')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProgramEdited_AddWorkouts clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProgramEdited_AddWorkouts copyWith(
          void Function(ProgramEdited_AddWorkouts) updates) =>
      super.copyWith((message) => updates(message as ProgramEdited_AddWorkouts))
          as ProgramEdited_AddWorkouts;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ProgramEdited_AddWorkouts create() => ProgramEdited_AddWorkouts._();
  @$core.override
  ProgramEdited_AddWorkouts createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ProgramEdited_AddWorkouts getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ProgramEdited_AddWorkouts>(create);
  static ProgramEdited_AddWorkouts? _defaultInstance;

  /// `program::WorkoutDef`, JSON each.
  @$pb.TagNumber(1)
  $pb.PbList<$core.String> get workoutsJson => $_getList(0);
}

enum ProgramEdited_Edit { save, delete, reorder, add, notSet }

/// One change to the program's workouts, made in the app (the template editor,
/// the rotation, the library). It applies to whatever program is current when
/// it folds, so an edit made offline lands on a program set meanwhile instead
/// of undoing it. One that would leave the program invalid folds as nothing.
class ProgramEdited extends $pb.GeneratedMessage {
  factory ProgramEdited({
    ProgramEdited_SaveWorkout? save,
    ProgramEdited_DeleteWorkout? delete,
    ProgramEdited_ReorderWorkouts? reorder,
    ProgramEdited_AddWorkouts? add,
  }) {
    final result = create();
    if (save != null) result.save = save;
    if (delete != null) result.delete = delete;
    if (reorder != null) result.reorder = reorder;
    if (add != null) result.add = add;
    return result;
  }

  ProgramEdited._();

  factory ProgramEdited.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ProgramEdited.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static const $core.Map<$core.int, ProgramEdited_Edit>
      _ProgramEdited_EditByTag = {
    1: ProgramEdited_Edit.save,
    2: ProgramEdited_Edit.delete,
    3: ProgramEdited_Edit.reorder,
    4: ProgramEdited_Edit.add,
    0: ProgramEdited_Edit.notSet
  };
  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ProgramEdited',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..oo(0, [1, 2, 3, 4])
    ..aOM<ProgramEdited_SaveWorkout>(1, _omitFieldNames ? '' : 'save',
        subBuilder: ProgramEdited_SaveWorkout.create)
    ..aOM<ProgramEdited_DeleteWorkout>(2, _omitFieldNames ? '' : 'delete',
        subBuilder: ProgramEdited_DeleteWorkout.create)
    ..aOM<ProgramEdited_ReorderWorkouts>(3, _omitFieldNames ? '' : 'reorder',
        subBuilder: ProgramEdited_ReorderWorkouts.create)
    ..aOM<ProgramEdited_AddWorkouts>(4, _omitFieldNames ? '' : 'add',
        subBuilder: ProgramEdited_AddWorkouts.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProgramEdited clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProgramEdited copyWith(void Function(ProgramEdited) updates) =>
      super.copyWith((message) => updates(message as ProgramEdited))
          as ProgramEdited;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ProgramEdited create() => ProgramEdited._();
  @$core.override
  ProgramEdited createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ProgramEdited getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ProgramEdited>(create);
  static ProgramEdited? _defaultInstance;

  @$pb.TagNumber(1)
  @$pb.TagNumber(2)
  @$pb.TagNumber(3)
  @$pb.TagNumber(4)
  ProgramEdited_Edit whichEdit() => _ProgramEdited_EditByTag[$_whichOneof(0)]!;
  @$pb.TagNumber(1)
  @$pb.TagNumber(2)
  @$pb.TagNumber(3)
  @$pb.TagNumber(4)
  void clearEdit() => $_clearField($_whichOneof(0));

  @$pb.TagNumber(1)
  ProgramEdited_SaveWorkout get save => $_getN(0);
  @$pb.TagNumber(1)
  set save(ProgramEdited_SaveWorkout value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasSave() => $_has(0);
  @$pb.TagNumber(1)
  void clearSave() => $_clearField(1);
  @$pb.TagNumber(1)
  ProgramEdited_SaveWorkout ensureSave() => $_ensure(0);

  @$pb.TagNumber(2)
  ProgramEdited_DeleteWorkout get delete => $_getN(1);
  @$pb.TagNumber(2)
  set delete(ProgramEdited_DeleteWorkout value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasDelete() => $_has(1);
  @$pb.TagNumber(2)
  void clearDelete() => $_clearField(2);
  @$pb.TagNumber(2)
  ProgramEdited_DeleteWorkout ensureDelete() => $_ensure(1);

  @$pb.TagNumber(3)
  ProgramEdited_ReorderWorkouts get reorder => $_getN(2);
  @$pb.TagNumber(3)
  set reorder(ProgramEdited_ReorderWorkouts value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasReorder() => $_has(2);
  @$pb.TagNumber(3)
  void clearReorder() => $_clearField(3);
  @$pb.TagNumber(3)
  ProgramEdited_ReorderWorkouts ensureReorder() => $_ensure(2);

  @$pb.TagNumber(4)
  ProgramEdited_AddWorkouts get add => $_getN(3);
  @$pb.TagNumber(4)
  set add(ProgramEdited_AddWorkouts value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasAdd() => $_has(3);
  @$pb.TagNumber(4)
  void clearAdd() => $_clearField(4);
  @$pb.TagNumber(4)
  ProgramEdited_AddWorkouts ensureAdd() => $_ensure(3);
}

/// The programme's phases run from here (the event's time): `phase_id` first,
/// then the rest in order, round and round. A week counts when a workout is
/// started in it (a calendar week, Monday first, at `utc_offset_seconds` east
/// of UTC: the phone's when it was written, so every reader counts the same
/// weeks). With `resume`, a detour ("deload now"): when it is over, back to
/// that phase with its weeks done. `phase_id` "" with `resume` is the
/// programme's own deload, for a programme with no phase that deloads.
class PhaseStarted extends $pb.GeneratedMessage {
  factory PhaseStarted({
    $core.String? phaseId,
    $core.int? utcOffsetSeconds,
    PhaseResume? resume,
  }) {
    final result = create();
    if (phaseId != null) result.phaseId = phaseId;
    if (utcOffsetSeconds != null) result.utcOffsetSeconds = utcOffsetSeconds;
    if (resume != null) result.resume = resume;
    return result;
  }

  PhaseStarted._();

  factory PhaseStarted.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory PhaseStarted.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PhaseStarted',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'phaseId')
    ..aI(2, _omitFieldNames ? '' : 'utcOffsetSeconds')
    ..aOM<PhaseResume>(3, _omitFieldNames ? '' : 'resume',
        subBuilder: PhaseResume.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PhaseStarted clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PhaseStarted copyWith(void Function(PhaseStarted) updates) =>
      super.copyWith((message) => updates(message as PhaseStarted))
          as PhaseStarted;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static PhaseStarted create() => PhaseStarted._();
  @$core.override
  PhaseStarted createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static PhaseStarted getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PhaseStarted>(create);
  static PhaseStarted? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get phaseId => $_getSZ(0);
  @$pb.TagNumber(1)
  set phaseId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasPhaseId() => $_has(0);
  @$pb.TagNumber(1)
  void clearPhaseId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get utcOffsetSeconds => $_getIZ(1);
  @$pb.TagNumber(2)
  set utcOffsetSeconds($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasUtcOffsetSeconds() => $_has(1);
  @$pb.TagNumber(2)
  void clearUtcOffsetSeconds() => $_clearField(2);

  @$pb.TagNumber(3)
  PhaseResume get resume => $_getN(2);
  @$pb.TagNumber(3)
  set resume(PhaseResume value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasResume() => $_has(2);
  @$pb.TagNumber(3)
  void clearResume() => $_clearField(3);
  @$pb.TagNumber(3)
  PhaseResume ensureResume() => $_ensure(2);
}

/// Where a detour returns to.
class PhaseResume extends $pb.GeneratedMessage {
  factory PhaseResume({
    $core.String? phaseId,
    $core.int? weeksDone,
  }) {
    final result = create();
    if (phaseId != null) result.phaseId = phaseId;
    if (weeksDone != null) result.weeksDone = weeksDone;
    return result;
  }

  PhaseResume._();

  factory PhaseResume.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory PhaseResume.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PhaseResume',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'phaseId')
    ..aI(2, _omitFieldNames ? '' : 'weeksDone')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PhaseResume clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PhaseResume copyWith(void Function(PhaseResume) updates) =>
      super.copyWith((message) => updates(message as PhaseResume))
          as PhaseResume;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static PhaseResume create() => PhaseResume._();
  @$core.override
  PhaseResume createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static PhaseResume getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PhaseResume>(create);
  static PhaseResume? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get phaseId => $_getSZ(0);
  @$pb.TagNumber(1)
  set phaseId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasPhaseId() => $_has(0);
  @$pb.TagNumber(1)
  void clearPhaseId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get weeksDone => $_getIZ(1);
  @$pb.TagNumber(2)
  set weeksDone($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasWeeksDone() => $_has(1);
  @$pb.TagNumber(2)
  void clearWeeksDone() => $_clearField(2);
}

/// The user's own weight (pounds) and reps for a lift, and maybe its sets,
/// replacing any before; reps of 0 removes it.
class OverrideSet extends $pb.GeneratedMessage {
  factory OverrideSet({
    $core.String? exercise,
    $core.double? weight,
    $core.int? reps,
    $core.int? sets,
    $core.bool? clearSets_5,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    if (weight != null) result.weight = weight;
    if (reps != null) result.reps = reps;
    if (sets != null) result.sets = sets;
    if (clearSets_5 != null) result.clearSets_5 = clearSets_5;
    return result;
  }

  OverrideSet._();

  factory OverrideSet.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory OverrideSet.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'OverrideSet',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'exercise')
    ..aD(2, _omitFieldNames ? '' : 'weight', fieldType: $pb.PbFieldType.OF)
    ..aI(3, _omitFieldNames ? '' : 'reps')
    ..aI(4, _omitFieldNames ? '' : 'sets')
    ..aOB(5, _omitFieldNames ? '' : 'clearSets')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  OverrideSet clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  OverrideSet copyWith(void Function(OverrideSet) updates) =>
      super.copyWith((message) => updates(message as OverrideSet))
          as OverrideSet;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static OverrideSet create() => OverrideSet._();
  @$core.override
  OverrideSet createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static OverrideSet getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<OverrideSet>(create);
  static OverrideSet? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get exercise => $_getSZ(0);
  @$pb.TagNumber(1)
  set exercise($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasExercise() => $_has(0);
  @$pb.TagNumber(1)
  void clearExercise() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.double get weight => $_getN(1);
  @$pb.TagNumber(2)
  set weight($core.double value) => $_setFloat(1, value);
  @$pb.TagNumber(2)
  $core.bool hasWeight() => $_has(1);
  @$pb.TagNumber(2)
  void clearWeight() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get reps => $_getIZ(2);
  @$pb.TagNumber(3)
  set reps($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasReps() => $_has(2);
  @$pb.TagNumber(3)
  void clearReps() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get sets => $_getIZ(3);
  @$pb.TagNumber(4)
  set sets($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasSets() => $_has(3);
  @$pb.TagNumber(4)
  void clearSets() => $_clearField(4);

  /// Only its number of sets changes, to `sets` or to none, with nothing else
  /// here read: its weight, reps and place in the history stay. Nothing by
  /// hand: nothing happens.
  @$pb.TagNumber(5)
  $core.bool get clearSets_5 => $_getBF(4);
  @$pb.TagNumber(5)
  set clearSets_5($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasClearSets_5() => $_has(4);
  @$pb.TagNumber(5)
  void clearClearSets_5() => $_clearField(5);
}

/// Sign-up's choices: the unit, a starting weight per lift, and the workouts
/// picked (library copies, the rotation), which join the program when it has
/// none yet.
class Onboarded extends $pb.GeneratedMessage {
  factory Onboarded({
    $1.WeightUnit? unit,
    $core.Iterable<$0.ExerciseWeight>? startingWeights,
    $core.Iterable<$core.String>? workoutsJson,
  }) {
    final result = create();
    if (unit != null) result.unit = unit;
    if (startingWeights != null) result.startingWeights.addAll(startingWeights);
    if (workoutsJson != null) result.workoutsJson.addAll(workoutsJson);
    return result;
  }

  Onboarded._();

  factory Onboarded.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory Onboarded.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Onboarded',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aE<$1.WeightUnit>(1, _omitFieldNames ? '' : 'unit',
        enumValues: $1.WeightUnit.values)
    ..pPM<$0.ExerciseWeight>(2, _omitFieldNames ? '' : 'startingWeights',
        subBuilder: $0.ExerciseWeight.create)
    ..pPS(3, _omitFieldNames ? '' : 'workoutsJson')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Onboarded clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Onboarded copyWith(void Function(Onboarded) updates) =>
      super.copyWith((message) => updates(message as Onboarded)) as Onboarded;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static Onboarded create() => Onboarded._();
  @$core.override
  Onboarded createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static Onboarded getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<Onboarded>(create);
  static Onboarded? _defaultInstance;

  @$pb.TagNumber(1)
  $1.WeightUnit get unit => $_getN(0);
  @$pb.TagNumber(1)
  set unit($1.WeightUnit value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasUnit() => $_has(0);
  @$pb.TagNumber(1)
  void clearUnit() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<$0.ExerciseWeight> get startingWeights => $_getList(1);

  /// `program::WorkoutDef`, JSON each.
  @$pb.TagNumber(3)
  $pb.PbList<$core.String> get workoutsJson => $_getList(2);
}

class SettingUpdated extends $pb.GeneratedMessage {
  factory SettingUpdated({
    $1.UserSetting? setting,
  }) {
    final result = create();
    if (setting != null) result.setting = setting;
    return result;
  }

  SettingUpdated._();

  factory SettingUpdated.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SettingUpdated.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SettingUpdated',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<$1.UserSetting>(1, _omitFieldNames ? '' : 'setting',
        subBuilder: $1.UserSetting.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SettingUpdated clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SettingUpdated copyWith(void Function(SettingUpdated) updates) =>
      super.copyWith((message) => updates(message as SettingUpdated))
          as SettingUpdated;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SettingUpdated create() => SettingUpdated._();
  @$core.override
  SettingUpdated createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SettingUpdated getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SettingUpdated>(create);
  static SettingUpdated? _defaultInstance;

  @$pb.TagNumber(1)
  $1.UserSetting get setting => $_getN(0);
  @$pb.TagNumber(1)
  set setting($1.UserSetting value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasSetting() => $_has(0);
  @$pb.TagNumber(1)
  void clearSetting() => $_clearField(1);
  @$pb.TagNumber(1)
  $1.UserSetting ensureSetting() => $_ensure(0);
}

/// Finished workouts brought in from elsewhere, whole.
class HistoryImported extends $pb.GeneratedMessage {
  factory HistoryImported({
    $core.Iterable<$2.ImportedWorkout>? workouts,
    $core.Iterable<$0.ExerciseWeight>? startingWeights,
  }) {
    final result = create();
    if (workouts != null) result.workouts.addAll(workouts);
    if (startingWeights != null) result.startingWeights.addAll(startingWeights);
    return result;
  }

  HistoryImported._();

  factory HistoryImported.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory HistoryImported.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'HistoryImported',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<$2.ImportedWorkout>(1, _omitFieldNames ? '' : 'workouts',
        subBuilder: $2.ImportedWorkout.create)
    ..pPM<$0.ExerciseWeight>(2, _omitFieldNames ? '' : 'startingWeights',
        subBuilder: $0.ExerciseWeight.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  HistoryImported clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  HistoryImported copyWith(void Function(HistoryImported) updates) =>
      super.copyWith((message) => updates(message as HistoryImported))
          as HistoryImported;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static HistoryImported create() => HistoryImported._();
  @$core.override
  HistoryImported createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static HistoryImported getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<HistoryImported>(create);
  static HistoryImported? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<$2.ImportedWorkout> get workouts => $_getList(0);

  @$pb.TagNumber(2)
  $pb.PbList<$0.ExerciseWeight> get startingWeights => $_getList(1);
}

/// A body weight: one the person entered, at the tap's time, or one read from
/// Health, at when Health measured it. The account keeps every one; the latest
/// measured is the person's weight. Not a workout's, so it stays off what
/// session partners get.
class BodyWeightMeasured extends $pb.GeneratedMessage {
  factory BodyWeightMeasured({
    $core.double? weightKg,
    $fixnum.Int64? measuredAtMs,
    $core.bool? fromHealth,
  }) {
    final result = create();
    if (weightKg != null) result.weightKg = weightKg;
    if (measuredAtMs != null) result.measuredAtMs = measuredAtMs;
    if (fromHealth != null) result.fromHealth = fromHealth;
    return result;
  }

  BodyWeightMeasured._();

  factory BodyWeightMeasured.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory BodyWeightMeasured.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'BodyWeightMeasured',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aD(1, _omitFieldNames ? '' : 'weightKg', fieldType: $pb.PbFieldType.OF)
    ..aInt64(2, _omitFieldNames ? '' : 'measuredAtMs')
    ..aOB(3, _omitFieldNames ? '' : 'fromHealth')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyWeightMeasured clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyWeightMeasured copyWith(void Function(BodyWeightMeasured) updates) =>
      super.copyWith((message) => updates(message as BodyWeightMeasured))
          as BodyWeightMeasured;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static BodyWeightMeasured create() => BodyWeightMeasured._();
  @$core.override
  BodyWeightMeasured createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static BodyWeightMeasured getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<BodyWeightMeasured>(create);
  static BodyWeightMeasured? _defaultInstance;

  @$pb.TagNumber(1)
  $core.double get weightKg => $_getN(0);
  @$pb.TagNumber(1)
  set weightKg($core.double value) => $_setFloat(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWeightKg() => $_has(0);
  @$pb.TagNumber(1)
  void clearWeightKg() => $_clearField(1);

  @$pb.TagNumber(2)
  $fixnum.Int64 get measuredAtMs => $_getI64(1);
  @$pb.TagNumber(2)
  set measuredAtMs($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasMeasuredAtMs() => $_has(1);
  @$pb.TagNumber(2)
  void clearMeasuredAtMs() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.bool get fromHealth => $_getBF(2);
  @$pb.TagNumber(3)
  set fromHealth($core.bool value) => $_setBool(2, value);
  @$pb.TagNumber(3)
  $core.bool hasFromHealth() => $_has(2);
  @$pb.TagNumber(3)
  void clearFromHealth() => $_clearField(3);
}

/// Something the person starts measuring of their body besides their weight
/// (a waist, an arm, body fat): named by them, in a unit they say (cm, in, %;
/// or none). Its id is the event's.
class BodyMeasureAdded extends $pb.GeneratedMessage {
  factory BodyMeasureAdded({
    $core.String? name,
    $core.String? unit,
  }) {
    final result = create();
    if (name != null) result.name = name;
    if (unit != null) result.unit = unit;
    return result;
  }

  BodyMeasureAdded._();

  factory BodyMeasureAdded.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory BodyMeasureAdded.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'BodyMeasureAdded',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'name')
    ..aOS(2, _omitFieldNames ? '' : 'unit')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyMeasureAdded clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyMeasureAdded copyWith(void Function(BodyMeasureAdded) updates) =>
      super.copyWith((message) => updates(message as BodyMeasureAdded))
          as BodyMeasureAdded;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static BodyMeasureAdded create() => BodyMeasureAdded._();
  @$core.override
  BodyMeasureAdded createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static BodyMeasureAdded getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<BodyMeasureAdded>(create);
  static BodyMeasureAdded? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get name => $_getSZ(0);
  @$pb.TagNumber(1)
  set name($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasName() => $_has(0);
  @$pb.TagNumber(1)
  void clearName() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get unit => $_getSZ(1);
  @$pb.TagNumber(2)
  set unit($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasUnit() => $_has(1);
  @$pb.TagNumber(2)
  void clearUnit() => $_clearField(2);
}

/// A body measure's name and unit, changed; its readings stay as they were.
class BodyMeasureEdited extends $pb.GeneratedMessage {
  factory BodyMeasureEdited({
    $core.String? measureId,
    $core.String? name,
    $core.String? unit,
  }) {
    final result = create();
    if (measureId != null) result.measureId = measureId;
    if (name != null) result.name = name;
    if (unit != null) result.unit = unit;
    return result;
  }

  BodyMeasureEdited._();

  factory BodyMeasureEdited.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory BodyMeasureEdited.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'BodyMeasureEdited',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'measureId')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aOS(3, _omitFieldNames ? '' : 'unit')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyMeasureEdited clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyMeasureEdited copyWith(void Function(BodyMeasureEdited) updates) =>
      super.copyWith((message) => updates(message as BodyMeasureEdited))
          as BodyMeasureEdited;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static BodyMeasureEdited create() => BodyMeasureEdited._();
  @$core.override
  BodyMeasureEdited createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static BodyMeasureEdited getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<BodyMeasureEdited>(create);
  static BodyMeasureEdited? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get measureId => $_getSZ(0);
  @$pb.TagNumber(1)
  set measureId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMeasureId() => $_has(0);
  @$pb.TagNumber(1)
  void clearMeasureId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get unit => $_getSZ(2);
  @$pb.TagNumber(3)
  set unit($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasUnit() => $_has(2);
  @$pb.TagNumber(3)
  void clearUnit() => $_clearField(3);
}

/// A body measure no longer kept: it goes from the account, readings and all.
class BodyMeasureRemoved extends $pb.GeneratedMessage {
  factory BodyMeasureRemoved({
    $core.String? measureId,
  }) {
    final result = create();
    if (measureId != null) result.measureId = measureId;
    return result;
  }

  BodyMeasureRemoved._();

  factory BodyMeasureRemoved.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory BodyMeasureRemoved.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'BodyMeasureRemoved',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'measureId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyMeasureRemoved clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyMeasureRemoved copyWith(void Function(BodyMeasureRemoved) updates) =>
      super.copyWith((message) => updates(message as BodyMeasureRemoved))
          as BodyMeasureRemoved;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static BodyMeasureRemoved create() => BodyMeasureRemoved._();
  @$core.override
  BodyMeasureRemoved createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static BodyMeasureRemoved getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<BodyMeasureRemoved>(create);
  static BodyMeasureRemoved? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get measureId => $_getSZ(0);
  @$pb.TagNumber(1)
  set measureId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMeasureId() => $_has(0);
  @$pb.TagNumber(1)
  void clearMeasureId() => $_clearField(1);
}

/// What was measured at one time (the tap's): a value for each of some of the
/// body measures, in its unit.
class BodyMeasured extends $pb.GeneratedMessage {
  factory BodyMeasured({
    $fixnum.Int64? measuredAtMs,
    $core.Iterable<BodyMeasuredValue>? values,
  }) {
    final result = create();
    if (measuredAtMs != null) result.measuredAtMs = measuredAtMs;
    if (values != null) result.values.addAll(values);
    return result;
  }

  BodyMeasured._();

  factory BodyMeasured.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory BodyMeasured.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'BodyMeasured',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aInt64(1, _omitFieldNames ? '' : 'measuredAtMs')
    ..pPM<BodyMeasuredValue>(2, _omitFieldNames ? '' : 'values',
        subBuilder: BodyMeasuredValue.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyMeasured clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyMeasured copyWith(void Function(BodyMeasured) updates) =>
      super.copyWith((message) => updates(message as BodyMeasured))
          as BodyMeasured;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static BodyMeasured create() => BodyMeasured._();
  @$core.override
  BodyMeasured createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static BodyMeasured getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<BodyMeasured>(create);
  static BodyMeasured? _defaultInstance;

  @$pb.TagNumber(1)
  $fixnum.Int64 get measuredAtMs => $_getI64(0);
  @$pb.TagNumber(1)
  set measuredAtMs($fixnum.Int64 value) => $_setInt64(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMeasuredAtMs() => $_has(0);
  @$pb.TagNumber(1)
  void clearMeasuredAtMs() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<BodyMeasuredValue> get values => $_getList(1);
}

class BodyMeasuredValue extends $pb.GeneratedMessage {
  factory BodyMeasuredValue({
    $core.String? measureId,
    $core.double? value,
  }) {
    final result = create();
    if (measureId != null) result.measureId = measureId;
    if (value != null) result.value = value;
    return result;
  }

  BodyMeasuredValue._();

  factory BodyMeasuredValue.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory BodyMeasuredValue.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'BodyMeasuredValue',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'measureId')
    ..aD(2, _omitFieldNames ? '' : 'value', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyMeasuredValue clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyMeasuredValue copyWith(void Function(BodyMeasuredValue) updates) =>
      super.copyWith((message) => updates(message as BodyMeasuredValue))
          as BodyMeasuredValue;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static BodyMeasuredValue create() => BodyMeasuredValue._();
  @$core.override
  BodyMeasuredValue createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static BodyMeasuredValue getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<BodyMeasuredValue>(create);
  static BodyMeasuredValue? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get measureId => $_getSZ(0);
  @$pb.TagNumber(1)
  set measureId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMeasureId() => $_has(0);
  @$pb.TagNumber(1)
  void clearMeasureId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.double get value => $_getN(1);
  @$pb.TagNumber(2)
  set value($core.double value) => $_setFloat(1, value);
  @$pb.TagNumber(2)
  $core.bool hasValue() => $_has(1);
  @$pb.TagNumber(2)
  void clearValue() => $_clearField(2);
}

/// Changes sent to the account, by the person's own assistant, a friend they
/// let in or that friend's assistant, waiting for the person: nothing of it
/// happens until they say yes (ChangeAnswered), and then all of it, or none.
/// Recorded by the server in the account it's for. Its id is the event's.
class ChangeProposed extends $pb.GeneratedMessage {
  factory ChangeProposed({
    $core.Iterable<ChangeOp>? ops,
    $core.String? note,
    $core.String? title,
    $core.String? from,
    $core.String? fromName,
    $core.String? via,
    $core.String? programId,
  }) {
    final result = create();
    if (ops != null) result.ops.addAll(ops);
    if (note != null) result.note = note;
    if (title != null) result.title = title;
    if (from != null) result.from = from;
    if (fromName != null) result.fromName = fromName;
    if (via != null) result.via = via;
    if (programId != null) result.programId = programId;
    return result;
  }

  ChangeProposed._();

  factory ChangeProposed.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ChangeProposed.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ChangeProposed',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<ChangeOp>(1, _omitFieldNames ? '' : 'ops',
        subBuilder: ChangeOp.create)
    ..aOS(2, _omitFieldNames ? '' : 'note')
    ..aOS(3, _omitFieldNames ? '' : 'title')
    ..aOS(4, _omitFieldNames ? '' : 'from')
    ..aOS(5, _omitFieldNames ? '' : 'fromName')
    ..aOS(6, _omitFieldNames ? '' : 'via')
    ..aOS(7, _omitFieldNames ? '' : 'programId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeProposed clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeProposed copyWith(void Function(ChangeProposed) updates) =>
      super.copyWith((message) => updates(message as ChangeProposed))
          as ChangeProposed;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ChangeProposed create() => ChangeProposed._();
  @$core.override
  ChangeProposed createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ChangeProposed getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ChangeProposed>(create);
  static ChangeProposed? _defaultInstance;

  /// What it does, in order, as decided when it was sent.
  @$pb.TagNumber(1)
  $pb.PbList<ChangeOp> get ops => $_getList(0);

  /// Their one line on why, to the person.
  @$pb.TagNumber(2)
  $core.String get note => $_getSZ(1);
  @$pb.TagNumber(2)
  set note($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasNote() => $_has(1);
  @$pb.TagNumber(2)
  void clearNote() => $_clearField(2);

  /// What it's called where it's listed.
  @$pb.TagNumber(3)
  $core.String get title => $_getSZ(2);
  @$pb.TagNumber(3)
  set title($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasTitle() => $_has(2);
  @$pb.TagNumber(3)
  void clearTitle() => $_clearField(3);

  /// Whose it is: `person:<user id>`, the account's own person for a change
  /// by their own assistant.
  @$pb.TagNumber(4)
  $core.String get from => $_getSZ(3);
  @$pb.TagNumber(4)
  set from($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasFrom() => $_has(3);
  @$pb.TagNumber(4)
  void clearFrom() => $_clearField(4);

  /// What to call them, as they were then.
  @$pb.TagNumber(5)
  $core.String get fromName => $_getSZ(4);
  @$pb.TagNumber(5)
  set fromName($core.String value) => $_setString(4, value);
  @$pb.TagNumber(5)
  $core.bool hasFromName() => $_has(4);
  @$pb.TagNumber(5)
  void clearFromName() => $_clearField(5);

  /// The assistant that made it, as it calls itself (a claim, not checked);
  /// empty when the person made it themselves.
  @$pb.TagNumber(6)
  $core.String get via => $_getSZ(5);
  @$pb.TagNumber(6)
  set via($core.String value) => $_setString(5, value);
  @$pb.TagNumber(6)
  $core.bool hasVia() => $_has(5);
  @$pb.TagNumber(6)
  void clearVia() => $_clearField(6);

  /// The programme it was made against (the ProgramSet event's id; empty for
  /// the built-in one).
  @$pb.TagNumber(7)
  $core.String get programId => $_getSZ(6);
  @$pb.TagNumber(7)
  set programId($core.String value) => $_setString(6, value);
  @$pb.TagNumber(7)
  $core.bool hasProgramId() => $_has(6);
  @$pb.TagNumber(7)
  void clearProgramId() => $_clearField(7);
}

/// The whole programme, set by the sender with their note. Made as edits to
/// the one they had then, it holds those too, and they are what is accepted,
/// on the programme as it is by then.
class ChangeOp_SetProgram extends $pb.GeneratedMessage {
  factory ChangeOp_SetProgram({
    $core.String? programJson,
    $core.Iterable<$core.String>? editsJson,
    $core.String? note,
  }) {
    final result = create();
    if (programJson != null) result.programJson = programJson;
    if (editsJson != null) result.editsJson.addAll(editsJson);
    if (note != null) result.note = note;
    return result;
  }

  ChangeOp_SetProgram._();

  factory ChangeOp_SetProgram.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ChangeOp_SetProgram.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ChangeOp.SetProgram',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'programJson')
    ..pPS(2, _omitFieldNames ? '' : 'editsJson')
    ..aOS(3, _omitFieldNames ? '' : 'note')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeOp_SetProgram clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeOp_SetProgram copyWith(void Function(ChangeOp_SetProgram) updates) =>
      super.copyWith((message) => updates(message as ChangeOp_SetProgram))
          as ChangeOp_SetProgram;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ChangeOp_SetProgram create() => ChangeOp_SetProgram._();
  @$core.override
  ChangeOp_SetProgram createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ChangeOp_SetProgram getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ChangeOp_SetProgram>(create);
  static ChangeOp_SetProgram? _defaultInstance;

  /// `program::Program`, JSON.
  @$pb.TagNumber(1)
  $core.String get programJson => $_getSZ(0);
  @$pb.TagNumber(1)
  set programJson($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasProgramJson() => $_has(0);
  @$pb.TagNumber(1)
  void clearProgramJson() => $_clearField(1);

  /// Each edit (`program::edit`), JSON.
  @$pb.TagNumber(2)
  $pb.PbList<$core.String> get editsJson => $_getList(1);

  @$pb.TagNumber(3)
  $core.String get note => $_getSZ(2);
  @$pb.TagNumber(3)
  set note($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasNote() => $_has(2);
  @$pb.TagNumber(3)
  void clearNote() => $_clearField(3);
}

class ChangeOp_BodyWeight extends $pb.GeneratedMessage {
  factory ChangeOp_BodyWeight({
    $core.double? weightKg,
    $fixnum.Int64? measuredAtMs,
  }) {
    final result = create();
    if (weightKg != null) result.weightKg = weightKg;
    if (measuredAtMs != null) result.measuredAtMs = measuredAtMs;
    return result;
  }

  ChangeOp_BodyWeight._();

  factory ChangeOp_BodyWeight.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ChangeOp_BodyWeight.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ChangeOp.BodyWeight',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aD(1, _omitFieldNames ? '' : 'weightKg', fieldType: $pb.PbFieldType.OF)
    ..aInt64(2, _omitFieldNames ? '' : 'measuredAtMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeOp_BodyWeight clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeOp_BodyWeight copyWith(void Function(ChangeOp_BodyWeight) updates) =>
      super.copyWith((message) => updates(message as ChangeOp_BodyWeight))
          as ChangeOp_BodyWeight;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ChangeOp_BodyWeight create() => ChangeOp_BodyWeight._();
  @$core.override
  ChangeOp_BodyWeight createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ChangeOp_BodyWeight getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ChangeOp_BodyWeight>(create);
  static ChangeOp_BodyWeight? _defaultInstance;

  @$pb.TagNumber(1)
  $core.double get weightKg => $_getN(0);
  @$pb.TagNumber(1)
  set weightKg($core.double value) => $_setFloat(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWeightKg() => $_has(0);
  @$pb.TagNumber(1)
  void clearWeightKg() => $_clearField(1);

  @$pb.TagNumber(2)
  $fixnum.Int64 get measuredAtMs => $_getI64(1);
  @$pb.TagNumber(2)
  set measuredAtMs($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasMeasuredAtMs() => $_has(1);
  @$pb.TagNumber(2)
  void clearMeasuredAtMs() => $_clearField(2);
}

/// As StartPhaseRequest: a phase from now, or a deload now.
class ChangeOp_StartPhase extends $pb.GeneratedMessage {
  factory ChangeOp_StartPhase({
    $core.String? phaseId,
    $core.bool? deload,
    $core.int? utcOffsetSeconds,
  }) {
    final result = create();
    if (phaseId != null) result.phaseId = phaseId;
    if (deload != null) result.deload = deload;
    if (utcOffsetSeconds != null) result.utcOffsetSeconds = utcOffsetSeconds;
    return result;
  }

  ChangeOp_StartPhase._();

  factory ChangeOp_StartPhase.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ChangeOp_StartPhase.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ChangeOp.StartPhase',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'phaseId')
    ..aOB(2, _omitFieldNames ? '' : 'deload')
    ..aI(3, _omitFieldNames ? '' : 'utcOffsetSeconds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeOp_StartPhase clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeOp_StartPhase copyWith(void Function(ChangeOp_StartPhase) updates) =>
      super.copyWith((message) => updates(message as ChangeOp_StartPhase))
          as ChangeOp_StartPhase;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ChangeOp_StartPhase create() => ChangeOp_StartPhase._();
  @$core.override
  ChangeOp_StartPhase createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ChangeOp_StartPhase getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ChangeOp_StartPhase>(create);
  static ChangeOp_StartPhase? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get phaseId => $_getSZ(0);
  @$pb.TagNumber(1)
  set phaseId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasPhaseId() => $_has(0);
  @$pb.TagNumber(1)
  void clearPhaseId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.bool get deload => $_getBF(1);
  @$pb.TagNumber(2)
  set deload($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasDeload() => $_has(1);
  @$pb.TagNumber(2)
  void clearDeload() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get utcOffsetSeconds => $_getIZ(2);
  @$pb.TagNumber(3)
  set utcOffsetSeconds($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasUtcOffsetSeconds() => $_has(2);
  @$pb.TagNumber(3)
  void clearUtcOffsetSeconds() => $_clearField(3);
}

class ChangeOp_Discard extends $pb.GeneratedMessage {
  factory ChangeOp_Discard({
    $core.String? workoutId,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    return result;
  }

  ChangeOp_Discard._();

  factory ChangeOp_Discard.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ChangeOp_Discard.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ChangeOp.Discard',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeOp_Discard clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeOp_Discard copyWith(void Function(ChangeOp_Discard) updates) =>
      super.copyWith((message) => updates(message as ChangeOp_Discard))
          as ChangeOp_Discard;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ChangeOp_Discard create() => ChangeOp_Discard._();
  @$core.override
  ChangeOp_Discard createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ChangeOp_Discard getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ChangeOp_Discard>(create);
  static ChangeOp_Discard? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);
}

/// What a lift an import made is (as SortExerciseRequest): `into`, another
/// lift all along; else one of its own, with the muscles it trains and what
/// loads it.
class ChangeOp_SortLift extends $pb.GeneratedMessage {
  factory ChangeOp_SortLift({
    $core.String? exercise,
    $core.String? into,
    $core.Iterable<$core.MapEntry<$core.String, $core.double>>? weights,
    $core.String? equipment,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    if (into != null) result.into = into;
    if (weights != null) result.weights.addEntries(weights);
    if (equipment != null) result.equipment = equipment;
    return result;
  }

  ChangeOp_SortLift._();

  factory ChangeOp_SortLift.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ChangeOp_SortLift.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ChangeOp.SortLift',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'exercise')
    ..aOS(2, _omitFieldNames ? '' : 'into')
    ..m<$core.String, $core.double>(3, _omitFieldNames ? '' : 'weights',
        entryClassName: 'ChangeOp.SortLift.WeightsEntry',
        keyFieldType: $pb.PbFieldType.OS,
        valueFieldType: $pb.PbFieldType.OF,
        packageName: const $pb.PackageName('workout.v1'))
    ..aOS(4, _omitFieldNames ? '' : 'equipment')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeOp_SortLift clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeOp_SortLift copyWith(void Function(ChangeOp_SortLift) updates) =>
      super.copyWith((message) => updates(message as ChangeOp_SortLift))
          as ChangeOp_SortLift;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ChangeOp_SortLift create() => ChangeOp_SortLift._();
  @$core.override
  ChangeOp_SortLift createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ChangeOp_SortLift getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ChangeOp_SortLift>(create);
  static ChangeOp_SortLift? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get exercise => $_getSZ(0);
  @$pb.TagNumber(1)
  set exercise($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasExercise() => $_has(0);
  @$pb.TagNumber(1)
  void clearExercise() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get into => $_getSZ(1);
  @$pb.TagNumber(2)
  set into($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasInto() => $_has(1);
  @$pb.TagNumber(2)
  void clearInto() => $_clearField(2);

  @$pb.TagNumber(3)
  $pb.PbMap<$core.String, $core.double> get weights => $_getMap(2);

  @$pb.TagNumber(4)
  $core.String get equipment => $_getSZ(3);
  @$pb.TagNumber(4)
  set equipment($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasEquipment() => $_has(3);
  @$pb.TagNumber(4)
  void clearEquipment() => $_clearField(4);
}

/// Changes to one workout (the one under way, or a finished one's done sets
/// corrected).
class ChangeOp_WorkoutChanges extends $pb.GeneratedMessage {
  factory ChangeOp_WorkoutChanges({
    $core.String? workoutId,
    $core.Iterable<$0.WorkoutMutation>? mutations,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (mutations != null) result.mutations.addAll(mutations);
    return result;
  }

  ChangeOp_WorkoutChanges._();

  factory ChangeOp_WorkoutChanges.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ChangeOp_WorkoutChanges.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ChangeOp.WorkoutChanges',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..pPM<$0.WorkoutMutation>(2, _omitFieldNames ? '' : 'mutations',
        subBuilder: $0.WorkoutMutation.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeOp_WorkoutChanges clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeOp_WorkoutChanges copyWith(
          void Function(ChangeOp_WorkoutChanges) updates) =>
      super.copyWith((message) => updates(message as ChangeOp_WorkoutChanges))
          as ChangeOp_WorkoutChanges;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ChangeOp_WorkoutChanges create() => ChangeOp_WorkoutChanges._();
  @$core.override
  ChangeOp_WorkoutChanges createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ChangeOp_WorkoutChanges getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ChangeOp_WorkoutChanges>(create);
  static ChangeOp_WorkoutChanges? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<$0.WorkoutMutation> get mutations => $_getList(1);
}

enum ChangeOp_Op {
  setProgram,
  setWeight,
  bodyWeight,
  startPhase,
  discard,
  sortLift,
  workout,
  notSet
}

/// One thing a sent change does: a call the person could have made themselves,
/// decided when it was sent.
class ChangeOp extends $pb.GeneratedMessage {
  factory ChangeOp({
    ChangeOp_SetProgram? setProgram,
    OverrideSet? setWeight,
    ChangeOp_BodyWeight? bodyWeight,
    ChangeOp_StartPhase? startPhase,
    ChangeOp_Discard? discard,
    ChangeOp_SortLift? sortLift,
    ChangeOp_WorkoutChanges? workout,
  }) {
    final result = create();
    if (setProgram != null) result.setProgram = setProgram;
    if (setWeight != null) result.setWeight = setWeight;
    if (bodyWeight != null) result.bodyWeight = bodyWeight;
    if (startPhase != null) result.startPhase = startPhase;
    if (discard != null) result.discard = discard;
    if (sortLift != null) result.sortLift = sortLift;
    if (workout != null) result.workout = workout;
    return result;
  }

  ChangeOp._();

  factory ChangeOp.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ChangeOp.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static const $core.Map<$core.int, ChangeOp_Op> _ChangeOp_OpByTag = {
    1: ChangeOp_Op.setProgram,
    2: ChangeOp_Op.setWeight,
    3: ChangeOp_Op.bodyWeight,
    4: ChangeOp_Op.startPhase,
    5: ChangeOp_Op.discard,
    6: ChangeOp_Op.sortLift,
    7: ChangeOp_Op.workout,
    0: ChangeOp_Op.notSet
  };
  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ChangeOp',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..oo(0, [1, 2, 3, 4, 5, 6, 7])
    ..aOM<ChangeOp_SetProgram>(1, _omitFieldNames ? '' : 'setProgram',
        subBuilder: ChangeOp_SetProgram.create)
    ..aOM<OverrideSet>(2, _omitFieldNames ? '' : 'setWeight',
        subBuilder: OverrideSet.create)
    ..aOM<ChangeOp_BodyWeight>(3, _omitFieldNames ? '' : 'bodyWeight',
        subBuilder: ChangeOp_BodyWeight.create)
    ..aOM<ChangeOp_StartPhase>(4, _omitFieldNames ? '' : 'startPhase',
        subBuilder: ChangeOp_StartPhase.create)
    ..aOM<ChangeOp_Discard>(5, _omitFieldNames ? '' : 'discard',
        subBuilder: ChangeOp_Discard.create)
    ..aOM<ChangeOp_SortLift>(6, _omitFieldNames ? '' : 'sortLift',
        subBuilder: ChangeOp_SortLift.create)
    ..aOM<ChangeOp_WorkoutChanges>(7, _omitFieldNames ? '' : 'workout',
        subBuilder: ChangeOp_WorkoutChanges.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeOp clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeOp copyWith(void Function(ChangeOp) updates) =>
      super.copyWith((message) => updates(message as ChangeOp)) as ChangeOp;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ChangeOp create() => ChangeOp._();
  @$core.override
  ChangeOp createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ChangeOp getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<ChangeOp>(create);
  static ChangeOp? _defaultInstance;

  @$pb.TagNumber(1)
  @$pb.TagNumber(2)
  @$pb.TagNumber(3)
  @$pb.TagNumber(4)
  @$pb.TagNumber(5)
  @$pb.TagNumber(6)
  @$pb.TagNumber(7)
  ChangeOp_Op whichOp() => _ChangeOp_OpByTag[$_whichOneof(0)]!;
  @$pb.TagNumber(1)
  @$pb.TagNumber(2)
  @$pb.TagNumber(3)
  @$pb.TagNumber(4)
  @$pb.TagNumber(5)
  @$pb.TagNumber(6)
  @$pb.TagNumber(7)
  void clearOp() => $_clearField($_whichOneof(0));

  @$pb.TagNumber(1)
  ChangeOp_SetProgram get setProgram => $_getN(0);
  @$pb.TagNumber(1)
  set setProgram(ChangeOp_SetProgram value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasSetProgram() => $_has(0);
  @$pb.TagNumber(1)
  void clearSetProgram() => $_clearField(1);
  @$pb.TagNumber(1)
  ChangeOp_SetProgram ensureSetProgram() => $_ensure(0);

  /// A lift's weight and reps set.
  @$pb.TagNumber(2)
  OverrideSet get setWeight => $_getN(1);
  @$pb.TagNumber(2)
  set setWeight(OverrideSet value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasSetWeight() => $_has(1);
  @$pb.TagNumber(2)
  void clearSetWeight() => $_clearField(2);
  @$pb.TagNumber(2)
  OverrideSet ensureSetWeight() => $_ensure(1);

  @$pb.TagNumber(3)
  ChangeOp_BodyWeight get bodyWeight => $_getN(2);
  @$pb.TagNumber(3)
  set bodyWeight(ChangeOp_BodyWeight value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasBodyWeight() => $_has(2);
  @$pb.TagNumber(3)
  void clearBodyWeight() => $_clearField(3);
  @$pb.TagNumber(3)
  ChangeOp_BodyWeight ensureBodyWeight() => $_ensure(2);

  @$pb.TagNumber(4)
  ChangeOp_StartPhase get startPhase => $_getN(3);
  @$pb.TagNumber(4)
  set startPhase(ChangeOp_StartPhase value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasStartPhase() => $_has(3);
  @$pb.TagNumber(4)
  void clearStartPhase() => $_clearField(4);
  @$pb.TagNumber(4)
  ChangeOp_StartPhase ensureStartPhase() => $_ensure(3);

  @$pb.TagNumber(5)
  ChangeOp_Discard get discard => $_getN(4);
  @$pb.TagNumber(5)
  set discard(ChangeOp_Discard value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasDiscard() => $_has(4);
  @$pb.TagNumber(5)
  void clearDiscard() => $_clearField(5);
  @$pb.TagNumber(5)
  ChangeOp_Discard ensureDiscard() => $_ensure(4);

  @$pb.TagNumber(6)
  ChangeOp_SortLift get sortLift => $_getN(5);
  @$pb.TagNumber(6)
  set sortLift(ChangeOp_SortLift value) => $_setField(6, value);
  @$pb.TagNumber(6)
  $core.bool hasSortLift() => $_has(5);
  @$pb.TagNumber(6)
  void clearSortLift() => $_clearField(6);
  @$pb.TagNumber(6)
  ChangeOp_SortLift ensureSortLift() => $_ensure(5);

  @$pb.TagNumber(7)
  ChangeOp_WorkoutChanges get workout => $_getN(6);
  @$pb.TagNumber(7)
  set workout(ChangeOp_WorkoutChanges value) => $_setField(7, value);
  @$pb.TagNumber(7)
  $core.bool hasWorkout() => $_has(6);
  @$pb.TagNumber(7)
  void clearWorkout() => $_clearField(7);
  @$pb.TagNumber(7)
  ChangeOp_WorkoutChanges ensureWorkout() => $_ensure(6);
}

/// The answer to a sent change: accepted (what it does recorded just before
/// this), declined, or withdrawn.
class ChangeAnswered extends $pb.GeneratedMessage {
  factory ChangeAnswered({
    $core.String? changeId,
    $core.bool? accepted,
    $core.bool? withdrawn,
    $core.Iterable<Fact>? facts,
    $core.String? replacedBy,
    $core.Iterable<$core.String>? said,
  }) {
    final result = create();
    if (changeId != null) result.changeId = changeId;
    if (accepted != null) result.accepted = accepted;
    if (withdrawn != null) result.withdrawn = withdrawn;
    if (facts != null) result.facts.addAll(facts);
    if (replacedBy != null) result.replacedBy = replacedBy;
    if (said != null) result.said.addAll(said);
    return result;
  }

  ChangeAnswered._();

  factory ChangeAnswered.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ChangeAnswered.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ChangeAnswered',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'changeId')
    ..aOB(2, _omitFieldNames ? '' : 'accepted')
    ..aOB(3, _omitFieldNames ? '' : 'withdrawn')
    ..pPM<Fact>(4, _omitFieldNames ? '' : 'facts', subBuilder: Fact.create)
    ..aOS(5, _omitFieldNames ? '' : 'replacedBy')
    ..pPS(6, _omitFieldNames ? '' : 'said')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeAnswered clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeAnswered copyWith(void Function(ChangeAnswered) updates) =>
      super.copyWith((message) => updates(message as ChangeAnswered))
          as ChangeAnswered;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ChangeAnswered create() => ChangeAnswered._();
  @$core.override
  ChangeAnswered createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ChangeAnswered getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ChangeAnswered>(create);
  static ChangeAnswered? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get changeId => $_getSZ(0);
  @$pb.TagNumber(1)
  set changeId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasChangeId() => $_has(0);
  @$pb.TagNumber(1)
  void clearChangeId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.bool get accepted => $_getBF(1);
  @$pb.TagNumber(2)
  set accepted($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasAccepted() => $_has(1);
  @$pb.TagNumber(2)
  void clearAccepted() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.bool get withdrawn => $_getBF(2);
  @$pb.TagNumber(3)
  set withdrawn($core.bool value) => $_setBool(2, value);
  @$pb.TagNumber(3)
  $core.bool hasWithdrawn() => $_has(2);
  @$pb.TagNumber(3)
  void clearWithdrawn() => $_clearField(3);

  /// Accepted: what it does to the account, as decided when it was accepted,
  /// folded with the answer or not at all.
  @$pb.TagNumber(4)
  $pb.PbList<Fact> get facts => $_getList(3);

  /// Withdrawn because another from the same sender, this ChangeProposed,
  /// took its place. One accepted without knowing that (offline) still
  /// counts, whole, and withdraws the other.
  @$pb.TagNumber(5)
  $core.String get replacedBy => $_getSZ(4);
  @$pb.TagNumber(5)
  set replacedBy($core.String value) => $_setString(4, value);
  @$pb.TagNumber(5)
  $core.bool hasReplacedBy() => $_has(4);
  @$pb.TagNumber(5)
  void clearReplacedBy() => $_clearField(5);

  /// What it did, in lines, as its card said it: once it is made, nothing
  /// can tell what was there before. Only where small muscles are counted.
  @$pb.TagNumber(6)
  $pb.PbList<$core.String> get said => $_getList(5);
}

/// An exercise made, or changed: the person's own, or how they have a
/// built-in one.
class ExerciseEdited extends $pb.GeneratedMessage {
  factory ExerciseEdited({
    $core.String? exercise,
    $core.bool? builtin,
    $core.bool? create_3,
    $core.String? changesJson,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    if (builtin != null) result.builtin = builtin;
    if (create_3 != null) result.create_3 = create_3;
    if (changesJson != null) result.changesJson = changesJson;
    return result;
  }

  ExerciseEdited._();

  factory ExerciseEdited.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ExerciseEdited.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ExerciseEdited',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'exercise')
    ..aOB(2, _omitFieldNames ? '' : 'builtin')
    ..aOB(3, _omitFieldNames ? '' : 'create')
    ..aOS(4, _omitFieldNames ? '' : 'changesJson')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseEdited clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseEdited copyWith(void Function(ExerciseEdited) updates) =>
      super.copyWith((message) => updates(message as ExerciseEdited))
          as ExerciseEdited;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ExerciseEdited create() => ExerciseEdited._();
  @$core.override
  ExerciseEdited createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ExerciseEdited getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ExerciseEdited>(create);
  static ExerciseEdited? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get exercise => $_getSZ(0);
  @$pb.TagNumber(1)
  set exercise($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasExercise() => $_has(0);
  @$pb.TagNumber(1)
  void clearExercise() => $_clearField(1);

  /// One of the app's. An app that doesn't have it yet keeps the change.
  @$pb.TagNumber(2)
  $core.bool get builtin => $_getBF(1);
  @$pb.TagNumber(2)
  set builtin($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasBuiltin() => $_has(1);
  @$pb.TagNumber(2)
  void clearBuiltin() => $_clearField(2);

  /// A new one of the person's own; not set, one that isn't there stays so.
  @$pb.TagNumber(3)
  $core.bool get create_3 => $_getBF(2);
  @$pb.TagNumber(3)
  set create_3($core.bool value) => $_setBool(2, value);
  @$pb.TagNumber(3)
  $core.bool hasCreate_3() => $_has(2);
  @$pb.TagNumber(3)
  void clearCreate_3() => $_clearField(3);

  /// The fields it changes, as a JSON object: each as the exercise's document
  /// has it, null for back to the app's (or to nothing, for one of their
  /// own). `settings` is an object of the settings it changes, the same way,
  /// and `without_settings` lists those it is left without where the app's
  /// has one (the programme's defaults decide); `trains`, the muscles, is the whole of them.
  @$pb.TagNumber(4)
  $core.String get changesJson => $_getSZ(3);
  @$pb.TagNumber(4)
  set changesJson($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasChangesJson() => $_has(3);
  @$pb.TagNumber(4)
  void clearChangesJson() => $_clearField(4);
}

/// An exercise of the person's own, gone.
class OwnExerciseRemoved extends $pb.GeneratedMessage {
  factory OwnExerciseRemoved({
    $core.String? exercise,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    return result;
  }

  OwnExerciseRemoved._();

  factory OwnExerciseRemoved.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory OwnExerciseRemoved.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'OwnExerciseRemoved',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'exercise')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  OwnExerciseRemoved clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  OwnExerciseRemoved copyWith(void Function(OwnExerciseRemoved) updates) =>
      super.copyWith((message) => updates(message as OwnExerciseRemoved))
          as OwnExerciseRemoved;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static OwnExerciseRemoved create() => OwnExerciseRemoved._();
  @$core.override
  OwnExerciseRemoved createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static OwnExerciseRemoved getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<OwnExerciseRemoved>(create);
  static OwnExerciseRemoved? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get exercise => $_getSZ(0);
  @$pb.TagNumber(1)
  set exercise($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasExercise() => $_has(0);
  @$pb.TagNumber(1)
  void clearExercise() => $_clearField(1);
}

/// A muscle group made, or changed.
class MuscleGroupEdited extends $pb.GeneratedMessage {
  factory MuscleGroupEdited({
    $core.String? id,
    $core.bool? create_2,
    $core.bool? reset,
    $core.String? name,
    $core.String? shortName,
    $core.bool? onHome,
    SetBand? target,
    $core.bool? clearTarget_8,
    $core.Iterable<$core.String>? addMuscles,
    $core.Iterable<$core.String>? removeMuscles,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (create_2 != null) result.create_2 = create_2;
    if (reset != null) result.reset = reset;
    if (name != null) result.name = name;
    if (shortName != null) result.shortName = shortName;
    if (onHome != null) result.onHome = onHome;
    if (target != null) result.target = target;
    if (clearTarget_8 != null) result.clearTarget_8 = clearTarget_8;
    if (addMuscles != null) result.addMuscles.addAll(addMuscles);
    if (removeMuscles != null) result.removeMuscles.addAll(removeMuscles);
    return result;
  }

  MuscleGroupEdited._();

  factory MuscleGroupEdited.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory MuscleGroupEdited.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MuscleGroupEdited',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aOB(2, _omitFieldNames ? '' : 'create')
    ..aOB(3, _omitFieldNames ? '' : 'reset')
    ..aOS(4, _omitFieldNames ? '' : 'name')
    ..aOS(5, _omitFieldNames ? '' : 'shortName')
    ..aOB(6, _omitFieldNames ? '' : 'onHome')
    ..aOM<SetBand>(7, _omitFieldNames ? '' : 'target',
        subBuilder: SetBand.create)
    ..aOB(8, _omitFieldNames ? '' : 'clearTarget')
    ..pPS(9, _omitFieldNames ? '' : 'addMuscles')
    ..pPS(10, _omitFieldNames ? '' : 'removeMuscles')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MuscleGroupEdited clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MuscleGroupEdited copyWith(void Function(MuscleGroupEdited) updates) =>
      super.copyWith((message) => updates(message as MuscleGroupEdited))
          as MuscleGroupEdited;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static MuscleGroupEdited create() => MuscleGroupEdited._();
  @$core.override
  MuscleGroupEdited createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static MuscleGroupEdited getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MuscleGroupEdited>(create);
  static MuscleGroupEdited? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  /// A new one of the person's own; not set, one that isn't there stays so.
  @$pb.TagNumber(2)
  $core.bool get create_2 => $_getBF(1);
  @$pb.TagNumber(2)
  set create_2($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasCreate_2() => $_has(1);
  @$pb.TagNumber(2)
  void clearCreate_2() => $_clearField(2);

  /// A standard one, back to how the app has it, before the rest.
  @$pb.TagNumber(3)
  $core.bool get reset => $_getBF(2);
  @$pb.TagNumber(3)
  set reset($core.bool value) => $_setBool(2, value);
  @$pb.TagNumber(3)
  $core.bool hasReset() => $_has(2);
  @$pb.TagNumber(3)
  void clearReset() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.String get name => $_getSZ(3);
  @$pb.TagNumber(4)
  set name($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasName() => $_has(3);
  @$pb.TagNumber(4)
  void clearName() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.String get shortName => $_getSZ(4);
  @$pb.TagNumber(5)
  set shortName($core.String value) => $_setString(4, value);
  @$pb.TagNumber(5)
  $core.bool hasShortName() => $_has(4);
  @$pb.TagNumber(5)
  void clearShortName() => $_clearField(5);

  /// Shown on Home, with a target the suggestion aims at.
  @$pb.TagNumber(6)
  $core.bool get onHome => $_getBF(5);
  @$pb.TagNumber(6)
  set onHome($core.bool value) => $_setBool(5, value);
  @$pb.TagNumber(6)
  $core.bool hasOnHome() => $_has(5);
  @$pb.TagNumber(6)
  void clearOnHome() => $_clearField(6);

  @$pb.TagNumber(7)
  SetBand get target => $_getN(6);
  @$pb.TagNumber(7)
  set target(SetBand value) => $_setField(7, value);
  @$pb.TagNumber(7)
  $core.bool hasTarget() => $_has(6);
  @$pb.TagNumber(7)
  void clearTarget() => $_clearField(7);
  @$pb.TagNumber(7)
  SetBand ensureTarget() => $_ensure(6);

  /// Back to the programme's target.
  @$pb.TagNumber(8)
  $core.bool get clearTarget_8 => $_getBF(7);
  @$pb.TagNumber(8)
  set clearTarget_8($core.bool value) => $_setBool(7, value);
  @$pb.TagNumber(8)
  $core.bool hasClearTarget_8() => $_has(7);
  @$pb.TagNumber(8)
  void clearClearTarget_8() => $_clearField(8);

  /// Muscles, by id.
  @$pb.TagNumber(9)
  $pb.PbList<$core.String> get addMuscles => $_getList(8);

  @$pb.TagNumber(10)
  $pb.PbList<$core.String> get removeMuscles => $_getList(9);
}

/// Sets a week.
class SetBand extends $pb.GeneratedMessage {
  factory SetBand({
    $core.int? low,
    $core.int? high,
  }) {
    final result = create();
    if (low != null) result.low = low;
    if (high != null) result.high = high;
    return result;
  }

  SetBand._();

  factory SetBand.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SetBand.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SetBand',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aI(1, _omitFieldNames ? '' : 'low')
    ..aI(2, _omitFieldNames ? '' : 'high')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetBand clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetBand copyWith(void Function(SetBand) updates) =>
      super.copyWith((message) => updates(message as SetBand)) as SetBand;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SetBand create() => SetBand._();
  @$core.override
  SetBand createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SetBand getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<SetBand>(create);
  static SetBand? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get low => $_getIZ(0);
  @$pb.TagNumber(1)
  set low($core.int value) => $_setSignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasLow() => $_has(0);
  @$pb.TagNumber(1)
  void clearLow() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get high => $_getIZ(1);
  @$pb.TagNumber(2)
  set high($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasHigh() => $_has(1);
  @$pb.TagNumber(2)
  void clearHigh() => $_clearField(2);
}

/// A group of the person's own, gone; a standard one only leaves Home.
class MuscleGroupRemoved extends $pb.GeneratedMessage {
  factory MuscleGroupRemoved({
    $core.String? id,
  }) {
    final result = create();
    if (id != null) result.id = id;
    return result;
  }

  MuscleGroupRemoved._();

  factory MuscleGroupRemoved.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory MuscleGroupRemoved.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MuscleGroupRemoved',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MuscleGroupRemoved clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MuscleGroupRemoved copyWith(void Function(MuscleGroupRemoved) updates) =>
      super.copyWith((message) => updates(message as MuscleGroupRemoved))
          as MuscleGroupRemoved;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static MuscleGroupRemoved create() => MuscleGroupRemoved._();
  @$core.override
  MuscleGroupRemoved createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static MuscleGroupRemoved getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MuscleGroupRemoved>(create);
  static MuscleGroupRemoved? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);
}

/// The groups in this order, any not named after, as they were.
class MuscleGroupsOrdered extends $pb.GeneratedMessage {
  factory MuscleGroupsOrdered({
    $core.Iterable<$core.String>? ids,
  }) {
    final result = create();
    if (ids != null) result.ids.addAll(ids);
    return result;
  }

  MuscleGroupsOrdered._();

  factory MuscleGroupsOrdered.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory MuscleGroupsOrdered.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MuscleGroupsOrdered',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPS(1, _omitFieldNames ? '' : 'ids')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MuscleGroupsOrdered clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MuscleGroupsOrdered copyWith(void Function(MuscleGroupsOrdered) updates) =>
      super.copyWith((message) => updates(message as MuscleGroupsOrdered))
          as MuscleGroupsOrdered;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static MuscleGroupsOrdered create() => MuscleGroupsOrdered._();
  @$core.override
  MuscleGroupsOrdered createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static MuscleGroupsOrdered getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MuscleGroupsOrdered>(create);
  static MuscleGroupsOrdered? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<$core.String> get ids => $_getList(0);
}

/// A kind no version writes or folds any more, kept so that no event's seq
/// moves: ProgramSuggested and SuggestionAnswered, what ChangeProposed and
/// ChangeAnswered were first. What it held is gone; nothing read it.
class Retired extends $pb.GeneratedMessage {
  factory Retired() => create();

  Retired._();

  factory Retired.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory Retired.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Retired',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Retired clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Retired copyWith(void Function(Retired) updates) =>
      super.copyWith((message) => updates(message as Retired)) as Retired;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static Retired create() => Retired._();
  @$core.override
  Retired createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static Retired getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<Retired>(create);
  static Retired? _defaultInstance;
}

const $core.bool _omitFieldNames =
    $core.bool.fromEnvironment('protobuf.omit_field_names');
const $core.bool _omitMessageNames =
    $core.bool.fromEnvironment('protobuf.omit_message_names');
