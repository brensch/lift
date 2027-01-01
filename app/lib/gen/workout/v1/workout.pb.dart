// This is a generated file - do not edit.
//
// Generated from workout/v1/workout.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports

import 'dart:core' as $core;

import 'package:fixnum/fixnum.dart' as $fixnum;
import 'package:protobuf/protobuf.dart' as $pb;

import 'settings.pbenum.dart' as $1;
import 'workout.pbenum.dart';

export 'package:protobuf/protobuf.dart' show GeneratedMessageGenericExtensions;

export 'workout.pbenum.dart';

class User extends $pb.GeneratedMessage {
  factory User({
    $core.String? id,
    $core.String? name,
    $fixnum.Int64? createdAt,
    $core.String? profileEmoji,
    $core.String? profileColorHex,
    $core.double? bodyWeightKg,
    $fixnum.Int64? bodyWeightSetAtMs,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (name != null) result.name = name;
    if (createdAt != null) result.createdAt = createdAt;
    if (profileEmoji != null) result.profileEmoji = profileEmoji;
    if (profileColorHex != null) result.profileColorHex = profileColorHex;
    if (bodyWeightKg != null) result.bodyWeightKg = bodyWeightKg;
    if (bodyWeightSetAtMs != null) result.bodyWeightSetAtMs = bodyWeightSetAtMs;
    return result;
  }

  User._();

  factory User.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory User.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'User',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aInt64(3, _omitFieldNames ? '' : 'createdAt')
    ..aOS(4, _omitFieldNames ? '' : 'profileEmoji')
    ..aOS(5, _omitFieldNames ? '' : 'profileColorHex')
    ..aD(6, _omitFieldNames ? '' : 'bodyWeightKg',
        fieldType: $pb.PbFieldType.OF)
    ..aInt64(7, _omitFieldNames ? '' : 'bodyWeightSetAtMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  User clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  User copyWith(void Function(User) updates) =>
      super.copyWith((message) => updates(message as User)) as User;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static User create() => User._();
  @$core.override
  User createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static User getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<User>(create);
  static User? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  @$pb.TagNumber(3)
  $fixnum.Int64 get createdAt => $_getI64(2);
  @$pb.TagNumber(3)
  set createdAt($fixnum.Int64 value) => $_setInt64(2, value);
  @$pb.TagNumber(3)
  $core.bool hasCreatedAt() => $_has(2);
  @$pb.TagNumber(3)
  void clearCreatedAt() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.String get profileEmoji => $_getSZ(3);
  @$pb.TagNumber(4)
  set profileEmoji($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasProfileEmoji() => $_has(3);
  @$pb.TagNumber(4)
  void clearProfileEmoji() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.String get profileColorHex => $_getSZ(4);
  @$pb.TagNumber(5)
  set profileColorHex($core.String value) => $_setString(4, value);
  @$pb.TagNumber(5)
  $core.bool hasProfileColorHex() => $_has(4);
  @$pb.TagNumber(5)
  void clearProfileColorHex() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.double get bodyWeightKg => $_getN(5);
  @$pb.TagNumber(6)
  set bodyWeightKg($core.double value) => $_setFloat(5, value);
  @$pb.TagNumber(6)
  $core.bool hasBodyWeightKg() => $_has(5);
  @$pb.TagNumber(6)
  void clearBodyWeightKg() => $_clearField(6);

  /// When that weight was set, unix ms: when it was sent, or for one read
  /// from Health, when Health measured it. 0 = never.
  @$pb.TagNumber(7)
  $fixnum.Int64 get bodyWeightSetAtMs => $_getI64(6);
  @$pb.TagNumber(7)
  set bodyWeightSetAtMs($fixnum.Int64 value) => $_setInt64(6, value);
  @$pb.TagNumber(7)
  $core.bool hasBodyWeightSetAtMs() => $_has(6);
  @$pb.TagNumber(7)
  void clearBodyWeightSetAtMs() => $_clearField(7);
}

class Workout extends $pb.GeneratedMessage {
  factory Workout({
    $core.String? id,
    $core.String? name,
    $fixnum.Int64? startedAtMs,
    $fixnum.Int64? endedAtMs,
    $core.String? sessionId,
    $core.String? templateId,
    $core.String? liftingSetId,
    $fixnum.Int64? liftingStartedAtMs,
    $core.String? motivation,
    $core.Iterable<WorkoutNote>? notes,
    $core.int? rating,
    $core.int? plannedSeconds,
    $core.String? motivationBy,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (name != null) result.name = name;
    if (startedAtMs != null) result.startedAtMs = startedAtMs;
    if (endedAtMs != null) result.endedAtMs = endedAtMs;
    if (sessionId != null) result.sessionId = sessionId;
    if (templateId != null) result.templateId = templateId;
    if (liftingSetId != null) result.liftingSetId = liftingSetId;
    if (liftingStartedAtMs != null)
      result.liftingStartedAtMs = liftingStartedAtMs;
    if (motivation != null) result.motivation = motivation;
    if (notes != null) result.notes.addAll(notes);
    if (rating != null) result.rating = rating;
    if (plannedSeconds != null) result.plannedSeconds = plannedSeconds;
    if (motivationBy != null) result.motivationBy = motivationBy;
    return result;
  }

  Workout._();

  factory Workout.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory Workout.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Workout',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aInt64(3, _omitFieldNames ? '' : 'startedAtMs')
    ..aInt64(4, _omitFieldNames ? '' : 'endedAtMs')
    ..aOS(5, _omitFieldNames ? '' : 'sessionId')
    ..aOS(6, _omitFieldNames ? '' : 'templateId')
    ..aOS(7, _omitFieldNames ? '' : 'liftingSetId')
    ..aInt64(8, _omitFieldNames ? '' : 'liftingStartedAtMs')
    ..aOS(9, _omitFieldNames ? '' : 'motivation')
    ..pPM<WorkoutNote>(10, _omitFieldNames ? '' : 'notes',
        subBuilder: WorkoutNote.create)
    ..aI(11, _omitFieldNames ? '' : 'rating')
    ..aI(12, _omitFieldNames ? '' : 'plannedSeconds')
    ..aOS(13, _omitFieldNames ? '' : 'motivationBy')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Workout clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Workout copyWith(void Function(Workout) updates) =>
      super.copyWith((message) => updates(message as Workout)) as Workout;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static Workout create() => Workout._();
  @$core.override
  Workout createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static Workout getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<Workout>(create);
  static Workout? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  @$pb.TagNumber(3)
  $fixnum.Int64 get startedAtMs => $_getI64(2);
  @$pb.TagNumber(3)
  set startedAtMs($fixnum.Int64 value) => $_setInt64(2, value);
  @$pb.TagNumber(3)
  $core.bool hasStartedAtMs() => $_has(2);
  @$pb.TagNumber(3)
  void clearStartedAtMs() => $_clearField(3);

  @$pb.TagNumber(4)
  $fixnum.Int64 get endedAtMs => $_getI64(3);
  @$pb.TagNumber(4)
  set endedAtMs($fixnum.Int64 value) => $_setInt64(3, value);
  @$pb.TagNumber(4)
  $core.bool hasEndedAtMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearEndedAtMs() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.String get sessionId => $_getSZ(4);
  @$pb.TagNumber(5)
  set sessionId($core.String value) => $_setString(4, value);
  @$pb.TagNumber(5)
  $core.bool hasSessionId() => $_has(4);
  @$pb.TagNumber(5)
  void clearSessionId() => $_clearField(5);

  /// The template this workout was started from ("" = started empty). Lets
  /// the app offer "update your template?" when the session diverged.
  @$pb.TagNumber(6)
  $core.String get templateId => $_getSZ(5);
  @$pb.TagNumber(6)
  set templateId($core.String value) => $_setString(5, value);
  @$pb.TagNumber(6)
  $core.bool hasTemplateId() => $_has(5);
  @$pb.TagNumber(6)
  void clearTemplateId() => $_clearField(6);

  /// The set being lifted: set by StartSet, cleared by its Done (or by
  /// removing the set). "" when nothing is in progress.
  @$pb.TagNumber(7)
  $core.String get liftingSetId => $_getSZ(6);
  @$pb.TagNumber(7)
  set liftingSetId($core.String value) => $_setString(6, value);
  @$pb.TagNumber(7)
  $core.bool hasLiftingSetId() => $_has(6);
  @$pb.TagNumber(7)
  void clearLiftingSetId() => $_clearField(7);

  @$pb.TagNumber(8)
  $fixnum.Int64 get liftingStartedAtMs => $_getI64(7);
  @$pb.TagNumber(8)
  set liftingStartedAtMs($fixnum.Int64 value) => $_setInt64(7, value);
  @$pb.TagNumber(8)
  $core.bool hasLiftingStartedAtMs() => $_has(7);
  @$pb.TagNumber(8)
  void clearLiftingStartedAtMs() => $_clearField(8);

  /// The workout's motivational quote, picked when it started and kept.
  @$pb.TagNumber(9)
  $core.String get motivation => $_getSZ(8);
  @$pb.TagNumber(9)
  set motivation($core.String value) => $_setString(8, value);
  @$pb.TagNumber(9)
  $core.bool hasMotivation() => $_has(8);
  @$pb.TagNumber(9)
  void clearMotivation() => $_clearField(9);

  /// What the person wrote down during it, oldest first.
  @$pb.TagNumber(10)
  $pb.PbList<WorkoutNote> get notes => $_getList(9);

  /// How it went, as they said when they saved it: 0 (cooked) to 4 (nice);
  /// unset when they didn't say.
  @$pb.TagNumber(11)
  $core.int get rating => $_getIZ(10);
  @$pb.TagNumber(11)
  set rating($core.int value) => $_setSignedInt32(10, value);
  @$pb.TagNumber(11)
  $core.bool hasRating() => $_has(10);
  @$pb.TagNumber(11)
  void clearRating() => $_clearField(11);

  /// What it was estimated to take when it started: the estimates of the
  /// lifts it started with, summed (ExercisePlan's estimated_seconds). 0 for
  /// one started empty or before this was kept.
  @$pb.TagNumber(12)
  $core.int get plannedSeconds => $_getIZ(11);
  @$pb.TagNumber(12)
  set plannedSeconds($core.int value) => $_setSignedInt32(11, value);
  @$pb.TagNumber(12)
  $core.bool hasPlannedSeconds() => $_has(11);
  @$pb.TagNumber(12)
  void clearPlannedSeconds() => $_clearField(12);

  /// Who came up with it, by username; "" for one from before that was kept.
  @$pb.TagNumber(13)
  $core.String get motivationBy => $_getSZ(12);
  @$pb.TagNumber(13)
  set motivationBy($core.String value) => $_setString(12, value);
  @$pb.TagNumber(13)
  $core.bool hasMotivationBy() => $_has(12);
  @$pb.TagNumber(13)
  void clearMotivationBy() => $_clearField(13);
}

/// A note written during a workout, against one of its sets or the whole
/// workout: shown in its log with what it is about, and kept with it in the
/// history.
class WorkoutNote extends $pb.GeneratedMessage {
  factory WorkoutNote({
    $core.String? id,
    $fixnum.Int64? atMs,
    $core.String? text,
    $core.String? setId,
    $core.bool? draft,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (atMs != null) result.atMs = atMs;
    if (text != null) result.text = text;
    if (setId != null) result.setId = setId;
    if (draft != null) result.draft = draft;
    return result;
  }

  WorkoutNote._();

  factory WorkoutNote.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WorkoutNote.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WorkoutNote',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aInt64(2, _omitFieldNames ? '' : 'atMs')
    ..aOS(3, _omitFieldNames ? '' : 'text')
    ..aOS(4, _omitFieldNames ? '' : 'setId')
    ..aOB(5, _omitFieldNames ? '' : 'draft')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutNote clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutNote copyWith(void Function(WorkoutNote) updates) =>
      super.copyWith((message) => updates(message as WorkoutNote))
          as WorkoutNote;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WorkoutNote create() => WorkoutNote._();
  @$core.override
  WorkoutNote createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WorkoutNote getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WorkoutNote>(create);
  static WorkoutNote? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  /// When it was written (Unix seconds).
  @$pb.TagNumber(2)
  $fixnum.Int64 get atMs => $_getI64(1);
  @$pb.TagNumber(2)
  set atMs($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasAtMs() => $_has(1);
  @$pb.TagNumber(2)
  void clearAtMs() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get text => $_getSZ(2);
  @$pb.TagNumber(3)
  set text($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasText() => $_has(2);
  @$pb.TagNumber(3)
  void clearText() => $_clearField(3);

  /// The proposed set it is about; "" for the whole workout.
  @$pb.TagNumber(4)
  $core.String get setId => $_getSZ(3);
  @$pb.TagNumber(4)
  set setId($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasSetId() => $_has(3);
  @$pb.TagNumber(4)
  void clearSetId() => $_clearField(4);

  /// Written but not submitted: left while being written, kept to go back
  /// to. Shown only in the workout's log.
  @$pb.TagNumber(5)
  $core.bool get draft => $_getBF(4);
  @$pb.TagNumber(5)
  set draft($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasDraft() => $_has(4);
  @$pb.TagNumber(5)
  void clearDraft() => $_clearField(5);
}

/// A note from an earlier workout on a lift in this one: what was written
/// about one of its sets, and that set.
class PastNote extends $pb.GeneratedMessage {
  factory PastNote({
    $core.String? exercise,
    $core.String? text,
    $fixnum.Int64? atMs,
    $core.String? workoutId,
    $core.double? weight,
    $core.int? reps,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    if (text != null) result.text = text;
    if (atMs != null) result.atMs = atMs;
    if (workoutId != null) result.workoutId = workoutId;
    if (weight != null) result.weight = weight;
    if (reps != null) result.reps = reps;
    return result;
  }

  PastNote._();

  factory PastNote.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory PastNote.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PastNote',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'exercise')
    ..aOS(2, _omitFieldNames ? '' : 'text')
    ..aInt64(3, _omitFieldNames ? '' : 'atMs')
    ..aOS(4, _omitFieldNames ? '' : 'workoutId')
    ..aD(5, _omitFieldNames ? '' : 'weight', fieldType: $pb.PbFieldType.OF)
    ..aI(6, _omitFieldNames ? '' : 'reps')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PastNote clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PastNote copyWith(void Function(PastNote) updates) =>
      super.copyWith((message) => updates(message as PastNote)) as PastNote;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static PastNote create() => PastNote._();
  @$core.override
  PastNote createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static PastNote getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<PastNote>(create);
  static PastNote? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get exercise => $_getSZ(0);
  @$pb.TagNumber(1)
  set exercise($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasExercise() => $_has(0);
  @$pb.TagNumber(1)
  void clearExercise() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get text => $_getSZ(1);
  @$pb.TagNumber(2)
  set text($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasText() => $_has(1);
  @$pb.TagNumber(2)
  void clearText() => $_clearField(2);

  @$pb.TagNumber(3)
  $fixnum.Int64 get atMs => $_getI64(2);
  @$pb.TagNumber(3)
  set atMs($fixnum.Int64 value) => $_setInt64(2, value);
  @$pb.TagNumber(3)
  $core.bool hasAtMs() => $_has(2);
  @$pb.TagNumber(3)
  void clearAtMs() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.String get workoutId => $_getSZ(3);
  @$pb.TagNumber(4)
  set workoutId($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasWorkoutId() => $_has(3);
  @$pb.TagNumber(4)
  void clearWorkoutId() => $_clearField(4);

  /// The set as done (or as planned, if it never was).
  @$pb.TagNumber(5)
  $core.double get weight => $_getN(4);
  @$pb.TagNumber(5)
  set weight($core.double value) => $_setFloat(4, value);
  @$pb.TagNumber(5)
  $core.bool hasWeight() => $_has(4);
  @$pb.TagNumber(5)
  void clearWeight() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.int get reps => $_getIZ(5);
  @$pb.TagNumber(6)
  set reps($core.int value) => $_setSignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasReps() => $_has(5);
  @$pb.TagNumber(6)
  void clearReps() => $_clearField(6);
}

/// Every note written about a set of one lift, newest first: read on the
/// phone only, for the lift's page of notes.
class ListExerciseNotesRequest extends $pb.GeneratedMessage {
  factory ListExerciseNotesRequest({
    $core.String? exercise,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    return result;
  }

  ListExerciseNotesRequest._();

  factory ListExerciseNotesRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListExerciseNotesRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListExerciseNotesRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'exercise')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListExerciseNotesRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListExerciseNotesRequest copyWith(
          void Function(ListExerciseNotesRequest) updates) =>
      super.copyWith((message) => updates(message as ListExerciseNotesRequest))
          as ListExerciseNotesRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListExerciseNotesRequest create() => ListExerciseNotesRequest._();
  @$core.override
  ListExerciseNotesRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListExerciseNotesRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListExerciseNotesRequest>(create);
  static ListExerciseNotesRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get exercise => $_getSZ(0);
  @$pb.TagNumber(1)
  set exercise($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasExercise() => $_has(0);
  @$pb.TagNumber(1)
  void clearExercise() => $_clearField(1);
}

class ListExerciseNotesResponse extends $pb.GeneratedMessage {
  factory ListExerciseNotesResponse({
    $core.Iterable<PastNote>? notes,
  }) {
    final result = create();
    if (notes != null) result.notes.addAll(notes);
    return result;
  }

  ListExerciseNotesResponse._();

  factory ListExerciseNotesResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListExerciseNotesResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListExerciseNotesResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<PastNote>(1, _omitFieldNames ? '' : 'notes',
        subBuilder: PastNote.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListExerciseNotesResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListExerciseNotesResponse copyWith(
          void Function(ListExerciseNotesResponse) updates) =>
      super.copyWith((message) => updates(message as ListExerciseNotesResponse))
          as ListExerciseNotesResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListExerciseNotesResponse create() => ListExerciseNotesResponse._();
  @$core.override
  ListExerciseNotesResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListExerciseNotesResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListExerciseNotesResponse>(create);
  static ListExerciseNotesResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<PastNote> get notes => $_getList(0);
}

class ProposedSet extends $pb.GeneratedMessage {
  factory ProposedSet({
    $core.String? id,
    $core.String? workoutId,
    $core.int? workoutOrder,
    $core.int? targetReps,
    $core.double? targetWeight,
    $core.bool? warmup,
    $core.int? restSeconds,
    $core.bool? cancelled,
    $core.bool? calibration,
    $core.bool? skipped,
    $core.String? exercise,
    SetRole? role,
    Measure? measure,
    $core.bool? perSide,
    $core.String? tempo,
    $core.String? group,
    $core.int? everySeconds,
    $core.double? fraction,
    OnMiss? onMiss,
    $core.String? missFrom,
    $core.double? weightBeforeMiss,
    $core.bool? restFixed,
    $core.int? repMs,
    SetStyle? style,
    $core.bool? offMeasure,
    $core.bool? ownWeight,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (workoutId != null) result.workoutId = workoutId;
    if (workoutOrder != null) result.workoutOrder = workoutOrder;
    if (targetReps != null) result.targetReps = targetReps;
    if (targetWeight != null) result.targetWeight = targetWeight;
    if (warmup != null) result.warmup = warmup;
    if (restSeconds != null) result.restSeconds = restSeconds;
    if (cancelled != null) result.cancelled = cancelled;
    if (calibration != null) result.calibration = calibration;
    if (skipped != null) result.skipped = skipped;
    if (exercise != null) result.exercise = exercise;
    if (role != null) result.role = role;
    if (measure != null) result.measure = measure;
    if (perSide != null) result.perSide = perSide;
    if (tempo != null) result.tempo = tempo;
    if (group != null) result.group = group;
    if (everySeconds != null) result.everySeconds = everySeconds;
    if (fraction != null) result.fraction = fraction;
    if (onMiss != null) result.onMiss = onMiss;
    if (missFrom != null) result.missFrom = missFrom;
    if (weightBeforeMiss != null) result.weightBeforeMiss = weightBeforeMiss;
    if (restFixed != null) result.restFixed = restFixed;
    if (repMs != null) result.repMs = repMs;
    if (style != null) result.style = style;
    if (offMeasure != null) result.offMeasure = offMeasure;
    if (ownWeight != null) result.ownWeight = ownWeight;
    return result;
  }

  ProposedSet._();

  factory ProposedSet.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ProposedSet.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ProposedSet',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aOS(2, _omitFieldNames ? '' : 'workoutId')
    ..aI(3, _omitFieldNames ? '' : 'workoutOrder')
    ..aI(5, _omitFieldNames ? '' : 'targetReps')
    ..aD(6, _omitFieldNames ? '' : 'targetWeight',
        fieldType: $pb.PbFieldType.OF)
    ..aOB(7, _omitFieldNames ? '' : 'warmup')
    ..aI(9, _omitFieldNames ? '' : 'restSeconds')
    ..aOB(11, _omitFieldNames ? '' : 'cancelled')
    ..aOB(15, _omitFieldNames ? '' : 'calibration')
    ..aOB(16, _omitFieldNames ? '' : 'skipped')
    ..aOS(17, _omitFieldNames ? '' : 'exercise')
    ..aE<SetRole>(18, _omitFieldNames ? '' : 'role', enumValues: SetRole.values)
    ..aE<Measure>(21, _omitFieldNames ? '' : 'measure',
        enumValues: Measure.values)
    ..aOB(22, _omitFieldNames ? '' : 'perSide')
    ..aOS(23, _omitFieldNames ? '' : 'tempo')
    ..aOS(24, _omitFieldNames ? '' : 'group')
    ..aI(25, _omitFieldNames ? '' : 'everySeconds')
    ..aD(26, _omitFieldNames ? '' : 'fraction', fieldType: $pb.PbFieldType.OF)
    ..aOM<OnMiss>(27, _omitFieldNames ? '' : 'onMiss',
        subBuilder: OnMiss.create)
    ..aOS(28, _omitFieldNames ? '' : 'missFrom')
    ..aD(29, _omitFieldNames ? '' : 'weightBeforeMiss',
        fieldType: $pb.PbFieldType.OF)
    ..aOB(30, _omitFieldNames ? '' : 'restFixed')
    ..aI(31, _omitFieldNames ? '' : 'repMs')
    ..aE<SetStyle>(32, _omitFieldNames ? '' : 'style',
        enumValues: SetStyle.values)
    ..aOB(33, _omitFieldNames ? '' : 'offMeasure')
    ..aOB(34, _omitFieldNames ? '' : 'ownWeight')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProposedSet clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProposedSet copyWith(void Function(ProposedSet) updates) =>
      super.copyWith((message) => updates(message as ProposedSet))
          as ProposedSet;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ProposedSet create() => ProposedSet._();
  @$core.override
  ProposedSet createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ProposedSet getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ProposedSet>(create);
  static ProposedSet? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get workoutId => $_getSZ(1);
  @$pb.TagNumber(2)
  set workoutId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasWorkoutId() => $_has(1);
  @$pb.TagNumber(2)
  void clearWorkoutId() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get workoutOrder => $_getIZ(2);
  @$pb.TagNumber(3)
  set workoutOrder($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasWorkoutOrder() => $_has(2);
  @$pb.TagNumber(3)
  void clearWorkoutOrder() => $_clearField(3);

  @$pb.TagNumber(5)
  $core.int get targetReps => $_getIZ(3);
  @$pb.TagNumber(5)
  set targetReps($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(5)
  $core.bool hasTargetReps() => $_has(3);
  @$pb.TagNumber(5)
  void clearTargetReps() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.double get targetWeight => $_getN(4);
  @$pb.TagNumber(6)
  set targetWeight($core.double value) => $_setFloat(4, value);
  @$pb.TagNumber(6)
  $core.bool hasTargetWeight() => $_has(4);
  @$pb.TagNumber(6)
  void clearTargetWeight() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.bool get warmup => $_getBF(5);
  @$pb.TagNumber(7)
  set warmup($core.bool value) => $_setBool(5, value);
  @$pb.TagNumber(7)
  $core.bool hasWarmup() => $_has(5);
  @$pb.TagNumber(7)
  void clearWarmup() => $_clearField(7);

  /// The rest after this set, in seconds (an exercise's last set rests the
  /// short between-exercise rest instead).
  @$pb.TagNumber(9)
  $core.int get restSeconds => $_getIZ(6);
  @$pb.TagNumber(9)
  set restSeconds($core.int value) => $_setSignedInt32(6, value);
  @$pb.TagNumber(9)
  $core.bool hasRestSeconds() => $_has(6);
  @$pb.TagNumber(9)
  void clearRestSeconds() => $_clearField(9);

  @$pb.TagNumber(11)
  $core.bool get cancelled => $_getBF(7);
  @$pb.TagNumber(11)
  set cancelled($core.bool value) => $_setBool(7, value);
  @$pb.TagNumber(11)
  $core.bool hasCancelled() => $_has(7);
  @$pb.TagNumber(11)
  void clearCancelled() => $_clearField(11);

  /// A calibration rung: a 5-rep set on the first session of a loaded
  /// exercise. Its reps decide the next rung or the working weight. Counts
  /// as a warmup for volume and summaries.
  @$pb.TagNumber(15)
  $core.bool get calibration => $_getBF(8);
  @$pb.TagNumber(15)
  set calibration($core.bool value) => $_setBool(8, value);
  @$pb.TagNumber(15)
  $core.bool hasCalibration() => $_has(8);
  @$pb.TagNumber(15)
  void clearCalibration() => $_clearField(15);

  /// A warmup the person chose not to do ("skip all warmups"). It stays in
  /// the plan and on screen, nothing waits on it, and it can still be done.
  @$pb.TagNumber(16)
  $core.bool get skipped => $_getBF(9);
  @$pb.TagNumber(16)
  set skipped($core.bool value) => $_setBool(9, value);
  @$pb.TagNumber(16)
  $core.bool hasSkipped() => $_has(9);
  @$pb.TagNumber(16)
  void clearSkipped() => $_clearField(16);

  @$pb.TagNumber(17)
  $core.String get exercise => $_getSZ(10);
  @$pb.TagNumber(17)
  set exercise($core.String value) => $_setString(10, value);
  @$pb.TagNumber(17)
  $core.bool hasExercise() => $_has(10);
  @$pb.TagNumber(17)
  void clearExercise() => $_clearField(17);

  /// What kind of set it is within its lift (docs/plans/set-types.md): a
  /// plain working set, a top set, a back-off, one for as many reps as you
  /// can, a drop after the set before it, or a mini-set (rest-pause,
  /// myo-reps, clusters). Warmups and rungs keep their own flags and are
  /// WORKING here.
  @$pb.TagNumber(18)
  SetRole get role => $_getN(11);
  @$pb.TagNumber(18)
  set role(SetRole value) => $_setField(18, value);
  @$pb.TagNumber(18)
  $core.bool hasRole() => $_has(11);
  @$pb.TagNumber(18)
  void clearRole() => $_clearField(18);

  /// What target_reps (and a completed set's actual_reps) counts.
  @$pb.TagNumber(21)
  Measure get measure => $_getN(12);
  @$pb.TagNumber(21)
  set measure(Measure value) => $_setField(21, value);
  @$pb.TagNumber(21)
  $core.bool hasMeasure() => $_has(12);
  @$pb.TagNumber(21)
  void clearMeasure() => $_clearField(21);

  /// Reps (or seconds, or metres) on each side.
  @$pb.TagNumber(22)
  $core.bool get perSide => $_getBF(13);
  @$pb.TagNumber(22)
  set perSide($core.bool value) => $_setBool(13, value);
  @$pb.TagNumber(22)
  $core.bool hasPerSide() => $_has(13);
  @$pb.TagNumber(22)
  void clearPerSide() => $_clearField(22);

  /// A cue shown with the set ("3-1-1"); never timed.
  @$pb.TagNumber(23)
  $core.String get tempo => $_getSZ(14);
  @$pb.TagNumber(23)
  set tempo($core.String value) => $_setString(14, value);
  @$pb.TagNumber(23)
  $core.bool hasTempo() => $_has(14);
  @$pb.TagNumber(23)
  void clearTempo() => $_clearField(23);

  /// The group (superset, circuit) its lift is in within this workout, or
  /// "": the group's sets alternate.
  @$pb.TagNumber(24)
  $core.String get group => $_getSZ(15);
  @$pb.TagNumber(24)
  set group($core.String value) => $_setString(15, value);
  @$pb.TagNumber(24)
  $core.bool hasGroup() => $_has(15);
  @$pb.TagNumber(24)
  void clearGroup() => $_clearField(24);

  /// EMOM: the next set starts this long after this one started. 0: none.
  @$pb.TagNumber(25)
  $core.int get everySeconds => $_getIZ(16);
  @$pb.TagNumber(25)
  set everySeconds($core.int value) => $_setSignedInt32(16, value);
  @$pb.TagNumber(25)
  $core.bool hasEverySeconds() => $_has(16);
  @$pb.TagNumber(25)
  void clearEverySeconds() => $_clearField(25);

  /// Its weight as a share of the lift's working weight (a back-off, a
  /// drop, a pyramid step): a new working weight scales it.
  @$pb.TagNumber(26)
  $core.double get fraction => $_getN(17);
  @$pb.TagNumber(26)
  set fraction($core.double value) => $_setFloat(17, value);
  @$pb.TagNumber(26)
  $core.bool hasFraction() => $_has(17);
  @$pb.TagNumber(26)
  void clearFraction() => $_clearField(26);

  /// What missing it changes for the rest of its lift (PlannedSet.on_miss).
  @$pb.TagNumber(27)
  OnMiss get onMiss => $_getN(18);
  @$pb.TagNumber(27)
  set onMiss(OnMiss value) => $_setField(27, value);
  @$pb.TagNumber(27)
  $core.bool hasOnMiss() => $_has(18);
  @$pb.TagNumber(27)
  void clearOnMiss() => $_clearField(27);
  @$pb.TagNumber(27)
  OnMiss ensureOnMiss() => $_ensure(18);

  /// The set whose miss lightened or dropped this one, and its weight
  /// before; a set put back to every rep restores it.
  @$pb.TagNumber(28)
  $core.String get missFrom => $_getSZ(19);
  @$pb.TagNumber(28)
  set missFrom($core.String value) => $_setString(19, value);
  @$pb.TagNumber(28)
  $core.bool hasMissFrom() => $_has(19);
  @$pb.TagNumber(28)
  void clearMissFrom() => $_clearField(28);

  @$pb.TagNumber(29)
  $core.double get weightBeforeMiss => $_getN(20);
  @$pb.TagNumber(29)
  set weightBeforeMiss($core.double value) => $_setFloat(20, value);
  @$pb.TagNumber(29)
  $core.bool hasWeightBeforeMiss() => $_has(20);
  @$pb.TagNumber(29)
  void clearWeightBeforeMiss() => $_clearField(29);

  /// Its rest was set by hand during the workout (PlanSetsRequest): it rests
  /// rest_seconds even as its lift's last set.
  @$pb.TagNumber(30)
  $core.bool get restFixed => $_getBF(21);
  @$pb.TagNumber(30)
  set restFixed($core.bool value) => $_setBool(21, value);
  @$pb.TagNumber(30)
  $core.bool hasRestFixed() => $_has(21);
  @$pb.TagNumber(30)
  void clearRestFixed() => $_clearField(30);

  /// Its pace: a rep every this many ms. 0: none.
  @$pb.TagNumber(31)
  $core.int get repMs => $_getIZ(22);
  @$pb.TagNumber(31)
  set repMs($core.int value) => $_setSignedInt32(22, value);
  @$pb.TagNumber(31)
  $core.bool hasRepMs() => $_has(22);
  @$pb.TagNumber(31)
  void clearRepMs() => $_clearField(31);

  @$pb.TagNumber(32)
  SetStyle get style => $_getN(23);
  @$pb.TagNumber(32)
  set style(SetStyle value) => $_setField(32, value);
  @$pb.TagNumber(32)
  $core.bool hasStyle() => $_has(23);
  @$pb.TagNumber(32)
  void clearStyle() => $_clearField(32);

  /// It isn't counted the way its lift is (a timed set of a lift done for
  /// reps, or pulses): it counts as a set, but its number and weight say
  /// nothing of the lift's strength, volume or records.
  @$pb.TagNumber(33)
  $core.bool get offMeasure => $_getBF(24);
  @$pb.TagNumber(33)
  set offMeasure($core.bool value) => $_setBool(24, value);
  @$pb.TagNumber(33)
  $core.bool hasOffMeasure() => $_has(24);
  @$pb.TagNumber(33)
  void clearOffMeasure() => $_clearField(33);

  /// Its weight was set for it alone, not the lift's nor its share of it: it
  /// says what was lifted, never what the lift goes on from.
  @$pb.TagNumber(34)
  $core.bool get ownWeight => $_getBF(25);
  @$pb.TagNumber(34)
  set ownWeight($core.bool value) => $_setBool(25, value);
  @$pb.TagNumber(34)
  $core.bool hasOwnWeight() => $_has(25);
  @$pb.TagNumber(34)
  void clearOwnWeight() => $_clearField(34);
}

class CompletedSet extends $pb.GeneratedMessage {
  factory CompletedSet({
    $core.String? id,
    $core.String? workoutId,
    $core.String? proposedSetId,
    $core.int? actualReps,
    $core.double? actualWeight,
    $fixnum.Int64? endedAtMs,
    $fixnum.Int64? restUntilMs,
    $fixnum.Int64? startedAtMs,
    RepsLeft? repsLeft,
    $core.double? jumpLb,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (workoutId != null) result.workoutId = workoutId;
    if (proposedSetId != null) result.proposedSetId = proposedSetId;
    if (actualReps != null) result.actualReps = actualReps;
    if (actualWeight != null) result.actualWeight = actualWeight;
    if (endedAtMs != null) result.endedAtMs = endedAtMs;
    if (restUntilMs != null) result.restUntilMs = restUntilMs;
    if (startedAtMs != null) result.startedAtMs = startedAtMs;
    if (repsLeft != null) result.repsLeft = repsLeft;
    if (jumpLb != null) result.jumpLb = jumpLb;
    return result;
  }

  CompletedSet._();

  factory CompletedSet.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory CompletedSet.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'CompletedSet',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aOS(2, _omitFieldNames ? '' : 'workoutId')
    ..aOS(3, _omitFieldNames ? '' : 'proposedSetId')
    ..aI(4, _omitFieldNames ? '' : 'actualReps')
    ..aD(5, _omitFieldNames ? '' : 'actualWeight',
        fieldType: $pb.PbFieldType.OF)
    ..aInt64(7, _omitFieldNames ? '' : 'endedAtMs')
    ..aInt64(8, _omitFieldNames ? '' : 'restUntilMs')
    ..aInt64(11, _omitFieldNames ? '' : 'startedAtMs')
    ..aE<RepsLeft>(12, _omitFieldNames ? '' : 'repsLeft',
        enumValues: RepsLeft.values)
    ..aD(13, _omitFieldNames ? '' : 'jumpLb', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  CompletedSet clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  CompletedSet copyWith(void Function(CompletedSet) updates) =>
      super.copyWith((message) => updates(message as CompletedSet))
          as CompletedSet;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static CompletedSet create() => CompletedSet._();
  @$core.override
  CompletedSet createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static CompletedSet getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<CompletedSet>(create);
  static CompletedSet? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get workoutId => $_getSZ(1);
  @$pb.TagNumber(2)
  set workoutId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasWorkoutId() => $_has(1);
  @$pb.TagNumber(2)
  void clearWorkoutId() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get proposedSetId => $_getSZ(2);
  @$pb.TagNumber(3)
  set proposedSetId($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasProposedSetId() => $_has(2);
  @$pb.TagNumber(3)
  void clearProposedSetId() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get actualReps => $_getIZ(3);
  @$pb.TagNumber(4)
  set actualReps($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasActualReps() => $_has(3);
  @$pb.TagNumber(4)
  void clearActualReps() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.double get actualWeight => $_getN(4);
  @$pb.TagNumber(5)
  set actualWeight($core.double value) => $_setFloat(4, value);
  @$pb.TagNumber(5)
  $core.bool hasActualWeight() => $_has(4);
  @$pb.TagNumber(5)
  void clearActualWeight() => $_clearField(5);

  @$pb.TagNumber(7)
  $fixnum.Int64 get endedAtMs => $_getI64(5);
  @$pb.TagNumber(7)
  set endedAtMs($fixnum.Int64 value) => $_setInt64(5, value);
  @$pb.TagNumber(7)
  $core.bool hasEndedAtMs() => $_has(5);
  @$pb.TagNumber(7)
  void clearEndedAtMs() => $_clearField(7);

  @$pb.TagNumber(8)
  $fixnum.Int64 get restUntilMs => $_getI64(6);
  @$pb.TagNumber(8)
  set restUntilMs($fixnum.Int64 value) => $_setInt64(6, value);
  @$pb.TagNumber(8)
  $core.bool hasRestUntilMs() => $_has(6);
  @$pb.TagNumber(8)
  void clearRestUntilMs() => $_clearField(8);

  /// When the set was started (its StartSet), 0 if it was done without
  /// one. Lifting is started_at → ended_at.
  @$pb.TagNumber(11)
  $fixnum.Int64 get startedAtMs => $_getI64(7);
  @$pb.TagNumber(11)
  set startedAtMs($fixnum.Int64 value) => $_setInt64(7, value);
  @$pb.TagNumber(11)
  $core.bool hasStartedAtMs() => $_has(7);
  @$pb.TagNumber(11)
  void clearStartedAtMs() => $_clearField(11);

  /// A calibration rung done in full: the user's answer to "how many more
  /// could you have done?" (AnswerRungRequest). Unspecified when unanswered.
  @$pb.TagNumber(12)
  RepsLeft get repsLeft => $_getN(8);
  @$pb.TagNumber(12)
  set repsLeft(RepsLeft value) => $_setField(12, value);
  @$pb.TagNumber(12)
  $core.bool hasRepsLeft() => $_has(8);
  @$pb.TagNumber(12)
  void clearRepsLeft() => $_clearField(12);

  /// A calibration rung done in full answered with a specific jump instead
  /// (AnswerRungRequest.jump_lb): the pounds added for the next rung. 0
  /// when not. At most one of reps_left and jump_lb is set.
  @$pb.TagNumber(13)
  $core.double get jumpLb => $_getN(9);
  @$pb.TagNumber(13)
  set jumpLb($core.double value) => $_setFloat(9, value);
  @$pb.TagNumber(13)
  $core.bool hasJumpLb() => $_has(9);
  @$pb.TagNumber(13)
  void clearJumpLb() => $_clearField(13);
}

/// One step of a decision, in the order the steps applied.
class PlanReason extends $pb.GeneratedMessage {
  factory PlanReason({
    PlanReasonKind? kind,
    $core.double? before,
    $core.double? after,
    $core.int? daysOff,
    $core.String? workoutId,
    $core.String? setId,
    $fixnum.Int64? atMs,
    PlanChangeCause? cause,
    $core.int? repsBefore,
    $core.int? repsAfter,
    $core.int? setsBefore,
    $core.int? setsAfter,
    $core.String? rule,
    $core.String? text,
    $core.int? count,
    $core.int? of,
  }) {
    final result = create();
    if (kind != null) result.kind = kind;
    if (before != null) result.before = before;
    if (after != null) result.after = after;
    if (daysOff != null) result.daysOff = daysOff;
    if (workoutId != null) result.workoutId = workoutId;
    if (setId != null) result.setId = setId;
    if (atMs != null) result.atMs = atMs;
    if (cause != null) result.cause = cause;
    if (repsBefore != null) result.repsBefore = repsBefore;
    if (repsAfter != null) result.repsAfter = repsAfter;
    if (setsBefore != null) result.setsBefore = setsBefore;
    if (setsAfter != null) result.setsAfter = setsAfter;
    if (rule != null) result.rule = rule;
    if (text != null) result.text = text;
    if (count != null) result.count = count;
    if (of != null) result.of = of;
    return result;
  }

  PlanReason._();

  factory PlanReason.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory PlanReason.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PlanReason',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aE<PlanReasonKind>(1, _omitFieldNames ? '' : 'kind',
        enumValues: PlanReasonKind.values)
    ..aD(2, _omitFieldNames ? '' : 'before', fieldType: $pb.PbFieldType.OF)
    ..aD(3, _omitFieldNames ? '' : 'after', fieldType: $pb.PbFieldType.OF)
    ..aI(4, _omitFieldNames ? '' : 'daysOff')
    ..aOS(5, _omitFieldNames ? '' : 'workoutId')
    ..aOS(6, _omitFieldNames ? '' : 'setId')
    ..aInt64(7, _omitFieldNames ? '' : 'atMs')
    ..aE<PlanChangeCause>(11, _omitFieldNames ? '' : 'cause',
        enumValues: PlanChangeCause.values)
    ..aI(12, _omitFieldNames ? '' : 'repsBefore')
    ..aI(13, _omitFieldNames ? '' : 'repsAfter')
    ..aI(14, _omitFieldNames ? '' : 'setsBefore')
    ..aI(15, _omitFieldNames ? '' : 'setsAfter')
    ..aOS(16, _omitFieldNames ? '' : 'rule')
    ..aOS(17, _omitFieldNames ? '' : 'text')
    ..aI(18, _omitFieldNames ? '' : 'count')
    ..aI(19, _omitFieldNames ? '' : 'of')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlanReason clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlanReason copyWith(void Function(PlanReason) updates) =>
      super.copyWith((message) => updates(message as PlanReason)) as PlanReason;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static PlanReason create() => PlanReason._();
  @$core.override
  PlanReason createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static PlanReason getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PlanReason>(create);
  static PlanReason? _defaultInstance;

  @$pb.TagNumber(1)
  PlanReasonKind get kind => $_getN(0);
  @$pb.TagNumber(1)
  set kind(PlanReasonKind value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasKind() => $_has(0);
  @$pb.TagNumber(1)
  void clearKind() => $_clearField(1);

  /// The estimated max (rep max for bodyweight) before and after the step.
  /// FIRST_TIME: the starting weight and the ramp's first rung.
  @$pb.TagNumber(2)
  $core.double get before => $_getN(1);
  @$pb.TagNumber(2)
  set before($core.double value) => $_setFloat(1, value);
  @$pb.TagNumber(2)
  $core.bool hasBefore() => $_has(1);
  @$pb.TagNumber(2)
  void clearBefore() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.double get after => $_getN(2);
  @$pb.TagNumber(3)
  set after($core.double value) => $_setFloat(2, value);
  @$pb.TagNumber(3)
  $core.bool hasAfter() => $_has(2);
  @$pb.TagNumber(3)
  void clearAfter() => $_clearField(3);

  /// TIME_OFF: whole days since the lift was done.
  @$pb.TagNumber(4)
  $core.int get daysOff => $_getIZ(3);
  @$pb.TagNumber(4)
  set daysOff($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasDaysOff() => $_has(3);
  @$pb.TagNumber(4)
  void clearDaysOff() => $_clearField(4);

  /// MAX_UP, MAX_FROM_MISS, HELD: the session it follows; MAX_FROM_MISS
  /// the set that showed the max.
  @$pb.TagNumber(5)
  $core.String get workoutId => $_getSZ(4);
  @$pb.TagNumber(5)
  set workoutId($core.String value) => $_setString(4, value);
  @$pb.TagNumber(5)
  $core.bool hasWorkoutId() => $_has(4);
  @$pb.TagNumber(5)
  void clearWorkoutId() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.String get setId => $_getSZ(5);
  @$pb.TagNumber(6)
  set setId($core.String value) => $_setString(5, value);
  @$pb.TagNumber(6)
  $core.bool hasSetId() => $_has(5);
  @$pb.TagNumber(6)
  void clearSetId() => $_clearField(6);

  /// When the step's source happened (Unix seconds): the session's end, or
  /// the override.
  @$pb.TagNumber(7)
  $fixnum.Int64 get atMs => $_getI64(6);
  @$pb.TagNumber(7)
  set atMs($fixnum.Int64 value) => $_setInt64(6, value);
  @$pb.TagNumber(7)
  $core.bool hasAtMs() => $_has(6);
  @$pb.TagNumber(7)
  void clearAtMs() => $_clearField(7);

  /// WEIGHT_UP .. SAME_AS_LAST: why, and last time's reps and sets against
  /// this plan's. HELD: STOPPED_EARLY or RUSHED, or unspecified (a lowered
  /// weight).
  @$pb.TagNumber(11)
  PlanChangeCause get cause => $_getN(7);
  @$pb.TagNumber(11)
  set cause(PlanChangeCause value) => $_setField(11, value);
  @$pb.TagNumber(11)
  $core.bool hasCause() => $_has(7);
  @$pb.TagNumber(11)
  void clearCause() => $_clearField(11);

  @$pb.TagNumber(12)
  $core.int get repsBefore => $_getIZ(8);
  @$pb.TagNumber(12)
  set repsBefore($core.int value) => $_setSignedInt32(8, value);
  @$pb.TagNumber(12)
  $core.bool hasRepsBefore() => $_has(8);
  @$pb.TagNumber(12)
  void clearRepsBefore() => $_clearField(12);

  @$pb.TagNumber(13)
  $core.int get repsAfter => $_getIZ(9);
  @$pb.TagNumber(13)
  set repsAfter($core.int value) => $_setSignedInt32(9, value);
  @$pb.TagNumber(13)
  $core.bool hasRepsAfter() => $_has(9);
  @$pb.TagNumber(13)
  void clearRepsAfter() => $_clearField(13);

  @$pb.TagNumber(14)
  $core.int get setsBefore => $_getIZ(10);
  @$pb.TagNumber(14)
  set setsBefore($core.int value) => $_setSignedInt32(10, value);
  @$pb.TagNumber(14)
  $core.bool hasSetsBefore() => $_has(10);
  @$pb.TagNumber(14)
  void clearSetsBefore() => $_clearField(14);

  @$pb.TagNumber(15)
  $core.int get setsAfter => $_getIZ(11);
  @$pb.TagNumber(15)
  set setsAfter($core.int value) => $_setSignedInt32(11, value);
  @$pb.TagNumber(15)
  $core.bool hasSetsAfter() => $_has(11);
  @$pb.TagNumber(15)
  void clearSetsAfter() => $_clearField(15);

  /// RULE, FALLBACK: the progression's name in the program, and its note
  /// (or, FALLBACK, what went wrong).
  @$pb.TagNumber(16)
  $core.String get rule => $_getSZ(12);
  @$pb.TagNumber(16)
  set rule($core.String value) => $_setString(12, value);
  @$pb.TagNumber(16)
  $core.bool hasRule() => $_has(12);
  @$pb.TagNumber(16)
  void clearRule() => $_clearField(16);

  @$pb.TagNumber(17)
  $core.String get text => $_getSZ(13);
  @$pb.TagNumber(17)
  set text($core.String value) => $_setString(13, value);
  @$pb.TagNumber(17)
  $core.bool hasText() => $_has(13);
  @$pb.TagNumber(17)
  void clearText() => $_clearField(17);

  /// DELOAD: the sessions missed in a row. CYCLE_STEP: the step, from 1, of
  /// `of`.
  @$pb.TagNumber(18)
  $core.int get count => $_getIZ(14);
  @$pb.TagNumber(18)
  set count($core.int value) => $_setSignedInt32(14, value);
  @$pb.TagNumber(18)
  $core.bool hasCount() => $_has(14);
  @$pb.TagNumber(18)
  void clearCount() => $_clearField(18);

  @$pb.TagNumber(19)
  $core.int get of => $_getIZ(15);
  @$pb.TagNumber(19)
  set of($core.int value) => $_setSignedInt32(15, value);
  @$pb.TagNumber(19)
  $core.bool hasOf() => $_has(15);
  @$pb.TagNumber(19)
  void clearOf() => $_clearField(19);
}

/// How many steps of its own progression a lift moves after a session with
/// every rep hit, by how the person said it went.
class AnswerSteps extends $pb.GeneratedMessage {
  factory AnswerSteps({
    $core.int? easy,
    $core.int? perfect,
    $core.int? hard,
  }) {
    final result = create();
    if (easy != null) result.easy = easy;
    if (perfect != null) result.perfect = perfect;
    if (hard != null) result.hard = hard;
    return result;
  }

  AnswerSteps._();

  factory AnswerSteps.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory AnswerSteps.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'AnswerSteps',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aI(1, _omitFieldNames ? '' : 'easy')
    ..aI(2, _omitFieldNames ? '' : 'perfect')
    ..aI(3, _omitFieldNames ? '' : 'hard')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AnswerSteps clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AnswerSteps copyWith(void Function(AnswerSteps) updates) =>
      super.copyWith((message) => updates(message as AnswerSteps))
          as AnswerSteps;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static AnswerSteps create() => AnswerSteps._();
  @$core.override
  AnswerSteps createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static AnswerSteps getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<AnswerSteps>(create);
  static AnswerSteps? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get easy => $_getIZ(0);
  @$pb.TagNumber(1)
  set easy($core.int value) => $_setSignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasEasy() => $_has(0);
  @$pb.TagNumber(1)
  void clearEasy() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get perfect => $_getIZ(1);
  @$pb.TagNumber(2)
  set perfect($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasPerfect() => $_has(1);
  @$pb.TagNumber(2)
  void clearPerfect() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get hard => $_getIZ(2);
  @$pb.TagNumber(3)
  set hard($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasHard() => $_has(2);
  @$pb.TagNumber(3)
  void clearHard() => $_clearField(3);
}

/// One set of a lift's laid-out shape, relative to its working weight: what
/// a program's scheme made of the rule's sets, reps and weight.
class PlannedSet extends $pb.GeneratedMessage {
  factory PlannedSet({
    SetRole? role,
    $core.int? reps,
    $core.double? fraction,
    $core.int? restSeconds,
    $core.int? everySeconds,
    OnMiss? onMiss,
    Measure? measure,
    $core.int? repMs,
    SetStyle? style,
    $core.double? weight,
  }) {
    final result = create();
    if (role != null) result.role = role;
    if (reps != null) result.reps = reps;
    if (fraction != null) result.fraction = fraction;
    if (restSeconds != null) result.restSeconds = restSeconds;
    if (everySeconds != null) result.everySeconds = everySeconds;
    if (onMiss != null) result.onMiss = onMiss;
    if (measure != null) result.measure = measure;
    if (repMs != null) result.repMs = repMs;
    if (style != null) result.style = style;
    if (weight != null) result.weight = weight;
    return result;
  }

  PlannedSet._();

  factory PlannedSet.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory PlannedSet.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PlannedSet',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aE<SetRole>(1, _omitFieldNames ? '' : 'role', enumValues: SetRole.values)
    ..aI(2, _omitFieldNames ? '' : 'reps')
    ..aD(3, _omitFieldNames ? '' : 'fraction', fieldType: $pb.PbFieldType.OF)
    ..aI(6, _omitFieldNames ? '' : 'restSeconds')
    ..aI(7, _omitFieldNames ? '' : 'everySeconds')
    ..aOM<OnMiss>(8, _omitFieldNames ? '' : 'onMiss', subBuilder: OnMiss.create)
    ..aE<Measure>(9, _omitFieldNames ? '' : 'measure',
        enumValues: Measure.values)
    ..aI(10, _omitFieldNames ? '' : 'repMs')
    ..aE<SetStyle>(11, _omitFieldNames ? '' : 'style',
        enumValues: SetStyle.values)
    ..aD(12, _omitFieldNames ? '' : 'weight', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlannedSet clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlannedSet copyWith(void Function(PlannedSet) updates) =>
      super.copyWith((message) => updates(message as PlannedSet)) as PlannedSet;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static PlannedSet create() => PlannedSet._();
  @$core.override
  PlannedSet createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static PlannedSet getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PlannedSet>(create);
  static PlannedSet? _defaultInstance;

  @$pb.TagNumber(1)
  SetRole get role => $_getN(0);
  @$pb.TagNumber(1)
  set role(SetRole value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasRole() => $_has(0);
  @$pb.TagNumber(1)
  void clearRole() => $_clearField(1);

  /// The number for this set: reps, seconds or metres, by the measure.
  @$pb.TagNumber(2)
  $core.int get reps => $_getIZ(1);
  @$pb.TagNumber(2)
  set reps($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasReps() => $_has(1);
  @$pb.TagNumber(2)
  void clearReps() => $_clearField(2);

  /// Of the working weight; a drop's is already multiplied through the sets
  /// before it.
  @$pb.TagNumber(3)
  $core.double get fraction => $_getN(2);
  @$pb.TagNumber(3)
  set fraction($core.double value) => $_setFloat(2, value);
  @$pb.TagNumber(3)
  $core.bool hasFraction() => $_has(2);
  @$pb.TagNumber(3)
  void clearFraction() => $_clearField(3);

  @$pb.TagNumber(6)
  $core.int get restSeconds => $_getIZ(3);
  @$pb.TagNumber(6)
  set restSeconds($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(6)
  $core.bool hasRestSeconds() => $_has(3);
  @$pb.TagNumber(6)
  void clearRestSeconds() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.int get everySeconds => $_getIZ(4);
  @$pb.TagNumber(7)
  set everySeconds($core.int value) => $_setSignedInt32(4, value);
  @$pb.TagNumber(7)
  $core.bool hasEverySeconds() => $_has(4);
  @$pb.TagNumber(7)
  void clearEverySeconds() => $_clearField(7);

  /// What missing this set changes for the rest of its lift; unset: nothing.
  @$pb.TagNumber(8)
  OnMiss get onMiss => $_getN(5);
  @$pb.TagNumber(8)
  set onMiss(OnMiss value) => $_setField(8, value);
  @$pb.TagNumber(8)
  $core.bool hasOnMiss() => $_has(5);
  @$pb.TagNumber(8)
  void clearOnMiss() => $_clearField(8);
  @$pb.TagNumber(8)
  OnMiss ensureOnMiss() => $_ensure(5);

  /// What its number counts; unset: as the lift's.
  @$pb.TagNumber(9)
  Measure get measure => $_getN(6);
  @$pb.TagNumber(9)
  set measure(Measure value) => $_setField(9, value);
  @$pb.TagNumber(9)
  $core.bool hasMeasure() => $_has(6);
  @$pb.TagNumber(9)
  void clearMeasure() => $_clearField(9);

  /// Its pace: a rep every this many ms; unset: the lift's; 0: none.
  @$pb.TagNumber(10)
  $core.int get repMs => $_getIZ(7);
  @$pb.TagNumber(10)
  set repMs($core.int value) => $_setSignedInt32(7, value);
  @$pb.TagNumber(10)
  $core.bool hasRepMs() => $_has(7);
  @$pb.TagNumber(10)
  void clearRepMs() => $_clearField(10);

  @$pb.TagNumber(11)
  SetStyle get style => $_getN(8);
  @$pb.TagNumber(11)
  set style(SetStyle value) => $_setField(11, value);
  @$pb.TagNumber(11)
  $core.bool hasStyle() => $_has(8);
  @$pb.TagNumber(11)
  void clearStyle() => $_clearField(11);

  /// Its weight as given (lb), in place of its share of the lift's; 0: the
  /// share.
  @$pb.TagNumber(12)
  $core.double get weight => $_getN(9);
  @$pb.TagNumber(12)
  set weight($core.double value) => $_setFloat(9, value);
  @$pb.TagNumber(12)
  $core.bool hasWeight() => $_has(9);
  @$pb.TagNumber(12)
  void clearWeight() => $_clearField(12);
}

/// What a set missed (logged short of its target) changes for the rest of
/// its lift in that workout. A set put back to every rep takes it back.
class OnMiss extends $pb.GeneratedMessage {
  factory OnMiss({
    $core.int? restSeconds,
    $core.double? fraction,
    $core.bool? stop,
  }) {
    final result = create();
    if (restSeconds != null) result.restSeconds = restSeconds;
    if (fraction != null) result.fraction = fraction;
    if (stop != null) result.stop = stop;
    return result;
  }

  OnMiss._();

  factory OnMiss.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory OnMiss.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'OnMiss',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aI(1, _omitFieldNames ? '' : 'restSeconds')
    ..aD(2, _omitFieldNames ? '' : 'fraction', fieldType: $pb.PbFieldType.OF)
    ..aOB(3, _omitFieldNames ? '' : 'stop')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  OnMiss clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  OnMiss copyWith(void Function(OnMiss) updates) =>
      super.copyWith((message) => updates(message as OnMiss)) as OnMiss;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static OnMiss create() => OnMiss._();
  @$core.override
  OnMiss createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static OnMiss getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<OnMiss>(create);
  static OnMiss? _defaultInstance;

  /// The rest after the missed set; 0: its usual rest.
  @$pb.TagNumber(1)
  $core.int get restSeconds => $_getIZ(0);
  @$pb.TagNumber(1)
  set restSeconds($core.int value) => $_setSignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRestSeconds() => $_has(0);
  @$pb.TagNumber(1)
  void clearRestSeconds() => $_clearField(1);

  /// The lift's sets still to do, at this share of their weight; 0: as they
  /// are.
  @$pb.TagNumber(2)
  $core.double get fraction => $_getN(1);
  @$pb.TagNumber(2)
  set fraction($core.double value) => $_setFloat(1, value);
  @$pb.TagNumber(2)
  $core.bool hasFraction() => $_has(1);
  @$pb.TagNumber(2)
  void clearFraction() => $_clearField(2);

  /// The lift's sets still to do are dropped.
  @$pb.TagNumber(3)
  $core.bool get stop => $_getBF(2);
  @$pb.TagNumber(3)
  set stop($core.bool value) => $_setBool(2, value);
  @$pb.TagNumber(3)
  $core.bool hasStop() => $_has(2);
  @$pb.TagNumber(3)
  void clearStop() => $_clearField(3);
}

/// What one lift is given in a workout: everything its sets are laid out
/// from.
class ExerciseDecision extends $pb.GeneratedMessage {
  factory ExerciseDecision({
    $core.int? sets,
    $core.int? reps,
    $core.double? weight,
    $core.int? restSeconds,
    $core.bool? warmups,
    $core.int? repLow,
    $core.int? repHigh,
    $core.double? max,
    $core.bool? calibration,
    $core.int? estimatedSeconds,
    $core.Iterable<PlanReason>? reasons,
    $core.String? exercise,
    $core.String? progressionKind,
    $core.Iterable<PlannedSet>? schemeSets,
    Measure? measure,
    $core.bool? perSide,
    $core.String? tempo,
    $core.String? group,
    $core.String? scheme,
    $core.String? phaseId,
    $core.double? scale,
    AnswerSteps? answers,
    $core.String? hint,
    $core.int? repMs,
  }) {
    final result = create();
    if (sets != null) result.sets = sets;
    if (reps != null) result.reps = reps;
    if (weight != null) result.weight = weight;
    if (restSeconds != null) result.restSeconds = restSeconds;
    if (warmups != null) result.warmups = warmups;
    if (repLow != null) result.repLow = repLow;
    if (repHigh != null) result.repHigh = repHigh;
    if (max != null) result.max = max;
    if (calibration != null) result.calibration = calibration;
    if (estimatedSeconds != null) result.estimatedSeconds = estimatedSeconds;
    if (reasons != null) result.reasons.addAll(reasons);
    if (exercise != null) result.exercise = exercise;
    if (progressionKind != null) result.progressionKind = progressionKind;
    if (schemeSets != null) result.schemeSets.addAll(schemeSets);
    if (measure != null) result.measure = measure;
    if (perSide != null) result.perSide = perSide;
    if (tempo != null) result.tempo = tempo;
    if (group != null) result.group = group;
    if (scheme != null) result.scheme = scheme;
    if (phaseId != null) result.phaseId = phaseId;
    if (scale != null) result.scale = scale;
    if (answers != null) result.answers = answers;
    if (hint != null) result.hint = hint;
    if (repMs != null) result.repMs = repMs;
    return result;
  }

  ExerciseDecision._();

  factory ExerciseDecision.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ExerciseDecision.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ExerciseDecision',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aI(2, _omitFieldNames ? '' : 'sets')
    ..aI(3, _omitFieldNames ? '' : 'reps')
    ..aD(4, _omitFieldNames ? '' : 'weight', fieldType: $pb.PbFieldType.OF)
    ..aI(5, _omitFieldNames ? '' : 'restSeconds')
    ..aOB(6, _omitFieldNames ? '' : 'warmups')
    ..aI(7, _omitFieldNames ? '' : 'repLow')
    ..aI(8, _omitFieldNames ? '' : 'repHigh')
    ..aD(9, _omitFieldNames ? '' : 'max', fieldType: $pb.PbFieldType.OF)
    ..aOB(10, _omitFieldNames ? '' : 'calibration')
    ..aI(12, _omitFieldNames ? '' : 'estimatedSeconds')
    ..pPM<PlanReason>(13, _omitFieldNames ? '' : 'reasons',
        subBuilder: PlanReason.create)
    ..aOS(14, _omitFieldNames ? '' : 'exercise')
    ..aOS(16, _omitFieldNames ? '' : 'progressionKind')
    ..pPM<PlannedSet>(17, _omitFieldNames ? '' : 'schemeSets',
        subBuilder: PlannedSet.create)
    ..aE<Measure>(18, _omitFieldNames ? '' : 'measure',
        enumValues: Measure.values)
    ..aOB(19, _omitFieldNames ? '' : 'perSide')
    ..aOS(20, _omitFieldNames ? '' : 'tempo')
    ..aOS(21, _omitFieldNames ? '' : 'group')
    ..aOS(22, _omitFieldNames ? '' : 'scheme')
    ..aOS(23, _omitFieldNames ? '' : 'phaseId')
    ..aD(24, _omitFieldNames ? '' : 'scale', fieldType: $pb.PbFieldType.OF)
    ..aOM<AnswerSteps>(25, _omitFieldNames ? '' : 'answers',
        subBuilder: AnswerSteps.create)
    ..aOS(26, _omitFieldNames ? '' : 'hint')
    ..aI(27, _omitFieldNames ? '' : 'repMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseDecision clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseDecision copyWith(void Function(ExerciseDecision) updates) =>
      super.copyWith((message) => updates(message as ExerciseDecision))
          as ExerciseDecision;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ExerciseDecision create() => ExerciseDecision._();
  @$core.override
  ExerciseDecision createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ExerciseDecision getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ExerciseDecision>(create);
  static ExerciseDecision? _defaultInstance;

  @$pb.TagNumber(2)
  $core.int get sets => $_getIZ(0);
  @$pb.TagNumber(2)
  set sets($core.int value) => $_setSignedInt32(0, value);
  @$pb.TagNumber(2)
  $core.bool hasSets() => $_has(0);
  @$pb.TagNumber(2)
  void clearSets() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get reps => $_getIZ(1);
  @$pb.TagNumber(3)
  set reps($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(3)
  $core.bool hasReps() => $_has(1);
  @$pb.TagNumber(3)
  void clearReps() => $_clearField(3);

  /// lb; 0 for bodyweight. A calibration ramp's first rung.
  @$pb.TagNumber(4)
  $core.double get weight => $_getN(2);
  @$pb.TagNumber(4)
  set weight($core.double value) => $_setFloat(2, value);
  @$pb.TagNumber(4)
  $core.bool hasWeight() => $_has(2);
  @$pb.TagNumber(4)
  void clearWeight() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get restSeconds => $_getIZ(3);
  @$pb.TagNumber(5)
  set restSeconds($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(5)
  $core.bool hasRestSeconds() => $_has(3);
  @$pb.TagNumber(5)
  void clearRestSeconds() => $_clearField(5);

  /// A warmup ladder before the working sets.
  @$pb.TagNumber(6)
  $core.bool get warmups => $_getBF(4);
  @$pb.TagNumber(6)
  set warmups($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(6)
  $core.bool hasWarmups() => $_has(4);
  @$pb.TagNumber(6)
  void clearWarmups() => $_clearField(6);

  /// The rep range the progression works in; a ramp settles inside it.
  @$pb.TagNumber(7)
  $core.int get repLow => $_getIZ(5);
  @$pb.TagNumber(7)
  set repLow($core.int value) => $_setSignedInt32(5, value);
  @$pb.TagNumber(7)
  $core.bool hasRepLow() => $_has(5);
  @$pb.TagNumber(7)
  void clearRepLow() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.int get repHigh => $_getIZ(6);
  @$pb.TagNumber(8)
  set repHigh($core.int value) => $_setSignedInt32(6, value);
  @$pb.TagNumber(8)
  $core.bool hasRepHigh() => $_has(6);
  @$pb.TagNumber(8)
  void clearRepHigh() => $_clearField(8);

  /// The estimated max (rep max for bodyweight) this was planned from; 0
  /// when not known yet (never done).
  @$pb.TagNumber(9)
  $core.double get max => $_getN(7);
  @$pb.TagNumber(9)
  set max($core.double value) => $_setFloat(7, value);
  @$pb.TagNumber(9)
  $core.bool hasMax() => $_has(7);
  @$pb.TagNumber(9)
  void clearMax() => $_clearField(9);

  /// Never done, loaded: the sets start with a calibration ramp of rungs
  /// from `weight`, and the working sets follow from the max it finds.
  @$pb.TagNumber(10)
  $core.bool get calibration => $_getBF(8);
  @$pb.TagNumber(10)
  set calibration($core.bool value) => $_setBool(8, value);
  @$pb.TagNumber(10)
  $core.bool hasCalibration() => $_has(8);
  @$pb.TagNumber(10)
  void clearCalibration() => $_clearField(10);

  /// This lift's share of the workout's estimated length: its sets, its
  /// warmups, and the move to it from the lift before.
  @$pb.TagNumber(12)
  $core.int get estimatedSeconds => $_getIZ(9);
  @$pb.TagNumber(12)
  set estimatedSeconds($core.int value) => $_setSignedInt32(9, value);
  @$pb.TagNumber(12)
  $core.bool hasEstimatedSeconds() => $_has(9);
  @$pb.TagNumber(12)
  void clearEstimatedSeconds() => $_clearField(12);

  @$pb.TagNumber(13)
  $pb.PbList<PlanReason> get reasons => $_getList(10);

  @$pb.TagNumber(14)
  $core.String get exercise => $_getSZ(11);
  @$pb.TagNumber(14)
  set exercise($core.String value) => $_setString(11, value);
  @$pb.TagNumber(14)
  $core.bool hasExercise() => $_has(11);
  @$pb.TagNumber(14)
  void clearExercise() => $_clearField(14);

  /// The progression it was planned by: `estimated_max`, `linear`,
  /// `double`, `fixed`, `cycle`, `formula` or `percent_of_max`.
  @$pb.TagNumber(16)
  $core.String get progressionKind => $_getSZ(12);
  @$pb.TagNumber(16)
  set progressionKind($core.String value) => $_setString(12, value);
  @$pb.TagNumber(16)
  $core.bool hasProgressionKind() => $_has(12);
  @$pb.TagNumber(16)
  void clearProgressionKind() => $_clearField(16);

  /// The sets one by one, when the program's scheme isn't straight sets or
  /// the lift is in a group. Empty: `sets` identical sets of `reps` at
  /// `weight`, resting `rest_seconds`, as every decision before schemes.
  @$pb.TagNumber(17)
  $pb.PbList<PlannedSet> get schemeSets => $_getList(13);

  @$pb.TagNumber(18)
  Measure get measure => $_getN(14);
  @$pb.TagNumber(18)
  set measure(Measure value) => $_setField(18, value);
  @$pb.TagNumber(18)
  $core.bool hasMeasure() => $_has(14);
  @$pb.TagNumber(18)
  void clearMeasure() => $_clearField(18);

  @$pb.TagNumber(19)
  $core.bool get perSide => $_getBF(15);
  @$pb.TagNumber(19)
  set perSide($core.bool value) => $_setBool(15, value);
  @$pb.TagNumber(19)
  $core.bool hasPerSide() => $_has(15);
  @$pb.TagNumber(19)
  void clearPerSide() => $_clearField(19);

  @$pb.TagNumber(20)
  $core.String get tempo => $_getSZ(16);
  @$pb.TagNumber(20)
  set tempo($core.String value) => $_setString(16, value);
  @$pb.TagNumber(20)
  $core.bool hasTempo() => $_has(16);
  @$pb.TagNumber(20)
  void clearTempo() => $_clearField(20);

  /// Its group within the workout ("" for none): the group's sets alternate.
  @$pb.TagNumber(21)
  $core.String get group => $_getSZ(17);
  @$pb.TagNumber(21)
  set group($core.String value) => $_setString(17, value);
  @$pb.TagNumber(21)
  $core.bool hasGroup() => $_has(17);
  @$pb.TagNumber(21)
  void clearGroup() => $_clearField(21);

  /// The scheme's name in the program, for reading the plan back.
  @$pb.TagNumber(22)
  $core.String get scheme => $_getSZ(18);
  @$pb.TagNumber(22)
  set scheme($core.String value) => $_setString(18, value);
  @$pb.TagNumber(22)
  $core.bool hasScheme() => $_has(18);
  @$pb.TagNumber(22)
  void clearScheme() => $_clearField(22);

  /// The phase it was planned in ("" outside phases) and that phase's
  /// scale (1 outside phases; a deload's 0.6). A session planned below 1
  /// moves neither the max nor the lift's progression.
  @$pb.TagNumber(23)
  $core.String get phaseId => $_getSZ(19);
  @$pb.TagNumber(23)
  set phaseId($core.String value) => $_setString(19, value);
  @$pb.TagNumber(23)
  $core.bool hasPhaseId() => $_has(19);
  @$pb.TagNumber(23)
  void clearPhaseId() => $_clearField(23);

  @$pb.TagNumber(24)
  $core.double get scale => $_getN(20);
  @$pb.TagNumber(24)
  set scale($core.double value) => $_setFloat(20, value);
  @$pb.TagNumber(24)
  $core.bool hasScale() => $_has(20);
  @$pb.TagNumber(24)
  void clearScale() => $_clearField(24);

  /// What an answer to how it went does. Unset: the lift isn't asked about.
  @$pb.TagNumber(25)
  AnswerSteps get answers => $_getN(21);
  @$pb.TagNumber(25)
  set answers(AnswerSteps value) => $_setField(25, value);
  @$pb.TagNumber(25)
  $core.bool hasAnswers() => $_has(21);
  @$pb.TagNumber(25)
  void clearAnswers() => $_clearField(25);
  @$pb.TagNumber(25)
  AnswerSteps ensureAnswers() => $_ensure(21);

  /// A line shown under the lift's name while it is done ("Aim to leave 2
  /// reps in the tank on each set."), or "".
  @$pb.TagNumber(26)
  $core.String get hint => $_getSZ(22);
  @$pb.TagNumber(26)
  set hint($core.String value) => $_setString(22, value);
  @$pb.TagNumber(26)
  $core.bool hasHint() => $_has(22);
  @$pb.TagNumber(26)
  void clearHint() => $_clearField(26);

  /// Its sets' pace: a rep every this many ms. 0: none.
  @$pb.TagNumber(27)
  $core.int get repMs => $_getIZ(23);
  @$pb.TagNumber(27)
  set repMs($core.int value) => $_setSignedInt32(23, value);
  @$pb.TagNumber(27)
  $core.bool hasRepMs() => $_has(23);
  @$pb.TagNumber(27)
  void clearRepMs() => $_clearField(27);
}

/// A weight changed during a workout, and why.
class WeightChange extends $pb.GeneratedMessage {
  factory WeightChange({
    $fixnum.Int64? atMs,
    $core.String? fromSetId,
    $core.double? before,
    $core.double? after,
    WeightChangeCause? cause,
  }) {
    final result = create();
    if (atMs != null) result.atMs = atMs;
    if (fromSetId != null) result.fromSetId = fromSetId;
    if (before != null) result.before = before;
    if (after != null) result.after = after;
    if (cause != null) result.cause = cause;
    return result;
  }

  WeightChange._();

  factory WeightChange.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WeightChange.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WeightChange',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aInt64(1, _omitFieldNames ? '' : 'atMs')
    ..aOS(2, _omitFieldNames ? '' : 'fromSetId')
    ..aD(3, _omitFieldNames ? '' : 'before', fieldType: $pb.PbFieldType.OF)
    ..aD(4, _omitFieldNames ? '' : 'after', fieldType: $pb.PbFieldType.OF)
    ..aE<WeightChangeCause>(5, _omitFieldNames ? '' : 'cause',
        enumValues: WeightChangeCause.values)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WeightChange clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WeightChange copyWith(void Function(WeightChange) updates) =>
      super.copyWith((message) => updates(message as WeightChange))
          as WeightChange;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WeightChange create() => WeightChange._();
  @$core.override
  WeightChange createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WeightChange getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WeightChange>(create);
  static WeightChange? _defaultInstance;

  @$pb.TagNumber(1)
  $fixnum.Int64 get atMs => $_getI64(0);
  @$pb.TagNumber(1)
  set atMs($fixnum.Int64 value) => $_setInt64(0, value);
  @$pb.TagNumber(1)
  $core.bool hasAtMs() => $_has(0);
  @$pb.TagNumber(1)
  void clearAtMs() => $_clearField(1);

  /// The first set the new weight applies to (CORRECTION: the set fixed).
  @$pb.TagNumber(2)
  $core.String get fromSetId => $_getSZ(1);
  @$pb.TagNumber(2)
  set fromSetId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasFromSetId() => $_has(1);
  @$pb.TagNumber(2)
  void clearFromSetId() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.double get before => $_getN(2);
  @$pb.TagNumber(3)
  set before($core.double value) => $_setFloat(2, value);
  @$pb.TagNumber(3)
  $core.bool hasBefore() => $_has(2);
  @$pb.TagNumber(3)
  void clearBefore() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.double get after => $_getN(3);
  @$pb.TagNumber(4)
  set after($core.double value) => $_setFloat(3, value);
  @$pb.TagNumber(4)
  $core.bool hasAfter() => $_has(3);
  @$pb.TagNumber(4)
  void clearAfter() => $_clearField(4);

  @$pb.TagNumber(5)
  WeightChangeCause get cause => $_getN(4);
  @$pb.TagNumber(5)
  set cause(WeightChangeCause value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasCause() => $_has(4);
  @$pb.TagNumber(5)
  void clearCause() => $_clearField(5);
}

/// One exercise in a workout: the decision it started from, then every
/// change to its weight, in order.
class ExerciseLog extends $pb.GeneratedMessage {
  factory ExerciseLog({
    ExerciseDecision? decision,
    $core.Iterable<WeightChange>? changes,
    LiftAnswer? answer,
    $core.double? liftWeight,
  }) {
    final result = create();
    if (decision != null) result.decision = decision;
    if (changes != null) result.changes.addAll(changes);
    if (answer != null) result.answer = answer;
    if (liftWeight != null) result.liftWeight = liftWeight;
    return result;
  }

  ExerciseLog._();

  factory ExerciseLog.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ExerciseLog.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ExerciseLog',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<ExerciseDecision>(1, _omitFieldNames ? '' : 'decision',
        subBuilder: ExerciseDecision.create)
    ..pPM<WeightChange>(2, _omitFieldNames ? '' : 'changes',
        subBuilder: WeightChange.create)
    ..aE<LiftAnswer>(3, _omitFieldNames ? '' : 'answer',
        enumValues: LiftAnswer.values)
    ..aD(4, _omitFieldNames ? '' : 'liftWeight', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseLog clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseLog copyWith(void Function(ExerciseLog) updates) =>
      super.copyWith((message) => updates(message as ExerciseLog))
          as ExerciseLog;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ExerciseLog create() => ExerciseLog._();
  @$core.override
  ExerciseLog createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ExerciseLog getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ExerciseLog>(create);
  static ExerciseLog? _defaultInstance;

  @$pb.TagNumber(1)
  ExerciseDecision get decision => $_getN(0);
  @$pb.TagNumber(1)
  set decision(ExerciseDecision value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasDecision() => $_has(0);
  @$pb.TagNumber(1)
  void clearDecision() => $_clearField(1);
  @$pb.TagNumber(1)
  ExerciseDecision ensureDecision() => $_ensure(0);

  @$pb.TagNumber(2)
  $pb.PbList<WeightChange> get changes => $_getList(1);

  /// How the person said it went (AnswerLiftRequest).
  @$pb.TagNumber(3)
  LiftAnswer get answer => $_getN(2);
  @$pb.TagNumber(3)
  set answer(LiftAnswer value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasAnswer() => $_has(2);
  @$pb.TagNumber(3)
  void clearAnswer() => $_clearField(3);

  /// The weight (lb) the lift goes on from, said by a change of its sets'
  /// weights kept in the programme (LiftWeight). Unset: what was lifted says.
  @$pb.TagNumber(4)
  $core.double get liftWeight => $_getN(3);
  @$pb.TagNumber(4)
  set liftWeight($core.double value) => $_setFloat(3, value);
  @$pb.TagNumber(4)
  $core.bool hasLiftWeight() => $_has(3);
  @$pb.TagNumber(4)
  void clearLiftWeight() => $_clearField(4);
}

/// What a lift whose sets are all done would be given next time, in the same
/// workout, if this one ended now.
class NextTime extends $pb.GeneratedMessage {
  factory NextTime({
    $core.String? exercise,
    $core.double? weight,
    $core.int? reps,
    $core.int? sets,
    $core.bool? asks,
    LiftAnswer? answer,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    if (weight != null) result.weight = weight;
    if (reps != null) result.reps = reps;
    if (sets != null) result.sets = sets;
    if (asks != null) result.asks = asks;
    if (answer != null) result.answer = answer;
    return result;
  }

  NextTime._();

  factory NextTime.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory NextTime.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'NextTime',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'exercise')
    ..aD(2, _omitFieldNames ? '' : 'weight', fieldType: $pb.PbFieldType.OF)
    ..aI(3, _omitFieldNames ? '' : 'reps')
    ..aI(4, _omitFieldNames ? '' : 'sets')
    ..aOB(5, _omitFieldNames ? '' : 'asks')
    ..aE<LiftAnswer>(6, _omitFieldNames ? '' : 'answer',
        enumValues: LiftAnswer.values)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  NextTime clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  NextTime copyWith(void Function(NextTime) updates) =>
      super.copyWith((message) => updates(message as NextTime)) as NextTime;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static NextTime create() => NextTime._();
  @$core.override
  NextTime createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static NextTime getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<NextTime>(create);
  static NextTime? _defaultInstance;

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

  /// The program lets the person say how it went: every rep was hit, and an
  /// answer moves the lift. It can be said, and said again, until the
  /// workout ends (AnswerLiftRequest).
  @$pb.TagNumber(5)
  $core.bool get asks => $_getBF(4);
  @$pb.TagNumber(5)
  set asks($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasAsks() => $_has(4);
  @$pb.TagNumber(5)
  void clearAsks() => $_clearField(5);

  @$pb.TagNumber(6)
  LiftAnswer get answer => $_getN(5);
  @$pb.TagNumber(6)
  set answer(LiftAnswer value) => $_setField(6, value);
  @$pb.TagNumber(6)
  $core.bool hasAnswer() => $_has(5);
  @$pb.TagNumber(6)
  void clearAnswer() => $_clearField(6);
}

/// The decision an exercise would get if a workout started now, as every
/// screen shows it.
class ExercisePlan extends $pb.GeneratedMessage {
  factory ExercisePlan({
    ExerciseDecision? decision,
    $core.bool? overridden,
    EquipmentKind? equipment,
    $fixnum.Int64? lastPerformedAtMs,
    $core.double? step,
    $core.bool? oneDumbbell,
  }) {
    final result = create();
    if (decision != null) result.decision = decision;
    if (overridden != null) result.overridden = overridden;
    if (equipment != null) result.equipment = equipment;
    if (lastPerformedAtMs != null) result.lastPerformedAtMs = lastPerformedAtMs;
    if (step != null) result.step = step;
    if (oneDumbbell != null) result.oneDumbbell = oneDumbbell;
    return result;
  }

  ExercisePlan._();

  factory ExercisePlan.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ExercisePlan.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ExercisePlan',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<ExerciseDecision>(1, _omitFieldNames ? '' : 'decision',
        subBuilder: ExerciseDecision.create)
    ..aOB(2, _omitFieldNames ? '' : 'overridden')
    ..aE<EquipmentKind>(4, _omitFieldNames ? '' : 'equipment',
        enumValues: EquipmentKind.values)
    ..aInt64(5, _omitFieldNames ? '' : 'lastPerformedAtMs')
    ..aD(7, _omitFieldNames ? '' : 'step', fieldType: $pb.PbFieldType.OF)
    ..aOB(9, _omitFieldNames ? '' : 'oneDumbbell')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExercisePlan clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExercisePlan copyWith(void Function(ExercisePlan) updates) =>
      super.copyWith((message) => updates(message as ExercisePlan))
          as ExercisePlan;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ExercisePlan create() => ExercisePlan._();
  @$core.override
  ExercisePlan createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ExercisePlan getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ExercisePlan>(create);
  static ExercisePlan? _defaultInstance;

  @$pb.TagNumber(1)
  ExerciseDecision get decision => $_getN(0);
  @$pb.TagNumber(1)
  set decision(ExerciseDecision value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasDecision() => $_has(0);
  @$pb.TagNumber(1)
  void clearDecision() => $_clearField(1);
  @$pb.TagNumber(1)
  ExerciseDecision ensureDecision() => $_ensure(0);

  /// The user has set it by hand (an override is the latest word on it).
  @$pb.TagNumber(2)
  $core.bool get overridden => $_getBF(1);
  @$pb.TagNumber(2)
  set overridden($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasOverridden() => $_has(1);
  @$pb.TagNumber(2)
  void clearOverridden() => $_clearField(2);

  @$pb.TagNumber(4)
  EquipmentKind get equipment => $_getN(2);
  @$pb.TagNumber(4)
  set equipment(EquipmentKind value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasEquipment() => $_has(2);
  @$pb.TagNumber(4)
  void clearEquipment() => $_clearField(4);

  /// When it was last done (the session's end), 0 = never.
  @$pb.TagNumber(5)
  $fixnum.Int64 get lastPerformedAtMs => $_getI64(3);
  @$pb.TagNumber(5)
  set lastPerformedAtMs($fixnum.Int64 value) => $_setInt64(3, value);
  @$pb.TagNumber(5)
  $core.bool hasLastPerformedAtMs() => $_has(3);
  @$pb.TagNumber(5)
  void clearLastPerformedAtMs() => $_clearField(5);

  /// One step of its weight (lb): what it goes up by. 0 for bodyweight,
  /// which goes up in reps. A dumbbell lift's is one dumbbell's.
  @$pb.TagNumber(7)
  $core.double get step => $_getN(4);
  @$pb.TagNumber(7)
  set step($core.double value) => $_setFloat(4, value);
  @$pb.TagNumber(7)
  $core.bool hasStep() => $_has(4);
  @$pb.TagNumber(7)
  void clearStep() => $_clearField(7);

  /// A dumbbell lift done with one dumbbell. Otherwise a dumbbell lift is a
  /// pair, and its weight is each dumbbell's.
  @$pb.TagNumber(9)
  $core.bool get oneDumbbell => $_getBF(5);
  @$pb.TagNumber(9)
  set oneDumbbell($core.bool value) => $_setBool(5, value);
  @$pb.TagNumber(9)
  $core.bool hasOneDumbbell() => $_has(5);
  @$pb.TagNumber(9)
  void clearOneDumbbell() => $_clearField(9);
}

class StartWorkoutRequest extends $pb.GeneratedMessage {
  factory StartWorkoutRequest({
    $core.String? name,
    $fixnum.Int64? startedAtMs,
    $core.String? templateId,
    $core.String? motivation,
    $core.Iterable<$core.String>? exercises,
    $core.String? motivationBy,
  }) {
    final result = create();
    if (name != null) result.name = name;
    if (startedAtMs != null) result.startedAtMs = startedAtMs;
    if (templateId != null) result.templateId = templateId;
    if (motivation != null) result.motivation = motivation;
    if (exercises != null) result.exercises.addAll(exercises);
    if (motivationBy != null) result.motivationBy = motivationBy;
    return result;
  }

  StartWorkoutRequest._();

  factory StartWorkoutRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory StartWorkoutRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'StartWorkoutRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'name')
    ..aInt64(3, _omitFieldNames ? '' : 'startedAtMs')
    ..aOS(4, _omitFieldNames ? '' : 'templateId')
    ..aOS(8, _omitFieldNames ? '' : 'motivation')
    ..pPS(9, _omitFieldNames ? '' : 'exercises')
    ..aOS(10, _omitFieldNames ? '' : 'motivationBy')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  StartWorkoutRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  StartWorkoutRequest copyWith(void Function(StartWorkoutRequest) updates) =>
      super.copyWith((message) => updates(message as StartWorkoutRequest))
          as StartWorkoutRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static StartWorkoutRequest create() => StartWorkoutRequest._();
  @$core.override
  StartWorkoutRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static StartWorkoutRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<StartWorkoutRequest>(create);
  static StartWorkoutRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get name => $_getSZ(0);
  @$pb.TagNumber(1)
  set name($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasName() => $_has(0);
  @$pb.TagNumber(1)
  void clearName() => $_clearField(1);

  @$pb.TagNumber(3)
  $fixnum.Int64 get startedAtMs => $_getI64(1);
  @$pb.TagNumber(3)
  set startedAtMs($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(3)
  $core.bool hasStartedAtMs() => $_has(1);
  @$pb.TagNumber(3)
  void clearStartedAtMs() => $_clearField(3);

  /// The template it starts from ("" = none); names the workout.
  @$pb.TagNumber(4)
  $core.String get templateId => $_getSZ(2);
  @$pb.TagNumber(4)
  set templateId($core.String value) => $_setString(2, value);
  @$pb.TagNumber(4)
  $core.bool hasTemplateId() => $_has(2);
  @$pb.TagNumber(4)
  void clearTemplateId() => $_clearField(4);

  /// The workout's motivational quote, picked by the app; kept as given.
  @$pb.TagNumber(8)
  $core.String get motivation => $_getSZ(3);
  @$pb.TagNumber(8)
  set motivation($core.String value) => $_setString(3, value);
  @$pb.TagNumber(8)
  $core.bool hasMotivation() => $_has(3);
  @$pb.TagNumber(8)
  void clearMotivation() => $_clearField(8);

  /// The exercises, in order; empty means the template's.
  @$pb.TagNumber(9)
  $pb.PbList<$core.String> get exercises => $_getList(4);

  /// Who came up with it, by username.
  @$pb.TagNumber(10)
  $core.String get motivationBy => $_getSZ(5);
  @$pb.TagNumber(10)
  set motivationBy($core.String value) => $_setString(5, value);
  @$pb.TagNumber(10)
  $core.bool hasMotivationBy() => $_has(5);
  @$pb.TagNumber(10)
  void clearMotivationBy() => $_clearField(10);
}

class StartWorkoutResponse extends $pb.GeneratedMessage {
  factory StartWorkoutResponse({
    $core.String? id,
    Workout? workout,
    $core.Iterable<ProposedSet>? proposedSets,
    $core.Iterable<CompletedSet>? completedSets,
    ProposedSet? nextUpSet,
    WorkoutStateSnapshot? stateSnapshot,
    $core.Iterable<ExerciseLog>? exerciseLogs,
    $core.Iterable<ExerciseInfo>? exercises,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (workout != null) result.workout = workout;
    if (proposedSets != null) result.proposedSets.addAll(proposedSets);
    if (completedSets != null) result.completedSets.addAll(completedSets);
    if (nextUpSet != null) result.nextUpSet = nextUpSet;
    if (stateSnapshot != null) result.stateSnapshot = stateSnapshot;
    if (exerciseLogs != null) result.exerciseLogs.addAll(exerciseLogs);
    if (exercises != null) result.exercises.addAll(exercises);
    return result;
  }

  StartWorkoutResponse._();

  factory StartWorkoutResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory StartWorkoutResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'StartWorkoutResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aOM<Workout>(2, _omitFieldNames ? '' : 'workout',
        subBuilder: Workout.create)
    ..pPM<ProposedSet>(4, _omitFieldNames ? '' : 'proposedSets',
        subBuilder: ProposedSet.create)
    ..pPM<CompletedSet>(5, _omitFieldNames ? '' : 'completedSets',
        subBuilder: CompletedSet.create)
    ..aOM<ProposedSet>(6, _omitFieldNames ? '' : 'nextUpSet',
        subBuilder: ProposedSet.create)
    ..aOM<WorkoutStateSnapshot>(7, _omitFieldNames ? '' : 'stateSnapshot',
        subBuilder: WorkoutStateSnapshot.create)
    ..pPM<ExerciseLog>(9, _omitFieldNames ? '' : 'exerciseLogs',
        subBuilder: ExerciseLog.create)
    ..pPM<ExerciseInfo>(10, _omitFieldNames ? '' : 'exercises',
        subBuilder: ExerciseInfo.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  StartWorkoutResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  StartWorkoutResponse copyWith(void Function(StartWorkoutResponse) updates) =>
      super.copyWith((message) => updates(message as StartWorkoutResponse))
          as StartWorkoutResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static StartWorkoutResponse create() => StartWorkoutResponse._();
  @$core.override
  StartWorkoutResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static StartWorkoutResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<StartWorkoutResponse>(create);
  static StartWorkoutResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  Workout get workout => $_getN(1);
  @$pb.TagNumber(2)
  set workout(Workout value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasWorkout() => $_has(1);
  @$pb.TagNumber(2)
  void clearWorkout() => $_clearField(2);
  @$pb.TagNumber(2)
  Workout ensureWorkout() => $_ensure(1);

  @$pb.TagNumber(4)
  $pb.PbList<ProposedSet> get proposedSets => $_getList(2);

  @$pb.TagNumber(5)
  $pb.PbList<CompletedSet> get completedSets => $_getList(3);

  @$pb.TagNumber(6)
  ProposedSet get nextUpSet => $_getN(4);
  @$pb.TagNumber(6)
  set nextUpSet(ProposedSet value) => $_setField(6, value);
  @$pb.TagNumber(6)
  $core.bool hasNextUpSet() => $_has(4);
  @$pb.TagNumber(6)
  void clearNextUpSet() => $_clearField(6);
  @$pb.TagNumber(6)
  ProposedSet ensureNextUpSet() => $_ensure(4);

  @$pb.TagNumber(7)
  WorkoutStateSnapshot get stateSnapshot => $_getN(5);
  @$pb.TagNumber(7)
  set stateSnapshot(WorkoutStateSnapshot value) => $_setField(7, value);
  @$pb.TagNumber(7)
  $core.bool hasStateSnapshot() => $_has(5);
  @$pb.TagNumber(7)
  void clearStateSnapshot() => $_clearField(7);
  @$pb.TagNumber(7)
  WorkoutStateSnapshot ensureStateSnapshot() => $_ensure(5);

  @$pb.TagNumber(9)
  $pb.PbList<ExerciseLog> get exerciseLogs => $_getList(6);

  /// As GetWorkoutResponse.exercises.
  @$pb.TagNumber(10)
  $pb.PbList<ExerciseInfo> get exercises => $_getList(7);
}

class GetWorkoutRequest extends $pb.GeneratedMessage {
  factory GetWorkoutRequest({
    $core.String? workoutId,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    return result;
  }

  GetWorkoutRequest._();

  factory GetWorkoutRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetWorkoutRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetWorkoutRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetWorkoutRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetWorkoutRequest copyWith(void Function(GetWorkoutRequest) updates) =>
      super.copyWith((message) => updates(message as GetWorkoutRequest))
          as GetWorkoutRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetWorkoutRequest create() => GetWorkoutRequest._();
  @$core.override
  GetWorkoutRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetWorkoutRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetWorkoutRequest>(create);
  static GetWorkoutRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);
}

/// The rollup for one exercise within a workout (working sets only).
class ExerciseSummary extends $pb.GeneratedMessage {
  factory ExerciseSummary({
    $core.int? totalSets,
    $core.int? totalReps,
    $core.double? totalVolume,
    $core.double? heaviestSetWeight,
    $core.double? estimatedMaxAfter,
    $core.String? exercise,
    $core.String? name,
  }) {
    final result = create();
    if (totalSets != null) result.totalSets = totalSets;
    if (totalReps != null) result.totalReps = totalReps;
    if (totalVolume != null) result.totalVolume = totalVolume;
    if (heaviestSetWeight != null) result.heaviestSetWeight = heaviestSetWeight;
    if (estimatedMaxAfter != null) result.estimatedMaxAfter = estimatedMaxAfter;
    if (exercise != null) result.exercise = exercise;
    if (name != null) result.name = name;
    return result;
  }

  ExerciseSummary._();

  factory ExerciseSummary.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ExerciseSummary.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ExerciseSummary',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aI(2, _omitFieldNames ? '' : 'totalSets')
    ..aI(3, _omitFieldNames ? '' : 'totalReps')
    ..aD(4, _omitFieldNames ? '' : 'totalVolume', fieldType: $pb.PbFieldType.OF)
    ..aD(6, _omitFieldNames ? '' : 'heaviestSetWeight',
        fieldType: $pb.PbFieldType.OF)
    ..aD(7, _omitFieldNames ? '' : 'estimatedMaxAfter',
        fieldType: $pb.PbFieldType.OF)
    ..aOS(8, _omitFieldNames ? '' : 'exercise')
    ..aOS(9, _omitFieldNames ? '' : 'name')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseSummary clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseSummary copyWith(void Function(ExerciseSummary) updates) =>
      super.copyWith((message) => updates(message as ExerciseSummary))
          as ExerciseSummary;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ExerciseSummary create() => ExerciseSummary._();
  @$core.override
  ExerciseSummary createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ExerciseSummary getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ExerciseSummary>(create);
  static ExerciseSummary? _defaultInstance;

  @$pb.TagNumber(2)
  $core.int get totalSets => $_getIZ(0);
  @$pb.TagNumber(2)
  set totalSets($core.int value) => $_setSignedInt32(0, value);
  @$pb.TagNumber(2)
  $core.bool hasTotalSets() => $_has(0);
  @$pb.TagNumber(2)
  void clearTotalSets() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get totalReps => $_getIZ(1);
  @$pb.TagNumber(3)
  set totalReps($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(3)
  $core.bool hasTotalReps() => $_has(1);
  @$pb.TagNumber(3)
  void clearTotalReps() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.double get totalVolume => $_getN(2);
  @$pb.TagNumber(4)
  set totalVolume($core.double value) => $_setFloat(2, value);
  @$pb.TagNumber(4)
  $core.bool hasTotalVolume() => $_has(2);
  @$pb.TagNumber(4)
  void clearTotalVolume() => $_clearField(4);

  @$pb.TagNumber(6)
  $core.double get heaviestSetWeight => $_getN(3);
  @$pb.TagNumber(6)
  set heaviestSetWeight($core.double value) => $_setFloat(3, value);
  @$pb.TagNumber(6)
  $core.bool hasHeaviestSetWeight() => $_has(3);
  @$pb.TagNumber(6)
  void clearHeaviestSetWeight() => $_clearField(6);

  /// The lift's estimated max after this session (lb); 0 = none. Filled
  /// in a GetWorkoutResponse.
  @$pb.TagNumber(7)
  $core.double get estimatedMaxAfter => $_getN(4);
  @$pb.TagNumber(7)
  set estimatedMaxAfter($core.double value) => $_setFloat(4, value);
  @$pb.TagNumber(7)
  $core.bool hasEstimatedMaxAfter() => $_has(4);
  @$pb.TagNumber(7)
  void clearEstimatedMaxAfter() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.String get exercise => $_getSZ(5);
  @$pb.TagNumber(8)
  set exercise($core.String value) => $_setString(5, value);
  @$pb.TagNumber(8)
  $core.bool hasExercise() => $_has(5);
  @$pb.TagNumber(8)
  void clearExercise() => $_clearField(8);

  /// What the person's program calls the lift.
  @$pb.TagNumber(9)
  $core.String get name => $_getSZ(6);
  @$pb.TagNumber(9)
  set name($core.String value) => $_setString(6, value);
  @$pb.TagNumber(9)
  $core.bool hasName() => $_has(6);
  @$pb.TagNumber(9)
  void clearName() => $_clearField(9);
}

/// The rollup for a whole workout. The client renders this directly
/// instead of aggregating raw sets. Volume/per-exercise cover working sets only;
/// resting and yapping cover every completed set (warmups included).
class WorkoutSummary extends $pb.GeneratedMessage {
  factory WorkoutSummary({
    $core.double? totalVolume,
    $fixnum.Int64? durationMs,
    $fixnum.Int64? restingMs,
    $core.Iterable<ExerciseSummary>? exercises,
    $fixnum.Int64? yappingMs,
    $fixnum.Int64? liftingMs,
    $core.double? kcal,
  }) {
    final result = create();
    if (totalVolume != null) result.totalVolume = totalVolume;
    if (durationMs != null) result.durationMs = durationMs;
    if (restingMs != null) result.restingMs = restingMs;
    if (exercises != null) result.exercises.addAll(exercises);
    if (yappingMs != null) result.yappingMs = yappingMs;
    if (liftingMs != null) result.liftingMs = liftingMs;
    if (kcal != null) result.kcal = kcal;
    return result;
  }

  WorkoutSummary._();

  factory WorkoutSummary.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WorkoutSummary.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WorkoutSummary',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aD(1, _omitFieldNames ? '' : 'totalVolume', fieldType: $pb.PbFieldType.OF)
    ..aInt64(2, _omitFieldNames ? '' : 'durationMs')
    ..aInt64(4, _omitFieldNames ? '' : 'restingMs')
    ..pPM<ExerciseSummary>(8, _omitFieldNames ? '' : 'exercises',
        subBuilder: ExerciseSummary.create)
    ..aInt64(9, _omitFieldNames ? '' : 'yappingMs')
    ..aInt64(10, _omitFieldNames ? '' : 'liftingMs')
    ..aD(11, _omitFieldNames ? '' : 'kcal', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutSummary clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutSummary copyWith(void Function(WorkoutSummary) updates) =>
      super.copyWith((message) => updates(message as WorkoutSummary))
          as WorkoutSummary;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WorkoutSummary create() => WorkoutSummary._();
  @$core.override
  WorkoutSummary createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WorkoutSummary getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WorkoutSummary>(create);
  static WorkoutSummary? _defaultInstance;

  @$pb.TagNumber(1)
  $core.double get totalVolume => $_getN(0);
  @$pb.TagNumber(1)
  set totalVolume($core.double value) => $_setFloat(0, value);
  @$pb.TagNumber(1)
  $core.bool hasTotalVolume() => $_has(0);
  @$pb.TagNumber(1)
  void clearTotalVolume() => $_clearField(1);

  @$pb.TagNumber(2)
  $fixnum.Int64 get durationMs => $_getI64(1);
  @$pb.TagNumber(2)
  set durationMs($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasDurationMs() => $_has(1);
  @$pb.TagNumber(2)
  void clearDurationMs() => $_clearField(2);

  @$pb.TagNumber(4)
  $fixnum.Int64 get restingMs => $_getI64(2);
  @$pb.TagNumber(4)
  set restingMs($fixnum.Int64 value) => $_setInt64(2, value);
  @$pb.TagNumber(4)
  $core.bool hasRestingMs() => $_has(2);
  @$pb.TagNumber(4)
  void clearRestingMs() => $_clearField(4);

  @$pb.TagNumber(8)
  $pb.PbList<ExerciseSummary> get exercises => $_getList(3);

  /// Between consecutive done sets, the time after the prescribed rest ended
  /// until the next set was started (or done, if it never was): the YAPPING
  /// state, summed.
  @$pb.TagNumber(9)
  $fixnum.Int64 get yappingMs => $_getI64(4);
  @$pb.TagNumber(9)
  set yappingMs($fixnum.Int64 value) => $_setInt64(4, value);
  @$pb.TagNumber(9)
  $core.bool hasYappingMs() => $_has(4);
  @$pb.TagNumber(9)
  void clearYappingMs() => $_clearField(9);

  /// Start to Done, summed over every set that was started: LIFTING.
  @$pb.TagNumber(10)
  $fixnum.Int64 get liftingMs => $_getI64(5);
  @$pb.TagNumber(10)
  set liftingMs($fixnum.Int64 value) => $_setInt64(5, value);
  @$pb.TagNumber(10)
  $core.bool hasLiftingMs() => $_has(5);
  @$pb.TagNumber(10)
  void clearLiftingMs() => $_clearField(10);

  /// The calories it burned, estimated (kcal): the Calorie maths page's MET
  /// formula over its duration, for the person's weight then. 0 for a
  /// workout with no duration.
  @$pb.TagNumber(11)
  $core.double get kcal => $_getN(6);
  @$pb.TagNumber(11)
  set kcal($core.double value) => $_setFloat(6, value);
  @$pb.TagNumber(11)
  $core.bool hasKcal() => $_has(6);
  @$pb.TagNumber(11)
  void clearKcal() => $_clearField(11);
}

class GetWorkoutResponse extends $pb.GeneratedMessage {
  factory GetWorkoutResponse({
    Workout? workout,
    $core.Iterable<ProposedSet>? proposedSets,
    $core.Iterable<CompletedSet>? completedSets,
    ProposedSet? nextUpSet,
    WorkoutStateSnapshot? stateSnapshot,
    WorkoutSummary? summary,
    $core.Iterable<$core.String>? passedWarmupIds,
    $core.Iterable<ExerciseLog>? exerciseLogs,
    $core.String? rungQuestionSetId,
    $core.Iterable<$core.String>? firstTimeSetIds,
    $core.Iterable<ExerciseInfo>? exercises,
    $core.Iterable<PastNote>? pastNotes,
    $core.Iterable<PersonalRecord>? records,
    WorkoutLeft? left,
    $fixnum.Int64? restIfDoneMs,
    TemplateOffer? templateOffer,
    $core.Iterable<NextTime>? nextTimes,
    $core.String? liftQuestion,
    LastChange? lastChange,
  }) {
    final result = create();
    if (workout != null) result.workout = workout;
    if (proposedSets != null) result.proposedSets.addAll(proposedSets);
    if (completedSets != null) result.completedSets.addAll(completedSets);
    if (nextUpSet != null) result.nextUpSet = nextUpSet;
    if (stateSnapshot != null) result.stateSnapshot = stateSnapshot;
    if (summary != null) result.summary = summary;
    if (passedWarmupIds != null) result.passedWarmupIds.addAll(passedWarmupIds);
    if (exerciseLogs != null) result.exerciseLogs.addAll(exerciseLogs);
    if (rungQuestionSetId != null) result.rungQuestionSetId = rungQuestionSetId;
    if (firstTimeSetIds != null) result.firstTimeSetIds.addAll(firstTimeSetIds);
    if (exercises != null) result.exercises.addAll(exercises);
    if (pastNotes != null) result.pastNotes.addAll(pastNotes);
    if (records != null) result.records.addAll(records);
    if (left != null) result.left = left;
    if (restIfDoneMs != null) result.restIfDoneMs = restIfDoneMs;
    if (templateOffer != null) result.templateOffer = templateOffer;
    if (nextTimes != null) result.nextTimes.addAll(nextTimes);
    if (liftQuestion != null) result.liftQuestion = liftQuestion;
    if (lastChange != null) result.lastChange = lastChange;
    return result;
  }

  GetWorkoutResponse._();

  factory GetWorkoutResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetWorkoutResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetWorkoutResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<Workout>(1, _omitFieldNames ? '' : 'workout',
        subBuilder: Workout.create)
    ..pPM<ProposedSet>(3, _omitFieldNames ? '' : 'proposedSets',
        subBuilder: ProposedSet.create)
    ..pPM<CompletedSet>(4, _omitFieldNames ? '' : 'completedSets',
        subBuilder: CompletedSet.create)
    ..aOM<ProposedSet>(5, _omitFieldNames ? '' : 'nextUpSet',
        subBuilder: ProposedSet.create)
    ..aOM<WorkoutStateSnapshot>(7, _omitFieldNames ? '' : 'stateSnapshot',
        subBuilder: WorkoutStateSnapshot.create)
    ..aOM<WorkoutSummary>(9, _omitFieldNames ? '' : 'summary',
        subBuilder: WorkoutSummary.create)
    ..pPS(10, _omitFieldNames ? '' : 'passedWarmupIds')
    ..pPM<ExerciseLog>(11, _omitFieldNames ? '' : 'exerciseLogs',
        subBuilder: ExerciseLog.create)
    ..aOS(12, _omitFieldNames ? '' : 'rungQuestionSetId')
    ..pPS(14, _omitFieldNames ? '' : 'firstTimeSetIds')
    ..pPM<ExerciseInfo>(15, _omitFieldNames ? '' : 'exercises',
        subBuilder: ExerciseInfo.create)
    ..pPM<PastNote>(17, _omitFieldNames ? '' : 'pastNotes',
        subBuilder: PastNote.create)
    ..pPM<PersonalRecord>(18, _omitFieldNames ? '' : 'records',
        subBuilder: PersonalRecord.create)
    ..aOM<WorkoutLeft>(19, _omitFieldNames ? '' : 'left',
        subBuilder: WorkoutLeft.create)
    ..aInt64(20, _omitFieldNames ? '' : 'restIfDoneMs')
    ..aOM<TemplateOffer>(21, _omitFieldNames ? '' : 'templateOffer',
        subBuilder: TemplateOffer.create)
    ..pPM<NextTime>(22, _omitFieldNames ? '' : 'nextTimes',
        subBuilder: NextTime.create)
    ..aOS(23, _omitFieldNames ? '' : 'liftQuestion')
    ..aOM<LastChange>(24, _omitFieldNames ? '' : 'lastChange',
        subBuilder: LastChange.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetWorkoutResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetWorkoutResponse copyWith(void Function(GetWorkoutResponse) updates) =>
      super.copyWith((message) => updates(message as GetWorkoutResponse))
          as GetWorkoutResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetWorkoutResponse create() => GetWorkoutResponse._();
  @$core.override
  GetWorkoutResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetWorkoutResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetWorkoutResponse>(create);
  static GetWorkoutResponse? _defaultInstance;

  @$pb.TagNumber(1)
  Workout get workout => $_getN(0);
  @$pb.TagNumber(1)
  set workout(Workout value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkout() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkout() => $_clearField(1);
  @$pb.TagNumber(1)
  Workout ensureWorkout() => $_ensure(0);

  @$pb.TagNumber(3)
  $pb.PbList<ProposedSet> get proposedSets => $_getList(1);

  @$pb.TagNumber(4)
  $pb.PbList<CompletedSet> get completedSets => $_getList(2);

  @$pb.TagNumber(5)
  ProposedSet get nextUpSet => $_getN(3);
  @$pb.TagNumber(5)
  set nextUpSet(ProposedSet value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasNextUpSet() => $_has(3);
  @$pb.TagNumber(5)
  void clearNextUpSet() => $_clearField(5);
  @$pb.TagNumber(5)
  ProposedSet ensureNextUpSet() => $_ensure(3);

  @$pb.TagNumber(7)
  WorkoutStateSnapshot get stateSnapshot => $_getN(4);
  @$pb.TagNumber(7)
  set stateSnapshot(WorkoutStateSnapshot value) => $_setField(7, value);
  @$pb.TagNumber(7)
  $core.bool hasStateSnapshot() => $_has(4);
  @$pb.TagNumber(7)
  void clearStateSnapshot() => $_clearField(7);
  @$pb.TagNumber(7)
  WorkoutStateSnapshot ensureStateSnapshot() => $_ensure(4);

  @$pb.TagNumber(9)
  WorkoutSummary get summary => $_getN(5);
  @$pb.TagNumber(9)
  set summary(WorkoutSummary value) => $_setField(9, value);
  @$pb.TagNumber(9)
  $core.bool hasSummary() => $_has(5);
  @$pb.TagNumber(9)
  void clearSummary() => $_clearField(9);
  @$pb.TagNumber(9)
  WorkoutSummary ensureSummary() => $_ensure(5);

  /// Undone warmups that are behind you (skipped, or a working set of their
  /// exercise is done): shown out of the way, nothing waits on them.
  @$pb.TagNumber(10)
  $pb.PbList<$core.String> get passedWarmupIds => $_getList(6);

  /// Per exercise: the decision it started from and the changes since.
  @$pb.TagNumber(11)
  $pb.PbList<ExerciseLog> get exerciseLogs => $_getList(7);

  /// The calibration rung (a proposed set id) whose "how many more could you
  /// have done?" is open: done in full, unanswered, the latest rung of its
  /// lift, the rung it appended still to lift and nothing being lifted.
  /// Empty when none. An AnswerRungRequest applies only to this set.
  @$pb.TagNumber(12)
  $core.String get rungQuestionSetId => $_getSZ(8);
  @$pb.TagNumber(12)
  set rungQuestionSetId($core.String value) => $_setString(8, value);
  @$pb.TagNumber(12)
  $core.bool hasRungQuestionSetId() => $_has(8);
  @$pb.TagNumber(12)
  void clearRungQuestionSetId() => $_clearField(12);

  /// The calibration sets of exercises never done before, not being lifted:
  /// none of that exercise's calibration sets is done yet, so the phone asks
  /// for the weight first.
  @$pb.TagNumber(14)
  $pb.PbList<$core.String> get firstTimeSetIds => $_getList(9);

  /// The workout's lifts as the program it was planned under defines them:
  /// what to call a lift, whoever's program it came from.
  @$pb.TagNumber(15)
  $pb.PbList<ExerciseInfo> get exercises => $_getList(10);

  /// The last few notes from earlier workouts on each lift in this one,
  /// newest first, at most three a lift.
  @$pb.TagNumber(17)
  $pb.PbList<PastNote> get pastNotes => $_getList(11);

  /// The records a finished workout set, each against every finished
  /// workout that began before it; the biggest news first (by kind, then
  /// the heaviest lift). None while it runs.
  @$pb.TagNumber(18)
  $pb.PbList<PersonalRecord> get records => $_getList(12);

  /// What is left of it, as the planner estimates a workout, while it runs;
  /// unset once it has ended.
  @$pb.TagNumber(19)
  WorkoutLeft get left => $_getN(13);
  @$pb.TagNumber(19)
  set left(WorkoutLeft value) => $_setField(19, value);
  @$pb.TagNumber(19)
  $core.bool hasLeft() => $_has(13);
  @$pb.TagNumber(19)
  void clearLeft() => $_clearField(19);
  @$pb.TagNumber(19)
  WorkoutLeft ensureLeft() => $_ensure(13);

  /// The set being lifted: how long the rest is if it is done with its target
  /// reps. 0 when nothing is being lifted, or that isn't known before it's
  /// done (it asks how it went, it is on an interval, or nothing follows).
  @$pb.TagNumber(20)
  $fixnum.Int64 get restIfDoneMs => $_getI64(14);
  @$pb.TagNumber(20)
  set restIfDoneMs($fixnum.Int64 value) => $_setInt64(14, value);
  @$pb.TagNumber(20)
  $core.bool hasRestIfDoneMs() => $_has(14);
  @$pb.TagNumber(20)
  void clearRestIfDoneMs() => $_clearField(20);

  /// Its lifts, to save as a template. Unset while it runs, when it started
  /// from a template, when nothing was done, and when one of the person's
  /// templates is already these lifts.
  @$pb.TagNumber(21)
  TemplateOffer get templateOffer => $_getN(15);
  @$pb.TagNumber(21)
  set templateOffer(TemplateOffer value) => $_setField(21, value);
  @$pb.TagNumber(21)
  $core.bool hasTemplateOffer() => $_has(15);
  @$pb.TagNumber(21)
  void clearTemplateOffer() => $_clearField(21);
  @$pb.TagNumber(21)
  TemplateOffer ensureTemplateOffer() => $_ensure(15);

  /// While it runs: each lift with every set done, in the workout's order,
  /// and what it would be given next time.
  @$pb.TagNumber(22)
  $pb.PbList<NextTime> get nextTimes => $_getList(16);

  /// The lift just finished that asks how it went and has no answer, while
  /// nothing has been started since; "" when none.
  @$pb.TagNumber(23)
  $core.String get liftQuestion => $_getSZ(17);
  @$pb.TagNumber(23)
  set liftQuestion($core.String value) => $_setString(17, value);
  @$pb.TagNumber(23)
  $core.bool hasLiftQuestion() => $_has(17);
  @$pb.TagNumber(23)
  void clearLiftQuestion() => $_clearField(23);

  /// While it runs: the last change the person made to it, when it can still
  /// be taken back whole (RevertChange).
  @$pb.TagNumber(24)
  LastChange get lastChange => $_getN(18);
  @$pb.TagNumber(24)
  set lastChange(LastChange value) => $_setField(24, value);
  @$pb.TagNumber(24)
  $core.bool hasLastChange() => $_has(18);
  @$pb.TagNumber(24)
  void clearLastChange() => $_clearField(24);
  @$pb.TagNumber(24)
  LastChange ensureLastChange() => $_ensure(18);
}

class LastChange extends $pb.GeneratedMessage {
  factory LastChange({
    $core.Iterable<$core.String>? eventIds,
    LastChangeKind? kind,
    $core.String? exercise,
    $core.String? insteadOf,
    $core.Iterable<$core.String>? fields,
    $core.String? programId,
  }) {
    final result = create();
    if (eventIds != null) result.eventIds.addAll(eventIds);
    if (kind != null) result.kind = kind;
    if (exercise != null) result.exercise = exercise;
    if (insteadOf != null) result.insteadOf = insteadOf;
    if (fields != null) result.fields.addAll(fields);
    if (programId != null) result.programId = programId;
    return result;
  }

  LastChange._();

  factory LastChange.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory LastChange.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'LastChange',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPS(1, _omitFieldNames ? '' : 'eventIds')
    ..aE<LastChangeKind>(2, _omitFieldNames ? '' : 'kind',
        enumValues: LastChangeKind.values)
    ..aOS(3, _omitFieldNames ? '' : 'exercise')
    ..aOS(4, _omitFieldNames ? '' : 'insteadOf')
    ..pPS(5, _omitFieldNames ? '' : 'fields')
    ..aOS(6, _omitFieldNames ? '' : 'programId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LastChange clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LastChange copyWith(void Function(LastChange) updates) =>
      super.copyWith((message) => updates(message as LastChange)) as LastChange;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static LastChange create() => LastChange._();
  @$core.override
  LastChange createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static LastChange getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<LastChange>(create);
  static LastChange? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<$core.String> get eventIds => $_getList(0);

  @$pb.TagNumber(2)
  LastChangeKind get kind => $_getN(1);
  @$pb.TagNumber(2)
  set kind(LastChangeKind value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasKind() => $_has(1);
  @$pb.TagNumber(2)
  void clearKind() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get exercise => $_getSZ(2);
  @$pb.TagNumber(3)
  set exercise($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasExercise() => $_has(2);
  @$pb.TagNumber(3)
  void clearExercise() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.String get insteadOf => $_getSZ(3);
  @$pb.TagNumber(4)
  set insteadOf($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasInsteadOf() => $_has(3);
  @$pb.TagNumber(4)
  void clearInsteadOf() => $_clearField(4);

  /// "weight", "reps", "sets", "rest_seconds", "every_seconds", "rep_ms",
  /// "amrap".
  @$pb.TagNumber(5)
  $pb.PbList<$core.String> get fields => $_getList(4);

  /// An accepted change that set the programme too: the programme it made,
  /// taken back with the rest (RevertChangeRequest).
  @$pb.TagNumber(6)
  $core.String get programId => $_getSZ(5);
  @$pb.TagNumber(6)
  set programId($core.String value) => $_setString(5, value);
  @$pb.TagNumber(6)
  $core.bool hasProgramId() => $_has(5);
  @$pb.TagNumber(6)
  void clearProgramId() => $_clearField(6);
}

/// The time a workout under way still needs, counted as the planner counts
/// a planned one (its learned set, rest, warmup and between-lift costs).
class WorkoutLeft extends $pb.GeneratedMessage {
  factory WorkoutLeft({
    $core.int? seconds,
    $core.int? gapSeconds,
    $fixnum.Int64? lastEndedAtMs,
    $core.int? setSeconds,
  }) {
    final result = create();
    if (seconds != null) result.seconds = seconds;
    if (gapSeconds != null) result.gapSeconds = gapSeconds;
    if (lastEndedAtMs != null) result.lastEndedAtMs = lastEndedAtMs;
    if (setSeconds != null) result.setSeconds = setSeconds;
    return result;
  }

  WorkoutLeft._();

  factory WorkoutLeft.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WorkoutLeft.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WorkoutLeft',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aI(1, _omitFieldNames ? '' : 'seconds')
    ..aI(2, _omitFieldNames ? '' : 'gapSeconds')
    ..aInt64(3, _omitFieldNames ? '' : 'lastEndedAtMs')
    ..aI(4, _omitFieldNames ? '' : 'setSeconds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutLeft clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutLeft copyWith(void Function(WorkoutLeft) updates) =>
      super.copyWith((message) => updates(message as WorkoutLeft))
          as WorkoutLeft;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WorkoutLeft create() => WorkoutLeft._();
  @$core.override
  WorkoutLeft createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WorkoutLeft getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WorkoutLeft>(create);
  static WorkoutLeft? _defaultInstance;

  /// The sets not yet done (warmups still ahead, drops and minis too), the
  /// rests between them and the moves between lifts, from the next set's
  /// start.
  @$pb.TagNumber(1)
  $core.int get seconds => $_getIZ(0);
  @$pb.TagNumber(1)
  set seconds($core.int value) => $_setSignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSeconds() => $_has(0);
  @$pb.TagNumber(1)
  void clearSeconds() => $_clearField(1);

  /// The rest, or the move to the next lift, that comes before the next
  /// set, counted from the last done set's end (`last_ended_at_ms`); 0
  /// before the first set.
  @$pb.TagNumber(2)
  $core.int get gapSeconds => $_getIZ(1);
  @$pb.TagNumber(2)
  set gapSeconds($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasGapSeconds() => $_has(1);
  @$pb.TagNumber(2)
  void clearGapSeconds() => $_clearField(2);

  /// When the last done set ended; 0 before the first.
  @$pb.TagNumber(3)
  $fixnum.Int64 get lastEndedAtMs => $_getI64(2);
  @$pb.TagNumber(3)
  set lastEndedAtMs($fixnum.Int64 value) => $_setInt64(2, value);
  @$pb.TagNumber(3)
  $core.bool hasLastEndedAtMs() => $_has(2);
  @$pb.TagNumber(3)
  void clearLastEndedAtMs() => $_clearField(3);

  /// One set's lifting as the estimate counts it: `seconds` holds the set
  /// being lifted whole, so what of it has gone since its start comes off,
  /// up to this.
  @$pb.TagNumber(4)
  $core.int get setSeconds => $_getIZ(3);
  @$pb.TagNumber(4)
  set setSeconds($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasSetSeconds() => $_has(3);
  @$pb.TagNumber(4)
  void clearSetSeconds() => $_clearField(4);
}

/// A best a workout beat: what kind, on which lift ("" for the workout's
/// own volume), the figure it set and the best before it (lb, or reps for
/// REPS). A lift done for the first time sets none: it beat nothing.
class PersonalRecord extends $pb.GeneratedMessage {
  factory PersonalRecord({
    RecordKind? kind,
    $core.String? exercise,
    $core.double? value,
    $core.double? previous,
  }) {
    final result = create();
    if (kind != null) result.kind = kind;
    if (exercise != null) result.exercise = exercise;
    if (value != null) result.value = value;
    if (previous != null) result.previous = previous;
    return result;
  }

  PersonalRecord._();

  factory PersonalRecord.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory PersonalRecord.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PersonalRecord',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aE<RecordKind>(1, _omitFieldNames ? '' : 'kind',
        enumValues: RecordKind.values)
    ..aOS(2, _omitFieldNames ? '' : 'exercise')
    ..aD(3, _omitFieldNames ? '' : 'value')
    ..aD(4, _omitFieldNames ? '' : 'previous')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PersonalRecord clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PersonalRecord copyWith(void Function(PersonalRecord) updates) =>
      super.copyWith((message) => updates(message as PersonalRecord))
          as PersonalRecord;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static PersonalRecord create() => PersonalRecord._();
  @$core.override
  PersonalRecord createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static PersonalRecord getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PersonalRecord>(create);
  static PersonalRecord? _defaultInstance;

  @$pb.TagNumber(1)
  RecordKind get kind => $_getN(0);
  @$pb.TagNumber(1)
  set kind(RecordKind value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasKind() => $_has(0);
  @$pb.TagNumber(1)
  void clearKind() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get exercise => $_getSZ(1);
  @$pb.TagNumber(2)
  set exercise($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasExercise() => $_has(1);
  @$pb.TagNumber(2)
  void clearExercise() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.double get value => $_getN(2);
  @$pb.TagNumber(3)
  set value($core.double value) => $_setDouble(2, value);
  @$pb.TagNumber(3)
  $core.bool hasValue() => $_has(2);
  @$pb.TagNumber(3)
  void clearValue() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.double get previous => $_getN(3);
  @$pb.TagNumber(4)
  set previous($core.double value) => $_setDouble(3, value);
  @$pb.TagNumber(4)
  $core.bool hasPrevious() => $_has(3);
  @$pb.TagNumber(4)
  void clearPrevious() => $_clearField(4);
}

class WorkoutStateSnapshot extends $pb.GeneratedMessage {
  factory WorkoutStateSnapshot({
    WorkoutState? state,
    ProposedSet? displaySet,
    $fixnum.Int64? restUntilMs,
    $fixnum.Int64? liftingStartedAtMs,
  }) {
    final result = create();
    if (state != null) result.state = state;
    if (displaySet != null) result.displaySet = displaySet;
    if (restUntilMs != null) result.restUntilMs = restUntilMs;
    if (liftingStartedAtMs != null)
      result.liftingStartedAtMs = liftingStartedAtMs;
    return result;
  }

  WorkoutStateSnapshot._();

  factory WorkoutStateSnapshot.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WorkoutStateSnapshot.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WorkoutStateSnapshot',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aE<WorkoutState>(1, _omitFieldNames ? '' : 'state',
        enumValues: WorkoutState.values)
    ..aOM<ProposedSet>(2, _omitFieldNames ? '' : 'displaySet',
        subBuilder: ProposedSet.create)
    ..aInt64(4, _omitFieldNames ? '' : 'restUntilMs')
    ..aInt64(7, _omitFieldNames ? '' : 'liftingStartedAtMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutStateSnapshot clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutStateSnapshot copyWith(void Function(WorkoutStateSnapshot) updates) =>
      super.copyWith((message) => updates(message as WorkoutStateSnapshot))
          as WorkoutStateSnapshot;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WorkoutStateSnapshot create() => WorkoutStateSnapshot._();
  @$core.override
  WorkoutStateSnapshot createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WorkoutStateSnapshot getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WorkoutStateSnapshot>(create);
  static WorkoutStateSnapshot? _defaultInstance;

  @$pb.TagNumber(1)
  WorkoutState get state => $_getN(0);
  @$pb.TagNumber(1)
  set state(WorkoutState value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasState() => $_has(0);
  @$pb.TagNumber(1)
  void clearState() => $_clearField(1);

  @$pb.TagNumber(2)
  ProposedSet get displaySet => $_getN(1);
  @$pb.TagNumber(2)
  set displaySet(ProposedSet value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasDisplaySet() => $_has(1);
  @$pb.TagNumber(2)
  void clearDisplaySet() => $_clearField(2);
  @$pb.TagNumber(2)
  ProposedSet ensureDisplaySet() => $_ensure(1);

  /// When the last done set's rest ends: RESTING counts down to it, YAPPING
  /// counts up from it. 0 when READY or ALL_DONE.
  @$pb.TagNumber(4)
  $fixnum.Int64 get restUntilMs => $_getI64(2);
  @$pb.TagNumber(4)
  set restUntilMs($fixnum.Int64 value) => $_setInt64(2, value);
  @$pb.TagNumber(4)
  $core.bool hasRestUntilMs() => $_has(2);
  @$pb.TagNumber(4)
  void clearRestUntilMs() => $_clearField(4);

  /// When LIFTING: when the set was started; the lifting timer counts up
  /// from it. 0 otherwise.
  @$pb.TagNumber(7)
  $fixnum.Int64 get liftingStartedAtMs => $_getI64(3);
  @$pb.TagNumber(7)
  set liftingStartedAtMs($fixnum.Int64 value) => $_setInt64(3, value);
  @$pb.TagNumber(7)
  $core.bool hasLiftingStartedAtMs() => $_has(3);
  @$pb.TagNumber(7)
  void clearLiftingStartedAtMs() => $_clearField(7);
}

class WorkoutWithSummary extends $pb.GeneratedMessage {
  factory WorkoutWithSummary({
    Workout? workout,
    WorkoutSummary? summary,
  }) {
    final result = create();
    if (workout != null) result.workout = workout;
    if (summary != null) result.summary = summary;
    return result;
  }

  WorkoutWithSummary._();

  factory WorkoutWithSummary.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WorkoutWithSummary.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WorkoutWithSummary',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<Workout>(1, _omitFieldNames ? '' : 'workout',
        subBuilder: Workout.create)
    ..aOM<WorkoutSummary>(2, _omitFieldNames ? '' : 'summary',
        subBuilder: WorkoutSummary.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutWithSummary clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutWithSummary copyWith(void Function(WorkoutWithSummary) updates) =>
      super.copyWith((message) => updates(message as WorkoutWithSummary))
          as WorkoutWithSummary;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WorkoutWithSummary create() => WorkoutWithSummary._();
  @$core.override
  WorkoutWithSummary createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WorkoutWithSummary getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WorkoutWithSummary>(create);
  static WorkoutWithSummary? _defaultInstance;

  @$pb.TagNumber(1)
  Workout get workout => $_getN(0);
  @$pb.TagNumber(1)
  set workout(Workout value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkout() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkout() => $_clearField(1);
  @$pb.TagNumber(1)
  Workout ensureWorkout() => $_ensure(0);

  @$pb.TagNumber(2)
  WorkoutSummary get summary => $_getN(1);
  @$pb.TagNumber(2)
  set summary(WorkoutSummary value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasSummary() => $_has(1);
  @$pb.TagNumber(2)
  void clearSummary() => $_clearField(2);
  @$pb.TagNumber(2)
  WorkoutSummary ensureSummary() => $_ensure(1);
}

class ListWorkoutSummariesRequest extends $pb.GeneratedMessage {
  factory ListWorkoutSummariesRequest() => create();

  ListWorkoutSummariesRequest._();

  factory ListWorkoutSummariesRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListWorkoutSummariesRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListWorkoutSummariesRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListWorkoutSummariesRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListWorkoutSummariesRequest copyWith(
          void Function(ListWorkoutSummariesRequest) updates) =>
      super.copyWith(
              (message) => updates(message as ListWorkoutSummariesRequest))
          as ListWorkoutSummariesRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListWorkoutSummariesRequest create() =>
      ListWorkoutSummariesRequest._();
  @$core.override
  ListWorkoutSummariesRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListWorkoutSummariesRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListWorkoutSummariesRequest>(create);
  static ListWorkoutSummariesRequest? _defaultInstance;
}

class ListWorkoutSummariesResponse extends $pb.GeneratedMessage {
  factory ListWorkoutSummariesResponse({
    $core.Iterable<WorkoutWithSummary>? workouts,
  }) {
    final result = create();
    if (workouts != null) result.workouts.addAll(workouts);
    return result;
  }

  ListWorkoutSummariesResponse._();

  factory ListWorkoutSummariesResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListWorkoutSummariesResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListWorkoutSummariesResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<WorkoutWithSummary>(1, _omitFieldNames ? '' : 'workouts',
        subBuilder: WorkoutWithSummary.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListWorkoutSummariesResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListWorkoutSummariesResponse copyWith(
          void Function(ListWorkoutSummariesResponse) updates) =>
      super.copyWith(
              (message) => updates(message as ListWorkoutSummariesResponse))
          as ListWorkoutSummariesResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListWorkoutSummariesResponse create() =>
      ListWorkoutSummariesResponse._();
  @$core.override
  ListWorkoutSummariesResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListWorkoutSummariesResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListWorkoutSummariesResponse>(create);
  static ListWorkoutSummariesResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<WorkoutWithSummary> get workouts => $_getList(0);
}

/// One session's data point for one exercise (working sets only).
class ExerciseProgressPoint extends $pb.GeneratedMessage {
  factory ExerciseProgressPoint({
    $fixnum.Int64? dateMs,
    $core.String? workoutId,
    $core.double? topWeight,
    $core.int? topReps,
    $core.double? volume,
    $core.int? sets,
    $core.double? estimatedMax,
  }) {
    final result = create();
    if (dateMs != null) result.dateMs = dateMs;
    if (workoutId != null) result.workoutId = workoutId;
    if (topWeight != null) result.topWeight = topWeight;
    if (topReps != null) result.topReps = topReps;
    if (volume != null) result.volume = volume;
    if (sets != null) result.sets = sets;
    if (estimatedMax != null) result.estimatedMax = estimatedMax;
    return result;
  }

  ExerciseProgressPoint._();

  factory ExerciseProgressPoint.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ExerciseProgressPoint.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ExerciseProgressPoint',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aInt64(1, _omitFieldNames ? '' : 'dateMs')
    ..aOS(2, _omitFieldNames ? '' : 'workoutId')
    ..aD(3, _omitFieldNames ? '' : 'topWeight', fieldType: $pb.PbFieldType.OF)
    ..aI(4, _omitFieldNames ? '' : 'topReps')
    ..aD(6, _omitFieldNames ? '' : 'volume', fieldType: $pb.PbFieldType.OF)
    ..aI(7, _omitFieldNames ? '' : 'sets')
    ..aD(8, _omitFieldNames ? '' : 'estimatedMax',
        fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseProgressPoint clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseProgressPoint copyWith(
          void Function(ExerciseProgressPoint) updates) =>
      super.copyWith((message) => updates(message as ExerciseProgressPoint))
          as ExerciseProgressPoint;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ExerciseProgressPoint create() => ExerciseProgressPoint._();
  @$core.override
  ExerciseProgressPoint createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ExerciseProgressPoint getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ExerciseProgressPoint>(create);
  static ExerciseProgressPoint? _defaultInstance;

  @$pb.TagNumber(1)
  $fixnum.Int64 get dateMs => $_getI64(0);
  @$pb.TagNumber(1)
  set dateMs($fixnum.Int64 value) => $_setInt64(0, value);
  @$pb.TagNumber(1)
  $core.bool hasDateMs() => $_has(0);
  @$pb.TagNumber(1)
  void clearDateMs() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get workoutId => $_getSZ(1);
  @$pb.TagNumber(2)
  set workoutId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasWorkoutId() => $_has(1);
  @$pb.TagNumber(2)
  void clearWorkoutId() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.double get topWeight => $_getN(2);
  @$pb.TagNumber(3)
  set topWeight($core.double value) => $_setFloat(2, value);
  @$pb.TagNumber(3)
  $core.bool hasTopWeight() => $_has(2);
  @$pb.TagNumber(3)
  void clearTopWeight() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get topReps => $_getIZ(3);
  @$pb.TagNumber(4)
  set topReps($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasTopReps() => $_has(3);
  @$pb.TagNumber(4)
  void clearTopReps() => $_clearField(4);

  @$pb.TagNumber(6)
  $core.double get volume => $_getN(4);
  @$pb.TagNumber(6)
  set volume($core.double value) => $_setFloat(4, value);
  @$pb.TagNumber(6)
  $core.bool hasVolume() => $_has(4);
  @$pb.TagNumber(6)
  void clearVolume() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.int get sets => $_getIZ(5);
  @$pb.TagNumber(7)
  set sets($core.int value) => $_setSignedInt32(5, value);
  @$pb.TagNumber(7)
  $core.bool hasSets() => $_has(5);
  @$pb.TagNumber(7)
  void clearSets() => $_clearField(7);

  /// The estimated max after this session (rep max for bodyweight).
  @$pb.TagNumber(8)
  $core.double get estimatedMax => $_getN(6);
  @$pb.TagNumber(8)
  set estimatedMax($core.double value) => $_setFloat(6, value);
  @$pb.TagNumber(8)
  $core.bool hasEstimatedMax() => $_has(6);
  @$pb.TagNumber(8)
  void clearEstimatedMax() => $_clearField(8);
}

class ExerciseProgress extends $pb.GeneratedMessage {
  factory ExerciseProgress({
    $core.Iterable<ExerciseProgressPoint>? points,
    $core.bool? bodyweight,
    $core.String? exercise,
    $core.String? name,
  }) {
    final result = create();
    if (points != null) result.points.addAll(points);
    if (bodyweight != null) result.bodyweight = bodyweight;
    if (exercise != null) result.exercise = exercise;
    if (name != null) result.name = name;
    return result;
  }

  ExerciseProgress._();

  factory ExerciseProgress.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ExerciseProgress.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ExerciseProgress',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<ExerciseProgressPoint>(2, _omitFieldNames ? '' : 'points',
        subBuilder: ExerciseProgressPoint.create)
    ..aOB(3, _omitFieldNames ? '' : 'bodyweight')
    ..aOS(4, _omitFieldNames ? '' : 'exercise')
    ..aOS(5, _omitFieldNames ? '' : 'name')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseProgress clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseProgress copyWith(void Function(ExerciseProgress) updates) =>
      super.copyWith((message) => updates(message as ExerciseProgress))
          as ExerciseProgress;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ExerciseProgress create() => ExerciseProgress._();
  @$core.override
  ExerciseProgress createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ExerciseProgress getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ExerciseProgress>(create);
  static ExerciseProgress? _defaultInstance;

  @$pb.TagNumber(2)
  $pb.PbList<ExerciseProgressPoint> get points => $_getList(0);

  /// A bodyweight lift: its estimated maxes are rep maxes, not pounds, even
  /// when sets carry added weight.
  @$pb.TagNumber(3)
  $core.bool get bodyweight => $_getBF(1);
  @$pb.TagNumber(3)
  set bodyweight($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(3)
  $core.bool hasBodyweight() => $_has(1);
  @$pb.TagNumber(3)
  void clearBodyweight() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.String get exercise => $_getSZ(2);
  @$pb.TagNumber(4)
  set exercise($core.String value) => $_setString(2, value);
  @$pb.TagNumber(4)
  $core.bool hasExercise() => $_has(2);
  @$pb.TagNumber(4)
  void clearExercise() => $_clearField(4);

  /// What the person's program calls the lift.
  @$pb.TagNumber(5)
  $core.String get name => $_getSZ(3);
  @$pb.TagNumber(5)
  set name($core.String value) => $_setString(3, value);
  @$pb.TagNumber(5)
  $core.bool hasName() => $_has(3);
  @$pb.TagNumber(5)
  void clearName() => $_clearField(5);
}

class GetExerciseProgressRequest extends $pb.GeneratedMessage {
  factory GetExerciseProgressRequest() => create();

  GetExerciseProgressRequest._();

  factory GetExerciseProgressRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetExerciseProgressRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetExerciseProgressRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetExerciseProgressRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetExerciseProgressRequest copyWith(
          void Function(GetExerciseProgressRequest) updates) =>
      super.copyWith(
              (message) => updates(message as GetExerciseProgressRequest))
          as GetExerciseProgressRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetExerciseProgressRequest create() => GetExerciseProgressRequest._();
  @$core.override
  GetExerciseProgressRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetExerciseProgressRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetExerciseProgressRequest>(create);
  static GetExerciseProgressRequest? _defaultInstance;
}

class GetExerciseProgressResponse extends $pb.GeneratedMessage {
  factory GetExerciseProgressResponse({
    $core.Iterable<ExerciseProgress>? exercises,
    $core.int? workoutCount,
    $core.double? totalVolume,
    $fixnum.Int64? sinceMs,
  }) {
    final result = create();
    if (exercises != null) result.exercises.addAll(exercises);
    if (workoutCount != null) result.workoutCount = workoutCount;
    if (totalVolume != null) result.totalVolume = totalVolume;
    if (sinceMs != null) result.sinceMs = sinceMs;
    return result;
  }

  GetExerciseProgressResponse._();

  factory GetExerciseProgressResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetExerciseProgressResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetExerciseProgressResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<ExerciseProgress>(1, _omitFieldNames ? '' : 'exercises',
        subBuilder: ExerciseProgress.create)
    ..aI(2, _omitFieldNames ? '' : 'workoutCount')
    ..aD(3, _omitFieldNames ? '' : 'totalVolume', fieldType: $pb.PbFieldType.OF)
    ..aInt64(4, _omitFieldNames ? '' : 'sinceMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetExerciseProgressResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetExerciseProgressResponse copyWith(
          void Function(GetExerciseProgressResponse) updates) =>
      super.copyWith(
              (message) => updates(message as GetExerciseProgressResponse))
          as GetExerciseProgressResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetExerciseProgressResponse create() =>
      GetExerciseProgressResponse._();
  @$core.override
  GetExerciseProgressResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetExerciseProgressResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetExerciseProgressResponse>(create);
  static GetExerciseProgressResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<ExerciseProgress> get exercises => $_getList(0);

  @$pb.TagNumber(2)
  $core.int get workoutCount => $_getIZ(1);
  @$pb.TagNumber(2)
  set workoutCount($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasWorkoutCount() => $_has(1);
  @$pb.TagNumber(2)
  void clearWorkoutCount() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.double get totalVolume => $_getN(2);
  @$pb.TagNumber(3)
  set totalVolume($core.double value) => $_setFloat(2, value);
  @$pb.TagNumber(3)
  $core.bool hasTotalVolume() => $_has(2);
  @$pb.TagNumber(3)
  void clearTotalVolume() => $_clearField(3);

  @$pb.TagNumber(4)
  $fixnum.Int64 get sinceMs => $_getI64(3);
  @$pb.TagNumber(4)
  set sinceMs($fixnum.Int64 value) => $_setInt64(3, value);
  @$pb.TagNumber(4)
  $core.bool hasSinceMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearSinceMs() => $_clearField(4);
}

/// Append one block of sets per exercise, laid out from its decision.
class AddExercisesRequest extends $pb.GeneratedMessage {
  factory AddExercisesRequest({
    $core.String? workoutId,
    $core.Iterable<$core.String>? exercises,
    $core.Iterable<LiftPlan>? lifts,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (exercises != null) result.exercises.addAll(exercises);
    if (lifts != null) result.lifts.addAll(lifts);
    return result;
  }

  AddExercisesRequest._();

  factory AddExercisesRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory AddExercisesRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'AddExercisesRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..pPS(5, _omitFieldNames ? '' : 'exercises')
    ..pPM<LiftPlan>(6, _omitFieldNames ? '' : 'lifts',
        subBuilder: LiftPlan.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AddExercisesRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AddExercisesRequest copyWith(void Function(AddExercisesRequest) updates) =>
      super.copyWith((message) => updates(message as AddExercisesRequest))
          as AddExercisesRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static AddExercisesRequest create() => AddExercisesRequest._();
  @$core.override
  AddExercisesRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static AddExercisesRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<AddExercisesRequest>(create);
  static AddExercisesRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(5)
  $pb.PbList<$core.String> get exercises => $_getList(1);

  /// How some of them are done, in place of what the program would give.
  @$pb.TagNumber(6)
  $pb.PbList<LiftPlan> get lifts => $_getList(2);
}

/// How a lift being added is done: what is set here in place of the plan's.
class LiftPlan extends $pb.GeneratedMessage {
  factory LiftPlan({
    $core.String? exercise,
    $core.double? weight,
    $core.int? sets,
    $core.int? reps,
    $core.int? restSeconds,
    $core.int? repMs,
    $core.Iterable<PlannedSet>? each,
    $core.bool? warmups,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    if (weight != null) result.weight = weight;
    if (sets != null) result.sets = sets;
    if (reps != null) result.reps = reps;
    if (restSeconds != null) result.restSeconds = restSeconds;
    if (repMs != null) result.repMs = repMs;
    if (each != null) result.each.addAll(each);
    if (warmups != null) result.warmups = warmups;
    return result;
  }

  LiftPlan._();

  factory LiftPlan.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory LiftPlan.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'LiftPlan',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'exercise')
    ..aD(2, _omitFieldNames ? '' : 'weight', fieldType: $pb.PbFieldType.OF)
    ..aI(3, _omitFieldNames ? '' : 'sets')
    ..aI(4, _omitFieldNames ? '' : 'reps')
    ..aI(5, _omitFieldNames ? '' : 'restSeconds')
    ..aI(6, _omitFieldNames ? '' : 'repMs')
    ..pPM<PlannedSet>(7, _omitFieldNames ? '' : 'each',
        subBuilder: PlannedSet.create)
    ..aOB(8, _omitFieldNames ? '' : 'warmups')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiftPlan clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiftPlan copyWith(void Function(LiftPlan) updates) =>
      super.copyWith((message) => updates(message as LiftPlan)) as LiftPlan;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static LiftPlan create() => LiftPlan._();
  @$core.override
  LiftPlan createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static LiftPlan getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<LiftPlan>(create);
  static LiftPlan? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get exercise => $_getSZ(0);
  @$pb.TagNumber(1)
  set exercise($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasExercise() => $_has(0);
  @$pb.TagNumber(1)
  void clearExercise() => $_clearField(1);

  /// lb. Unset: the plan's; a lift never done then finds its weight.
  @$pb.TagNumber(2)
  $core.double get weight => $_getN(1);
  @$pb.TagNumber(2)
  set weight($core.double value) => $_setFloat(1, value);
  @$pb.TagNumber(2)
  $core.bool hasWeight() => $_has(1);
  @$pb.TagNumber(2)
  void clearWeight() => $_clearField(2);

  /// Straight sets: how many, and the number each is for.
  @$pb.TagNumber(3)
  $core.int get sets => $_getIZ(2);
  @$pb.TagNumber(3)
  set sets($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasSets() => $_has(2);
  @$pb.TagNumber(3)
  void clearSets() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get reps => $_getIZ(3);
  @$pb.TagNumber(4)
  set reps($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasReps() => $_has(3);
  @$pb.TagNumber(4)
  void clearReps() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get restSeconds => $_getIZ(4);
  @$pb.TagNumber(5)
  set restSeconds($core.int value) => $_setSignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasRestSeconds() => $_has(4);
  @$pb.TagNumber(5)
  void clearRestSeconds() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.int get repMs => $_getIZ(5);
  @$pb.TagNumber(6)
  set repMs($core.int value) => $_setSignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasRepMs() => $_has(5);
  @$pb.TagNumber(6)
  void clearRepMs() => $_clearField(6);

  /// Its sets one by one, in place of straight ones. A share left at 0 is
  /// the whole weight.
  @$pb.TagNumber(7)
  $pb.PbList<PlannedSet> get each => $_getList(6);

  @$pb.TagNumber(8)
  $core.bool get warmups => $_getBF(7);
  @$pb.TagNumber(8)
  set warmups($core.bool value) => $_setBool(7, value);
  @$pb.TagNumber(8)
  $core.bool hasWarmups() => $_has(7);
  @$pb.TagNumber(8)
  void clearWarmups() => $_clearField(8);
}

/// Changes to the workout under way as a person asks for them, and, where
/// they say so, the same from now on in the programme. All of it is made, or
/// none. `check`: nothing is; the answer says what would happen.
class EditLiveRequest extends $pb.GeneratedMessage {
  factory EditLiveRequest({
    $core.String? workoutId,
    $core.Iterable<LiveEdit>? edits,
    $core.bool? keep,
    $core.bool? check_4,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (edits != null) result.edits.addAll(edits);
    if (keep != null) result.keep = keep;
    if (check_4 != null) result.check_4 = check_4;
    return result;
  }

  EditLiveRequest._();

  factory EditLiveRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory EditLiveRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'EditLiveRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..pPM<LiveEdit>(2, _omitFieldNames ? '' : 'edits',
        subBuilder: LiveEdit.create)
    ..aOB(3, _omitFieldNames ? '' : 'keep')
    ..aOB(4, _omitFieldNames ? '' : 'check')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EditLiveRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EditLiveRequest copyWith(void Function(EditLiveRequest) updates) =>
      super.copyWith((message) => updates(message as EditLiveRequest))
          as EditLiveRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static EditLiveRequest create() => EditLiveRequest._();
  @$core.override
  EditLiveRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static EditLiveRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<EditLiveRequest>(create);
  static EditLiveRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<LiveEdit> get edits => $_getList(1);

  @$pb.TagNumber(3)
  $core.bool get keep => $_getBF(2);
  @$pb.TagNumber(3)
  set keep($core.bool value) => $_setBool(2, value);
  @$pb.TagNumber(3)
  $core.bool hasKeep() => $_has(2);
  @$pb.TagNumber(3)
  void clearKeep() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.bool get check_4 => $_getBF(3);
  @$pb.TagNumber(4)
  set check_4($core.bool value) => $_setBool(3, value);
  @$pb.TagNumber(4)
  $core.bool hasCheck_4() => $_has(3);
  @$pb.TagNumber(4)
  void clearCheck_4() => $_clearField(4);
}

enum LiveEdit_Kind {
  adjust,
  set,
  add,
  swap,
  remove,
  order,
  group,
  ungroup,
  warmupsOff,
  notSet
}

class LiveEdit extends $pb.GeneratedMessage {
  factory LiveEdit({
    LiftAsk? adjust,
    SetAskOne? set,
    LiveAdd? add,
    LiveSwap? swap,
    $core.String? remove,
    LiftNames? order,
    LiveGroup? group,
    LiftNames? ungroup,
    $core.String? warmupsOff,
    $core.bool? keep,
  }) {
    final result = create();
    if (adjust != null) result.adjust = adjust;
    if (set != null) result.set = set;
    if (add != null) result.add = add;
    if (swap != null) result.swap = swap;
    if (remove != null) result.remove = remove;
    if (order != null) result.order = order;
    if (group != null) result.group = group;
    if (ungroup != null) result.ungroup = ungroup;
    if (warmupsOff != null) result.warmupsOff = warmupsOff;
    if (keep != null) result.keep = keep;
    return result;
  }

  LiveEdit._();

  factory LiveEdit.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory LiveEdit.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static const $core.Map<$core.int, LiveEdit_Kind> _LiveEdit_KindByTag = {
    1: LiveEdit_Kind.adjust,
    2: LiveEdit_Kind.set,
    3: LiveEdit_Kind.add,
    4: LiveEdit_Kind.swap,
    5: LiveEdit_Kind.remove,
    6: LiveEdit_Kind.order,
    7: LiveEdit_Kind.group,
    8: LiveEdit_Kind.ungroup,
    9: LiveEdit_Kind.warmupsOff,
    0: LiveEdit_Kind.notSet
  };
  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'LiveEdit',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..oo(0, [1, 2, 3, 4, 5, 6, 7, 8, 9])
    ..aOM<LiftAsk>(1, _omitFieldNames ? '' : 'adjust',
        subBuilder: LiftAsk.create)
    ..aOM<SetAskOne>(2, _omitFieldNames ? '' : 'set',
        subBuilder: SetAskOne.create)
    ..aOM<LiveAdd>(3, _omitFieldNames ? '' : 'add', subBuilder: LiveAdd.create)
    ..aOM<LiveSwap>(4, _omitFieldNames ? '' : 'swap',
        subBuilder: LiveSwap.create)
    ..aOS(5, _omitFieldNames ? '' : 'remove')
    ..aOM<LiftNames>(6, _omitFieldNames ? '' : 'order',
        subBuilder: LiftNames.create)
    ..aOM<LiveGroup>(7, _omitFieldNames ? '' : 'group',
        subBuilder: LiveGroup.create)
    ..aOM<LiftNames>(8, _omitFieldNames ? '' : 'ungroup',
        subBuilder: LiftNames.create)
    ..aOS(9, _omitFieldNames ? '' : 'warmupsOff')
    ..aOB(10, _omitFieldNames ? '' : 'keep')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiveEdit clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiveEdit copyWith(void Function(LiveEdit) updates) =>
      super.copyWith((message) => updates(message as LiveEdit)) as LiveEdit;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static LiveEdit create() => LiveEdit._();
  @$core.override
  LiveEdit createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static LiveEdit getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<LiveEdit>(create);
  static LiveEdit? _defaultInstance;

  @$pb.TagNumber(1)
  @$pb.TagNumber(2)
  @$pb.TagNumber(3)
  @$pb.TagNumber(4)
  @$pb.TagNumber(5)
  @$pb.TagNumber(6)
  @$pb.TagNumber(7)
  @$pb.TagNumber(8)
  @$pb.TagNumber(9)
  LiveEdit_Kind whichKind() => _LiveEdit_KindByTag[$_whichOneof(0)]!;
  @$pb.TagNumber(1)
  @$pb.TagNumber(2)
  @$pb.TagNumber(3)
  @$pb.TagNumber(4)
  @$pb.TagNumber(5)
  @$pb.TagNumber(6)
  @$pb.TagNumber(7)
  @$pb.TagNumber(8)
  @$pb.TagNumber(9)
  void clearKind() => $_clearField($_whichOneof(0));

  @$pb.TagNumber(1)
  LiftAsk get adjust => $_getN(0);
  @$pb.TagNumber(1)
  set adjust(LiftAsk value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasAdjust() => $_has(0);
  @$pb.TagNumber(1)
  void clearAdjust() => $_clearField(1);
  @$pb.TagNumber(1)
  LiftAsk ensureAdjust() => $_ensure(0);

  @$pb.TagNumber(2)
  SetAskOne get set => $_getN(1);
  @$pb.TagNumber(2)
  set set(SetAskOne value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasSet() => $_has(1);
  @$pb.TagNumber(2)
  void clearSet() => $_clearField(2);
  @$pb.TagNumber(2)
  SetAskOne ensureSet() => $_ensure(1);

  @$pb.TagNumber(3)
  LiveAdd get add => $_getN(2);
  @$pb.TagNumber(3)
  set add(LiveAdd value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasAdd() => $_has(2);
  @$pb.TagNumber(3)
  void clearAdd() => $_clearField(3);
  @$pb.TagNumber(3)
  LiveAdd ensureAdd() => $_ensure(2);

  @$pb.TagNumber(4)
  LiveSwap get swap => $_getN(3);
  @$pb.TagNumber(4)
  set swap(LiveSwap value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasSwap() => $_has(3);
  @$pb.TagNumber(4)
  void clearSwap() => $_clearField(4);
  @$pb.TagNumber(4)
  LiveSwap ensureSwap() => $_ensure(3);

  @$pb.TagNumber(5)
  $core.String get remove => $_getSZ(4);
  @$pb.TagNumber(5)
  set remove($core.String value) => $_setString(4, value);
  @$pb.TagNumber(5)
  $core.bool hasRemove() => $_has(4);
  @$pb.TagNumber(5)
  void clearRemove() => $_clearField(5);

  @$pb.TagNumber(6)
  LiftNames get order => $_getN(5);
  @$pb.TagNumber(6)
  set order(LiftNames value) => $_setField(6, value);
  @$pb.TagNumber(6)
  $core.bool hasOrder() => $_has(5);
  @$pb.TagNumber(6)
  void clearOrder() => $_clearField(6);
  @$pb.TagNumber(6)
  LiftNames ensureOrder() => $_ensure(5);

  @$pb.TagNumber(7)
  LiveGroup get group => $_getN(6);
  @$pb.TagNumber(7)
  set group(LiveGroup value) => $_setField(7, value);
  @$pb.TagNumber(7)
  $core.bool hasGroup() => $_has(6);
  @$pb.TagNumber(7)
  void clearGroup() => $_clearField(7);
  @$pb.TagNumber(7)
  LiveGroup ensureGroup() => $_ensure(6);

  @$pb.TagNumber(8)
  LiftNames get ungroup => $_getN(7);
  @$pb.TagNumber(8)
  set ungroup(LiftNames value) => $_setField(8, value);
  @$pb.TagNumber(8)
  $core.bool hasUngroup() => $_has(7);
  @$pb.TagNumber(8)
  void clearUngroup() => $_clearField(8);
  @$pb.TagNumber(8)
  LiftNames ensureUngroup() => $_ensure(7);

  @$pb.TagNumber(9)
  $core.String get warmupsOff => $_getSZ(8);
  @$pb.TagNumber(9)
  set warmupsOff($core.String value) => $_setString(8, value);
  @$pb.TagNumber(9)
  $core.bool hasWarmupsOff() => $_has(8);
  @$pb.TagNumber(9)
  void clearWarmupsOff() => $_clearField(9);

  /// In place of the request's. Asked for on the edit itself, what can't be
  /// kept is refused.
  @$pb.TagNumber(10)
  $core.bool get keep => $_getBF(9);
  @$pb.TagNumber(10)
  set keep($core.bool value) => $_setBool(9, value);
  @$pb.TagNumber(10)
  $core.bool hasKeep() => $_has(9);
  @$pb.TagNumber(10)
  void clearKeep() => $_clearField(10);
}

class LiftNames extends $pb.GeneratedMessage {
  factory LiftNames({
    $core.Iterable<$core.String>? exercises,
  }) {
    final result = create();
    if (exercises != null) result.exercises.addAll(exercises);
    return result;
  }

  LiftNames._();

  factory LiftNames.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory LiftNames.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'LiftNames',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPS(1, _omitFieldNames ? '' : 'exercises')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiftNames clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiftNames copyWith(void Function(LiftNames) updates) =>
      super.copyWith((message) => updates(message as LiftNames)) as LiftNames;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static LiftNames create() => LiftNames._();
  @$core.override
  LiftNames createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static LiftNames getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<LiftNames>(create);
  static LiftNames? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<$core.String> get exercises => $_getList(0);
}

class LiveGroup extends $pb.GeneratedMessage {
  factory LiveGroup({
    $core.Iterable<$core.String>? exercises,
    $core.int? restSeconds,
    $core.int? betweenSeconds,
  }) {
    final result = create();
    if (exercises != null) result.exercises.addAll(exercises);
    if (restSeconds != null) result.restSeconds = restSeconds;
    if (betweenSeconds != null) result.betweenSeconds = betweenSeconds;
    return result;
  }

  LiveGroup._();

  factory LiveGroup.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory LiveGroup.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'LiveGroup',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPS(1, _omitFieldNames ? '' : 'exercises')
    ..aI(2, _omitFieldNames ? '' : 'restSeconds')
    ..aI(3, _omitFieldNames ? '' : 'betweenSeconds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiveGroup clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiveGroup copyWith(void Function(LiveGroup) updates) =>
      super.copyWith((message) => updates(message as LiveGroup)) as LiveGroup;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static LiveGroup create() => LiveGroup._();
  @$core.override
  LiveGroup createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static LiveGroup getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<LiveGroup>(create);
  static LiveGroup? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<$core.String> get exercises => $_getList(0);

  @$pb.TagNumber(2)
  $core.int get restSeconds => $_getIZ(1);
  @$pb.TagNumber(2)
  set restSeconds($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasRestSeconds() => $_has(1);
  @$pb.TagNumber(2)
  void clearRestSeconds() => $_clearField(2);

  /// From one lift to the next; left out, the programme's transition.
  @$pb.TagNumber(3)
  $core.int get betweenSeconds => $_getIZ(2);
  @$pb.TagNumber(3)
  set betweenSeconds($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasBetweenSeconds() => $_has(2);
  @$pb.TagNumber(3)
  void clearBetweenSeconds() => $_clearField(3);
}

/// What a set is asked to be. Left out: as it is.
class SetAsk extends $pb.GeneratedMessage {
  factory SetAsk({
    $core.double? weight,
    $core.int? reps,
    $core.int? repsHigh,
    Measure? measure,
    $core.bool? amrap,
    $core.int? restSeconds,
    $core.int? everySeconds,
    $core.int? repMs,
    SetStyle? style,
  }) {
    final result = create();
    if (weight != null) result.weight = weight;
    if (reps != null) result.reps = reps;
    if (repsHigh != null) result.repsHigh = repsHigh;
    if (measure != null) result.measure = measure;
    if (amrap != null) result.amrap = amrap;
    if (restSeconds != null) result.restSeconds = restSeconds;
    if (everySeconds != null) result.everySeconds = everySeconds;
    if (repMs != null) result.repMs = repMs;
    if (style != null) result.style = style;
    return result;
  }

  SetAsk._();

  factory SetAsk.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SetAsk.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SetAsk',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aD(1, _omitFieldNames ? '' : 'weight', fieldType: $pb.PbFieldType.OF)
    ..aI(2, _omitFieldNames ? '' : 'reps')
    ..aI(3, _omitFieldNames ? '' : 'repsHigh')
    ..aE<Measure>(4, _omitFieldNames ? '' : 'measure',
        enumValues: Measure.values)
    ..aOB(5, _omitFieldNames ? '' : 'amrap')
    ..aI(6, _omitFieldNames ? '' : 'restSeconds')
    ..aI(7, _omitFieldNames ? '' : 'everySeconds')
    ..aI(8, _omitFieldNames ? '' : 'repMs')
    ..aE<SetStyle>(9, _omitFieldNames ? '' : 'style',
        enumValues: SetStyle.values)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetAsk clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetAsk copyWith(void Function(SetAsk) updates) =>
      super.copyWith((message) => updates(message as SetAsk)) as SetAsk;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SetAsk create() => SetAsk._();
  @$core.override
  SetAsk createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SetAsk getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<SetAsk>(create);
  static SetAsk? _defaultInstance;

  @$pb.TagNumber(1)
  $core.double get weight => $_getN(0);
  @$pb.TagNumber(1)
  set weight($core.double value) => $_setFloat(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWeight() => $_has(0);
  @$pb.TagNumber(1)
  void clearWeight() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get reps => $_getIZ(1);
  @$pb.TagNumber(2)
  set reps($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasReps() => $_has(1);
  @$pb.TagNumber(2)
  void clearReps() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get repsHigh => $_getIZ(2);
  @$pb.TagNumber(3)
  set repsHigh($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasRepsHigh() => $_has(2);
  @$pb.TagNumber(3)
  void clearRepsHigh() => $_clearField(3);

  @$pb.TagNumber(4)
  Measure get measure => $_getN(3);
  @$pb.TagNumber(4)
  set measure(Measure value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasMeasure() => $_has(3);
  @$pb.TagNumber(4)
  void clearMeasure() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.bool get amrap => $_getBF(4);
  @$pb.TagNumber(5)
  set amrap($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasAmrap() => $_has(4);
  @$pb.TagNumber(5)
  void clearAmrap() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.int get restSeconds => $_getIZ(5);
  @$pb.TagNumber(6)
  set restSeconds($core.int value) => $_setSignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasRestSeconds() => $_has(5);
  @$pb.TagNumber(6)
  void clearRestSeconds() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.int get everySeconds => $_getIZ(6);
  @$pb.TagNumber(7)
  set everySeconds($core.int value) => $_setSignedInt32(6, value);
  @$pb.TagNumber(7)
  $core.bool hasEverySeconds() => $_has(6);
  @$pb.TagNumber(7)
  void clearEverySeconds() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.int get repMs => $_getIZ(7);
  @$pb.TagNumber(8)
  set repMs($core.int value) => $_setSignedInt32(7, value);
  @$pb.TagNumber(8)
  $core.bool hasRepMs() => $_has(7);
  @$pb.TagNumber(8)
  void clearRepMs() => $_clearField(8);

  @$pb.TagNumber(9)
  SetStyle get style => $_getN(8);
  @$pb.TagNumber(9)
  set style(SetStyle value) => $_setField(9, value);
  @$pb.TagNumber(9)
  $core.bool hasStyle() => $_has(8);
  @$pb.TagNumber(9)
  void clearStyle() => $_clearField(9);
}

class LiftAsk extends $pb.GeneratedMessage {
  factory LiftAsk({
    $core.String? exercise,
    SetAsk? all,
    $core.int? sets,
    $core.Iterable<SetAsk>? each,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    if (all != null) result.all = all;
    if (sets != null) result.sets = sets;
    if (each != null) result.each.addAll(each);
    return result;
  }

  LiftAsk._();

  factory LiftAsk.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory LiftAsk.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'LiftAsk',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'exercise')
    ..aOM<SetAsk>(2, _omitFieldNames ? '' : 'all', subBuilder: SetAsk.create)
    ..aI(3, _omitFieldNames ? '' : 'sets')
    ..pPM<SetAsk>(4, _omitFieldNames ? '' : 'each', subBuilder: SetAsk.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiftAsk clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiftAsk copyWith(void Function(LiftAsk) updates) =>
      super.copyWith((message) => updates(message as LiftAsk)) as LiftAsk;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static LiftAsk create() => LiftAsk._();
  @$core.override
  LiftAsk createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static LiftAsk getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<LiftAsk>(create);
  static LiftAsk? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get exercise => $_getSZ(0);
  @$pb.TagNumber(1)
  set exercise($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasExercise() => $_has(0);
  @$pb.TagNumber(1)
  void clearExercise() => $_clearField(1);

  @$pb.TagNumber(2)
  SetAsk get all => $_getN(1);
  @$pb.TagNumber(2)
  set all(SetAsk value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasAll() => $_has(1);
  @$pb.TagNumber(2)
  void clearAll() => $_clearField(2);
  @$pb.TagNumber(2)
  SetAsk ensureAll() => $_ensure(1);

  /// Working sets in all, done ones included.
  @$pb.TagNumber(3)
  $core.int get sets => $_getIZ(2);
  @$pb.TagNumber(3)
  set sets($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasSets() => $_has(2);
  @$pb.TagNumber(3)
  void clearSets() => $_clearField(3);

  /// Its working sets one by one from the first, done ones included, each
  /// over `all`; as many as it is to have.
  @$pb.TagNumber(4)
  $pb.PbList<SetAsk> get each => $_getList(3);
}

class SetAskOne extends $pb.GeneratedMessage {
  factory SetAskOne({
    $core.String? proposedSetId,
    SetAsk? ask,
  }) {
    final result = create();
    if (proposedSetId != null) result.proposedSetId = proposedSetId;
    if (ask != null) result.ask = ask;
    return result;
  }

  SetAskOne._();

  factory SetAskOne.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SetAskOne.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SetAskOne',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'proposedSetId')
    ..aOM<SetAsk>(2, _omitFieldNames ? '' : 'ask', subBuilder: SetAsk.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetAskOne clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetAskOne copyWith(void Function(SetAskOne) updates) =>
      super.copyWith((message) => updates(message as SetAskOne)) as SetAskOne;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SetAskOne create() => SetAskOne._();
  @$core.override
  SetAskOne createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SetAskOne getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<SetAskOne>(create);
  static SetAskOne? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get proposedSetId => $_getSZ(0);
  @$pb.TagNumber(1)
  set proposedSetId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasProposedSetId() => $_has(0);
  @$pb.TagNumber(1)
  void clearProposedSetId() => $_clearField(1);

  @$pb.TagNumber(2)
  SetAsk get ask => $_getN(1);
  @$pb.TagNumber(2)
  set ask(SetAsk value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasAsk() => $_has(1);
  @$pb.TagNumber(2)
  void clearAsk() => $_clearField(2);
  @$pb.TagNumber(2)
  SetAsk ensureAsk() => $_ensure(1);
}

class LiveAdd extends $pb.GeneratedMessage {
  factory LiveAdd({
    LiftAsk? lift,
    $core.String? before,
  }) {
    final result = create();
    if (lift != null) result.lift = lift;
    if (before != null) result.before = before;
    return result;
  }

  LiveAdd._();

  factory LiveAdd.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory LiveAdd.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'LiveAdd',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<LiftAsk>(1, _omitFieldNames ? '' : 'lift', subBuilder: LiftAsk.create)
    ..aOS(2, _omitFieldNames ? '' : 'before')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiveAdd clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiveAdd copyWith(void Function(LiveAdd) updates) =>
      super.copyWith((message) => updates(message as LiveAdd)) as LiveAdd;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static LiveAdd create() => LiveAdd._();
  @$core.override
  LiveAdd createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static LiveAdd getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<LiveAdd>(create);
  static LiveAdd? _defaultInstance;

  @$pb.TagNumber(1)
  LiftAsk get lift => $_getN(0);
  @$pb.TagNumber(1)
  set lift(LiftAsk value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasLift() => $_has(0);
  @$pb.TagNumber(1)
  void clearLift() => $_clearField(1);
  @$pb.TagNumber(1)
  LiftAsk ensureLift() => $_ensure(0);

  @$pb.TagNumber(2)
  $core.String get before => $_getSZ(1);
  @$pb.TagNumber(2)
  set before($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasBefore() => $_has(1);
  @$pb.TagNumber(2)
  void clearBefore() => $_clearField(2);
}

class LiveSwap extends $pb.GeneratedMessage {
  factory LiveSwap({
    $core.String? exercise,
    LiftAsk? lift,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    if (lift != null) result.lift = lift;
    return result;
  }

  LiveSwap._();

  factory LiveSwap.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory LiveSwap.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'LiveSwap',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'exercise')
    ..aOM<LiftAsk>(2, _omitFieldNames ? '' : 'lift', subBuilder: LiftAsk.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiveSwap clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiveSwap copyWith(void Function(LiveSwap) updates) =>
      super.copyWith((message) => updates(message as LiveSwap)) as LiveSwap;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static LiveSwap create() => LiveSwap._();
  @$core.override
  LiveSwap createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static LiveSwap getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<LiveSwap>(create);
  static LiveSwap? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get exercise => $_getSZ(0);
  @$pb.TagNumber(1)
  set exercise($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasExercise() => $_has(0);
  @$pb.TagNumber(1)
  void clearExercise() => $_clearField(1);

  @$pb.TagNumber(2)
  LiftAsk get lift => $_getN(1);
  @$pb.TagNumber(2)
  set lift(LiftAsk value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasLift() => $_has(1);
  @$pb.TagNumber(2)
  void clearLift() => $_clearField(2);
  @$pb.TagNumber(2)
  LiftAsk ensureLift() => $_ensure(1);
}

/// Whether one thing asked for can be kept, and what to know about it.
class KeptField extends $pb.GeneratedMessage {
  factory KeptField({
    $core.String? exercise,
    $core.String? field_2,
    KeptState? state,
    $core.String? why,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    if (field_2 != null) result.field_2 = field_2;
    if (state != null) result.state = state;
    if (why != null) result.why = why;
    return result;
  }

  KeptField._();

  factory KeptField.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory KeptField.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'KeptField',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'exercise')
    ..aOS(2, _omitFieldNames ? '' : 'field')
    ..aE<KeptState>(3, _omitFieldNames ? '' : 'state',
        enumValues: KeptState.values)
    ..aOS(4, _omitFieldNames ? '' : 'why')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  KeptField clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  KeptField copyWith(void Function(KeptField) updates) =>
      super.copyWith((message) => updates(message as KeptField)) as KeptField;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static KeptField create() => KeptField._();
  @$core.override
  KeptField createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static KeptField getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<KeptField>(create);
  static KeptField? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get exercise => $_getSZ(0);
  @$pb.TagNumber(1)
  set exercise($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasExercise() => $_has(0);
  @$pb.TagNumber(1)
  void clearExercise() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get field_2 => $_getSZ(1);
  @$pb.TagNumber(2)
  set field_2($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasField_2() => $_has(1);
  @$pb.TagNumber(2)
  void clearField_2() => $_clearField(2);

  @$pb.TagNumber(3)
  KeptState get state => $_getN(2);
  @$pb.TagNumber(3)
  set state(KeptState value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasState() => $_has(2);
  @$pb.TagNumber(3)
  void clearState() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.String get why => $_getSZ(3);
  @$pb.TagNumber(4)
  set why($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasWhy() => $_has(3);
  @$pb.TagNumber(4)
  void clearWhy() => $_clearField(4);
}

/// One value the programme had and has now, by its path; JSON, "" for not
/// set.
class KeptEdit extends $pb.GeneratedMessage {
  factory KeptEdit({
    $core.String? path,
    $core.String? beforeJson,
    $core.String? afterJson,
  }) {
    final result = create();
    if (path != null) result.path = path;
    if (beforeJson != null) result.beforeJson = beforeJson;
    if (afterJson != null) result.afterJson = afterJson;
    return result;
  }

  KeptEdit._();

  factory KeptEdit.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory KeptEdit.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'KeptEdit',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'path')
    ..aOS(2, _omitFieldNames ? '' : 'beforeJson')
    ..aOS(3, _omitFieldNames ? '' : 'afterJson')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  KeptEdit clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  KeptEdit copyWith(void Function(KeptEdit) updates) =>
      super.copyWith((message) => updates(message as KeptEdit)) as KeptEdit;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static KeptEdit create() => KeptEdit._();
  @$core.override
  KeptEdit createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static KeptEdit getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<KeptEdit>(create);
  static KeptEdit? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get path => $_getSZ(0);
  @$pb.TagNumber(1)
  set path($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasPath() => $_has(0);
  @$pb.TagNumber(1)
  void clearPath() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get beforeJson => $_getSZ(1);
  @$pb.TagNumber(2)
  set beforeJson($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasBeforeJson() => $_has(1);
  @$pb.TagNumber(2)
  void clearBeforeJson() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get afterJson => $_getSZ(2);
  @$pb.TagNumber(3)
  set afterJson($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasAfterJson() => $_has(2);
  @$pb.TagNumber(3)
  void clearAfterJson() => $_clearField(3);
}

class EditLiveResponse extends $pb.GeneratedMessage {
  factory EditLiveResponse({
    GetWorkoutResponse? workoutState,
    $core.Iterable<KeptField>? fields,
    $core.Iterable<$core.String>? lines,
    $core.Iterable<KeptEdit>? kept,
    $core.bool? canKeep,
    $core.Iterable<$core.String>? eventIds,
  }) {
    final result = create();
    if (workoutState != null) result.workoutState = workoutState;
    if (fields != null) result.fields.addAll(fields);
    if (lines != null) result.lines.addAll(lines);
    if (kept != null) result.kept.addAll(kept);
    if (canKeep != null) result.canKeep = canKeep;
    if (eventIds != null) result.eventIds.addAll(eventIds);
    return result;
  }

  EditLiveResponse._();

  factory EditLiveResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory EditLiveResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'EditLiveResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<GetWorkoutResponse>(1, _omitFieldNames ? '' : 'workoutState',
        subBuilder: GetWorkoutResponse.create)
    ..pPM<KeptField>(2, _omitFieldNames ? '' : 'fields',
        subBuilder: KeptField.create)
    ..pPS(3, _omitFieldNames ? '' : 'lines')
    ..pPM<KeptEdit>(4, _omitFieldNames ? '' : 'kept',
        subBuilder: KeptEdit.create)
    ..aOB(5, _omitFieldNames ? '' : 'canKeep')
    ..pPS(6, _omitFieldNames ? '' : 'eventIds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EditLiveResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EditLiveResponse copyWith(void Function(EditLiveResponse) updates) =>
      super.copyWith((message) => updates(message as EditLiveResponse))
          as EditLiveResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static EditLiveResponse create() => EditLiveResponse._();
  @$core.override
  EditLiveResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static EditLiveResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<EditLiveResponse>(create);
  static EditLiveResponse? _defaultInstance;

  @$pb.TagNumber(1)
  GetWorkoutResponse get workoutState => $_getN(0);
  @$pb.TagNumber(1)
  set workoutState(GetWorkoutResponse value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutState() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutState() => $_clearField(1);
  @$pb.TagNumber(1)
  GetWorkoutResponse ensureWorkoutState() => $_ensure(0);

  @$pb.TagNumber(2)
  $pb.PbList<KeptField> get fields => $_getList(1);

  /// What to say before it is saved, the most important first.
  @$pb.TagNumber(3)
  $pb.PbList<$core.String> get lines => $_getList(2);

  /// What was written in the programme, to take back (RevertChange).
  @$pb.TagNumber(4)
  $pb.PbList<KeptEdit> get kept => $_getList(3);

  /// The workout is one of the programme's: something could be kept at all.
  @$pb.TagNumber(5)
  $core.bool get canKeep => $_getBF(4);
  @$pb.TagNumber(5)
  set canKeep($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasCanKeep() => $_has(4);
  @$pb.TagNumber(5)
  void clearCanKeep() => $_clearField(5);

  /// What was recorded of the workout, to take back (RevertChange).
  @$pb.TagNumber(6)
  $pb.PbList<$core.String> get eventIds => $_getList(5);
}

/// A change to the workout under way taken back, all of it: the workout as if
/// it was never made, and each value it kept in the programme as it was.
/// Refused, with nothing changed, when something done since rests on it (a set
/// it added was done or changed, a value it kept has changed again).
class RevertChangeRequest extends $pb.GeneratedMessage {
  factory RevertChangeRequest({
    $core.Iterable<KeptEdit>? kept,
    $core.String? workoutId,
    $core.Iterable<$core.String>? eventIds,
    $core.String? programId,
  }) {
    final result = create();
    if (kept != null) result.kept.addAll(kept);
    if (workoutId != null) result.workoutId = workoutId;
    if (eventIds != null) result.eventIds.addAll(eventIds);
    if (programId != null) result.programId = programId;
    return result;
  }

  RevertChangeRequest._();

  factory RevertChangeRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RevertChangeRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RevertChangeRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<KeptEdit>(1, _omitFieldNames ? '' : 'kept',
        subBuilder: KeptEdit.create)
    ..aOS(2, _omitFieldNames ? '' : 'workoutId')
    ..pPS(3, _omitFieldNames ? '' : 'eventIds')
    ..aOS(4, _omitFieldNames ? '' : 'programId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RevertChangeRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RevertChangeRequest copyWith(void Function(RevertChangeRequest) updates) =>
      super.copyWith((message) => updates(message as RevertChangeRequest))
          as RevertChangeRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RevertChangeRequest create() => RevertChangeRequest._();
  @$core.override
  RevertChangeRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RevertChangeRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RevertChangeRequest>(create);
  static RevertChangeRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<KeptEdit> get kept => $_getList(0);

  @$pb.TagNumber(2)
  $core.String get workoutId => $_getSZ(1);
  @$pb.TagNumber(2)
  set workoutId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasWorkoutId() => $_has(1);
  @$pb.TagNumber(2)
  void clearWorkoutId() => $_clearField(2);

  /// EditLiveResponse's, or AppendWorkoutMutationsResponse's.
  @$pb.TagNumber(3)
  $pb.PbList<$core.String> get eventIds => $_getList(2);

  /// LastChange's: the programme before that one is set again. Refused when
  /// another was set since.
  @$pb.TagNumber(4)
  $core.String get programId => $_getSZ(3);
  @$pb.TagNumber(4)
  set programId($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasProgramId() => $_has(3);
  @$pb.TagNumber(4)
  void clearProgramId() => $_clearField(4);
}

class RevertChangeResponse extends $pb.GeneratedMessage {
  factory RevertChangeResponse({
    GetWorkoutResponse? workoutState,
  }) {
    final result = create();
    if (workoutState != null) result.workoutState = workoutState;
    return result;
  }

  RevertChangeResponse._();

  factory RevertChangeResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RevertChangeResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RevertChangeResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<GetWorkoutResponse>(1, _omitFieldNames ? '' : 'workoutState',
        subBuilder: GetWorkoutResponse.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RevertChangeResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RevertChangeResponse copyWith(void Function(RevertChangeResponse) updates) =>
      super.copyWith((message) => updates(message as RevertChangeResponse))
          as RevertChangeResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RevertChangeResponse create() => RevertChangeResponse._();
  @$core.override
  RevertChangeResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RevertChangeResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RevertChangeResponse>(create);
  static RevertChangeResponse? _defaultInstance;

  @$pb.TagNumber(1)
  GetWorkoutResponse get workoutState => $_getN(0);
  @$pb.TagNumber(1)
  set workoutState(GetWorkoutResponse value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutState() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutState() => $_clearField(1);
  @$pb.TagNumber(1)
  GetWorkoutResponse ensureWorkoutState() => $_ensure(0);
}

/// The programme's workout made to match the one under way, as the person
/// changed it: asked before it is saved. Without `apply` it only says what
/// would change. Lifts nothing was done of are left out, and so is the weight
/// of one set alone.
class MatchProgramRequest extends $pb.GeneratedMessage {
  factory MatchProgramRequest({
    $core.String? workoutId,
    $core.bool? apply,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (apply != null) result.apply = apply;
    return result;
  }

  MatchProgramRequest._();

  factory MatchProgramRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory MatchProgramRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MatchProgramRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOB(2, _omitFieldNames ? '' : 'apply')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchProgramRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchProgramRequest copyWith(void Function(MatchProgramRequest) updates) =>
      super.copyWith((message) => updates(message as MatchProgramRequest))
          as MatchProgramRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static MatchProgramRequest create() => MatchProgramRequest._();
  @$core.override
  MatchProgramRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static MatchProgramRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MatchProgramRequest>(create);
  static MatchProgramRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.bool get apply => $_getBF(1);
  @$pb.TagNumber(2)
  set apply($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasApply() => $_has(1);
  @$pb.TagNumber(2)
  void clearApply() => $_clearField(2);
}

class MatchProgramResponse extends $pb.GeneratedMessage {
  factory MatchProgramResponse({
    ChangeStep? step,
    $core.String? workoutName,
    $core.Iterable<$core.String>? lines,
  }) {
    final result = create();
    if (step != null) result.step = step;
    if (workoutName != null) result.workoutName = workoutName;
    if (lines != null) result.lines.addAll(lines);
    return result;
  }

  MatchProgramResponse._();

  factory MatchProgramResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory MatchProgramResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MatchProgramResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<ChangeStep>(1, _omitFieldNames ? '' : 'step',
        subBuilder: ChangeStep.create)
    ..aOS(2, _omitFieldNames ? '' : 'workoutName')
    ..pPS(3, _omitFieldNames ? '' : 'lines')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchProgramResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchProgramResponse copyWith(void Function(MatchProgramResponse) updates) =>
      super.copyWith((message) => updates(message as MatchProgramResponse))
          as MatchProgramResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static MatchProgramResponse create() => MatchProgramResponse._();
  @$core.override
  MatchProgramResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static MatchProgramResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MatchProgramResponse>(create);
  static MatchProgramResponse? _defaultInstance;

  /// What changes in the programme, as a set_program says it; unset: nothing
  /// would, or the workout isn't one of the programme's.
  @$pb.TagNumber(1)
  ChangeStep get step => $_getN(0);
  @$pb.TagNumber(1)
  set step(ChangeStep value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasStep() => $_has(0);
  @$pb.TagNumber(1)
  void clearStep() => $_clearField(1);
  @$pb.TagNumber(1)
  ChangeStep ensureStep() => $_ensure(0);

  /// The workout's name in the programme.
  @$pb.TagNumber(2)
  $core.String get workoutName => $_getSZ(1);
  @$pb.TagNumber(2)
  set workoutName($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasWorkoutName() => $_has(1);
  @$pb.TagNumber(2)
  void clearWorkoutName() => $_clearField(2);

  /// What else to know first: that a phase or other workouts change with it.
  @$pb.TagNumber(3)
  $pb.PbList<$core.String> get lines => $_getList(2);
}

/// What the server says every app reads (GetUserResponse.set_options), kept in
/// this phone's own file so it holds offline too. Answered by the phone's
/// store, not the core: left out, it is only read.
class PhoneOptionsRequest extends $pb.GeneratedMessage {
  factory PhoneOptionsRequest({
    $core.bool? setOptions,
    $core.bool? revertChanges,
  }) {
    final result = create();
    if (setOptions != null) result.setOptions = setOptions;
    if (revertChanges != null) result.revertChanges = revertChanges;
    return result;
  }

  PhoneOptionsRequest._();

  factory PhoneOptionsRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory PhoneOptionsRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PhoneOptionsRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOB(1, _omitFieldNames ? '' : 'setOptions')
    ..aOB(2, _omitFieldNames ? '' : 'revertChanges')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PhoneOptionsRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PhoneOptionsRequest copyWith(void Function(PhoneOptionsRequest) updates) =>
      super.copyWith((message) => updates(message as PhoneOptionsRequest))
          as PhoneOptionsRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static PhoneOptionsRequest create() => PhoneOptionsRequest._();
  @$core.override
  PhoneOptionsRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static PhoneOptionsRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PhoneOptionsRequest>(create);
  static PhoneOptionsRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.bool get setOptions => $_getBF(0);
  @$pb.TagNumber(1)
  set setOptions($core.bool value) => $_setBool(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSetOptions() => $_has(0);
  @$pb.TagNumber(1)
  void clearSetOptions() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.bool get revertChanges => $_getBF(1);
  @$pb.TagNumber(2)
  set revertChanges($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasRevertChanges() => $_has(1);
  @$pb.TagNumber(2)
  void clearRevertChanges() => $_clearField(2);
}

class PhoneOptionsResponse extends $pb.GeneratedMessage {
  factory PhoneOptionsResponse({
    $core.bool? setOptions,
    $core.bool? revertChanges,
  }) {
    final result = create();
    if (setOptions != null) result.setOptions = setOptions;
    if (revertChanges != null) result.revertChanges = revertChanges;
    return result;
  }

  PhoneOptionsResponse._();

  factory PhoneOptionsResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory PhoneOptionsResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PhoneOptionsResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOB(1, _omitFieldNames ? '' : 'setOptions')
    ..aOB(2, _omitFieldNames ? '' : 'revertChanges')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PhoneOptionsResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PhoneOptionsResponse copyWith(void Function(PhoneOptionsResponse) updates) =>
      super.copyWith((message) => updates(message as PhoneOptionsResponse))
          as PhoneOptionsResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static PhoneOptionsResponse create() => PhoneOptionsResponse._();
  @$core.override
  PhoneOptionsResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static PhoneOptionsResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PhoneOptionsResponse>(create);
  static PhoneOptionsResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $core.bool get setOptions => $_getBF(0);
  @$pb.TagNumber(1)
  set setOptions($core.bool value) => $_setBool(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSetOptions() => $_has(0);
  @$pb.TagNumber(1)
  void clearSetOptions() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.bool get revertChanges => $_getBF(1);
  @$pb.TagNumber(2)
  set revertChanges($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasRevertChanges() => $_has(1);
  @$pb.TagNumber(2)
  void clearRevertChanges() => $_clearField(2);
}

/// Move an exercise's remaining working sets to a new weight, in place,
/// and regenerate its pending warmups for it. Completed sets untouched.
class AdjustExerciseWeightRequest extends $pb.GeneratedMessage {
  factory AdjustExerciseWeightRequest({
    $core.String? workoutId,
    $core.double? workingWeight,
    $core.int? targetReps,
    $core.int? sets,
    $core.String? exercise,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (workingWeight != null) result.workingWeight = workingWeight;
    if (targetReps != null) result.targetReps = targetReps;
    if (sets != null) result.sets = sets;
    if (exercise != null) result.exercise = exercise;
    return result;
  }

  AdjustExerciseWeightRequest._();

  factory AdjustExerciseWeightRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory AdjustExerciseWeightRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'AdjustExerciseWeightRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aD(3, _omitFieldNames ? '' : 'workingWeight',
        fieldType: $pb.PbFieldType.OF)
    ..aI(4, _omitFieldNames ? '' : 'targetReps')
    ..aI(5, _omitFieldNames ? '' : 'sets')
    ..aOS(6, _omitFieldNames ? '' : 'exercise')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AdjustExerciseWeightRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AdjustExerciseWeightRequest copyWith(
          void Function(AdjustExerciseWeightRequest) updates) =>
      super.copyWith(
              (message) => updates(message as AdjustExerciseWeightRequest))
          as AdjustExerciseWeightRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static AdjustExerciseWeightRequest create() =>
      AdjustExerciseWeightRequest._();
  @$core.override
  AdjustExerciseWeightRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static AdjustExerciseWeightRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<AdjustExerciseWeightRequest>(create);
  static AdjustExerciseWeightRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(3)
  $core.double get workingWeight => $_getN(1);
  @$pb.TagNumber(3)
  set workingWeight($core.double value) => $_setFloat(1, value);
  @$pb.TagNumber(3)
  $core.bool hasWorkingWeight() => $_has(1);
  @$pb.TagNumber(3)
  void clearWorkingWeight() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get targetReps => $_getIZ(2);
  @$pb.TagNumber(4)
  set targetReps($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(4)
  $core.bool hasTargetReps() => $_has(2);
  @$pb.TagNumber(4)
  void clearTargetReps() => $_clearField(4);

  /// How many working sets the exercise has in all, done ones included: sets
  /// are added after its last, or its last undone ones cancelled. 0 = unchanged.
  @$pb.TagNumber(5)
  $core.int get sets => $_getIZ(3);
  @$pb.TagNumber(5)
  set sets($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(5)
  $core.bool hasSets() => $_has(3);
  @$pb.TagNumber(5)
  void clearSets() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.String get exercise => $_getSZ(4);
  @$pb.TagNumber(6)
  set exercise($core.String value) => $_setString(4, value);
  @$pb.TagNumber(6)
  $core.bool hasExercise() => $_has(4);
  @$pb.TagNumber(6)
  void clearExercise() => $_clearField(6);
}

/// Cancel an exercise's pending sets. Completed sets stay.
class RemoveExerciseRequest extends $pb.GeneratedMessage {
  factory RemoveExerciseRequest({
    $core.String? workoutId,
    $core.String? exercise,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (exercise != null) result.exercise = exercise;
    return result;
  }

  RemoveExerciseRequest._();

  factory RemoveExerciseRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RemoveExerciseRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RemoveExerciseRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(3, _omitFieldNames ? '' : 'exercise')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RemoveExerciseRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RemoveExerciseRequest copyWith(
          void Function(RemoveExerciseRequest) updates) =>
      super.copyWith((message) => updates(message as RemoveExerciseRequest))
          as RemoveExerciseRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RemoveExerciseRequest create() => RemoveExerciseRequest._();
  @$core.override
  RemoveExerciseRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RemoveExerciseRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RemoveExerciseRequest>(create);
  static RemoveExerciseRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(3)
  $core.String get exercise => $_getSZ(1);
  @$pb.TagNumber(3)
  set exercise($core.String value) => $_setString(1, value);
  @$pb.TagNumber(3)
  $core.bool hasExercise() => $_has(1);
  @$pb.TagNumber(3)
  void clearExercise() => $_clearField(3);
}

/// Reorder the exercise blocks. Exercises not listed keep their relative
/// order after the listed ones.
class ReorderExercisesRequest extends $pb.GeneratedMessage {
  factory ReorderExercisesRequest({
    $core.String? workoutId,
    $core.Iterable<$core.String>? exercises,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (exercises != null) result.exercises.addAll(exercises);
    return result;
  }

  ReorderExercisesRequest._();

  factory ReorderExercisesRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ReorderExercisesRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ReorderExercisesRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..pPS(3, _omitFieldNames ? '' : 'exercises')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ReorderExercisesRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ReorderExercisesRequest copyWith(
          void Function(ReorderExercisesRequest) updates) =>
      super.copyWith((message) => updates(message as ReorderExercisesRequest))
          as ReorderExercisesRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ReorderExercisesRequest create() => ReorderExercisesRequest._();
  @$core.override
  ReorderExercisesRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ReorderExercisesRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ReorderExercisesRequest>(create);
  static ReorderExercisesRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(3)
  $pb.PbList<$core.String> get exercises => $_getList(1);
}

/// Skip the exercise's undone warmups: they're marked skipped, never
/// removed, and doing one later still records it.
/// Undone sets changed one by one during a workout; what a change leaves
/// out stays. A rest given for a set already done is the rest after it:
/// the rest running now, if it is the last done.
class PlanSetsRequest extends $pb.GeneratedMessage {
  factory PlanSetsRequest({
    $core.String? workoutId,
    $core.Iterable<SetPlan>? sets,
    $core.Iterable<LiftWeight>? lifts,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (sets != null) result.sets.addAll(sets);
    if (lifts != null) result.lifts.addAll(lifts);
    return result;
  }

  PlanSetsRequest._();

  factory PlanSetsRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory PlanSetsRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PlanSetsRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..pPM<SetPlan>(2, _omitFieldNames ? '' : 'sets', subBuilder: SetPlan.create)
    ..pPM<LiftWeight>(3, _omitFieldNames ? '' : 'lifts',
        subBuilder: LiftWeight.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlanSetsRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlanSetsRequest copyWith(void Function(PlanSetsRequest) updates) =>
      super.copyWith((message) => updates(message as PlanSetsRequest))
          as PlanSetsRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static PlanSetsRequest create() => PlanSetsRequest._();
  @$core.override
  PlanSetsRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static PlanSetsRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PlanSetsRequest>(create);
  static PlanSetsRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<SetPlan> get sets => $_getList(1);

  /// With sets' weights kept from now on: what each lift's sets are now
  /// shares of.
  @$pb.TagNumber(3)
  $pb.PbList<LiftWeight> get lifts => $_getList(2);
}

class LiftWeight extends $pb.GeneratedMessage {
  factory LiftWeight({
    $core.String? exercise,
    $core.double? weight,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    if (weight != null) result.weight = weight;
    return result;
  }

  LiftWeight._();

  factory LiftWeight.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory LiftWeight.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'LiftWeight',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'exercise')
    ..aD(2, _omitFieldNames ? '' : 'weight', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiftWeight clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiftWeight copyWith(void Function(LiftWeight) updates) =>
      super.copyWith((message) => updates(message as LiftWeight)) as LiftWeight;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static LiftWeight create() => LiftWeight._();
  @$core.override
  LiftWeight createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static LiftWeight getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<LiftWeight>(create);
  static LiftWeight? _defaultInstance;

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
}

class SetPlan extends $pb.GeneratedMessage {
  factory SetPlan({
    $core.String? proposedSetId,
    $core.double? targetWeight,
    $core.int? targetReps,
    $core.int? restSeconds,
    $core.bool? amrap,
    $core.String? tempo,
    $core.bool? skipped,
    $core.bool? cancelled,
    Measure? measure,
    $core.int? everySeconds,
    $core.int? repMs,
    SetStyle? style,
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

  SetPlan._();

  factory SetPlan.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SetPlan.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SetPlan',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'proposedSetId')
    ..aD(2, _omitFieldNames ? '' : 'targetWeight',
        fieldType: $pb.PbFieldType.OF)
    ..aI(3, _omitFieldNames ? '' : 'targetReps')
    ..aI(4, _omitFieldNames ? '' : 'restSeconds')
    ..aOB(5, _omitFieldNames ? '' : 'amrap')
    ..aOS(7, _omitFieldNames ? '' : 'tempo')
    ..aOB(8, _omitFieldNames ? '' : 'skipped')
    ..aOB(9, _omitFieldNames ? '' : 'cancelled')
    ..aE<Measure>(10, _omitFieldNames ? '' : 'measure',
        enumValues: Measure.values)
    ..aI(11, _omitFieldNames ? '' : 'everySeconds')
    ..aI(12, _omitFieldNames ? '' : 'repMs')
    ..aE<SetStyle>(13, _omitFieldNames ? '' : 'style',
        enumValues: SetStyle.values)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetPlan clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetPlan copyWith(void Function(SetPlan) updates) =>
      super.copyWith((message) => updates(message as SetPlan)) as SetPlan;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SetPlan create() => SetPlan._();
  @$core.override
  SetPlan createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SetPlan getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<SetPlan>(create);
  static SetPlan? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get proposedSetId => $_getSZ(0);
  @$pb.TagNumber(1)
  set proposedSetId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasProposedSetId() => $_has(0);
  @$pb.TagNumber(1)
  void clearProposedSetId() => $_clearField(1);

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

  /// As many reps as you can (SET_ROLE_AMRAP), or back to a plain set.
  @$pb.TagNumber(5)
  $core.bool get amrap => $_getBF(4);
  @$pb.TagNumber(5)
  set amrap($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasAmrap() => $_has(4);
  @$pb.TagNumber(5)
  void clearAmrap() => $_clearField(5);

  @$pb.TagNumber(7)
  $core.String get tempo => $_getSZ(5);
  @$pb.TagNumber(7)
  set tempo($core.String value) => $_setString(5, value);
  @$pb.TagNumber(7)
  $core.bool hasTempo() => $_has(5);
  @$pb.TagNumber(7)
  void clearTempo() => $_clearField(7);

  /// A warmup skipped, or put back.
  @$pb.TagNumber(8)
  $core.bool get skipped => $_getBF(6);
  @$pb.TagNumber(8)
  set skipped($core.bool value) => $_setBool(6, value);
  @$pb.TagNumber(8)
  $core.bool hasSkipped() => $_has(6);
  @$pb.TagNumber(8)
  void clearSkipped() => $_clearField(8);

  /// Taken out of the workout (a set not done only).
  @$pb.TagNumber(9)
  $core.bool get cancelled => $_getBF(7);
  @$pb.TagNumber(9)
  set cancelled($core.bool value) => $_setBool(7, value);
  @$pb.TagNumber(9)
  $core.bool hasCancelled() => $_has(7);
  @$pb.TagNumber(9)
  void clearCancelled() => $_clearField(9);

  /// What target_reps counts.
  @$pb.TagNumber(10)
  Measure get measure => $_getN(8);
  @$pb.TagNumber(10)
  set measure(Measure value) => $_setField(10, value);
  @$pb.TagNumber(10)
  $core.bool hasMeasure() => $_has(8);
  @$pb.TagNumber(10)
  void clearMeasure() => $_clearField(10);

  /// The next set starts this long after this one started; 0: no interval.
  @$pb.TagNumber(11)
  $core.int get everySeconds => $_getIZ(9);
  @$pb.TagNumber(11)
  set everySeconds($core.int value) => $_setSignedInt32(9, value);
  @$pb.TagNumber(11)
  $core.bool hasEverySeconds() => $_has(9);
  @$pb.TagNumber(11)
  void clearEverySeconds() => $_clearField(11);

  /// A rep every this many ms; 0: no pace.
  @$pb.TagNumber(12)
  $core.int get repMs => $_getIZ(10);
  @$pb.TagNumber(12)
  set repMs($core.int value) => $_setSignedInt32(10, value);
  @$pb.TagNumber(12)
  $core.bool hasRepMs() => $_has(10);
  @$pb.TagNumber(12)
  void clearRepMs() => $_clearField(12);

  @$pb.TagNumber(13)
  SetStyle get style => $_getN(11);
  @$pb.TagNumber(13)
  set style(SetStyle value) => $_setField(13, value);
  @$pb.TagNumber(13)
  $core.bool hasStyle() => $_has(11);
  @$pb.TagNumber(13)
  void clearStyle() => $_clearField(13);
}

/// Lifts made one group (a superset, or a circuit of three or more): their
/// undone sets alternate, round by round. Each lift's round ends on the
/// program's transition rest, the last lift's on rest_seconds (0: its own).
class GroupExercisesRequest extends $pb.GeneratedMessage {
  factory GroupExercisesRequest({
    $core.String? workoutId,
    $core.Iterable<$core.String>? exercises,
    $core.int? restSeconds,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (exercises != null) result.exercises.addAll(exercises);
    if (restSeconds != null) result.restSeconds = restSeconds;
    return result;
  }

  GroupExercisesRequest._();

  factory GroupExercisesRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GroupExercisesRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GroupExercisesRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..pPS(2, _omitFieldNames ? '' : 'exercises')
    ..aI(3, _omitFieldNames ? '' : 'restSeconds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GroupExercisesRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GroupExercisesRequest copyWith(
          void Function(GroupExercisesRequest) updates) =>
      super.copyWith((message) => updates(message as GroupExercisesRequest))
          as GroupExercisesRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GroupExercisesRequest create() => GroupExercisesRequest._();
  @$core.override
  GroupExercisesRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GroupExercisesRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GroupExercisesRequest>(create);
  static GroupExercisesRequest? _defaultInstance;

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
}

/// Lifts taken out of their groups: their undone sets go back to one lift
/// after another, each round's rest the lift's own again.
class UngroupExercisesRequest extends $pb.GeneratedMessage {
  factory UngroupExercisesRequest({
    $core.String? workoutId,
    $core.Iterable<$core.String>? exercises,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (exercises != null) result.exercises.addAll(exercises);
    return result;
  }

  UngroupExercisesRequest._();

  factory UngroupExercisesRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory UngroupExercisesRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'UngroupExercisesRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..pPS(2, _omitFieldNames ? '' : 'exercises')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UngroupExercisesRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UngroupExercisesRequest copyWith(
          void Function(UngroupExercisesRequest) updates) =>
      super.copyWith((message) => updates(message as UngroupExercisesRequest))
          as UngroupExercisesRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static UngroupExercisesRequest create() => UngroupExercisesRequest._();
  @$core.override
  UngroupExercisesRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static UngroupExercisesRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<UngroupExercisesRequest>(create);
  static UngroupExercisesRequest? _defaultInstance;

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

class SkipWarmupsRequest extends $pb.GeneratedMessage {
  factory SkipWarmupsRequest({
    $core.String? workoutId,
    $core.String? proposedSetId,
    $core.String? exercise,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (proposedSetId != null) result.proposedSetId = proposedSetId;
    if (exercise != null) result.exercise = exercise;
    return result;
  }

  SkipWarmupsRequest._();

  factory SkipWarmupsRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SkipWarmupsRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SkipWarmupsRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(3, _omitFieldNames ? '' : 'proposedSetId')
    ..aOS(4, _omitFieldNames ? '' : 'exercise')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SkipWarmupsRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SkipWarmupsRequest copyWith(void Function(SkipWarmupsRequest) updates) =>
      super.copyWith((message) => updates(message as SkipWarmupsRequest))
          as SkipWarmupsRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SkipWarmupsRequest create() => SkipWarmupsRequest._();
  @$core.override
  SkipWarmupsRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SkipWarmupsRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SkipWarmupsRequest>(create);
  static SkipWarmupsRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  /// The one warmup to skip; empty skips every undone warmup of the exercise.
  @$pb.TagNumber(3)
  $core.String get proposedSetId => $_getSZ(1);
  @$pb.TagNumber(3)
  set proposedSetId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(3)
  $core.bool hasProposedSetId() => $_has(1);
  @$pb.TagNumber(3)
  void clearProposedSetId() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.String get exercise => $_getSZ(2);
  @$pb.TagNumber(4)
  set exercise($core.String value) => $_setString(2, value);
  @$pb.TagNumber(4)
  $core.bool hasExercise() => $_has(2);
  @$pb.TagNumber(4)
  void clearExercise() => $_clearField(4);
}

/// The answer to "how many more could you have done?" on a calibration rung
/// done in full. 0–1 ends the ramp there: the working sets are laid out from
/// the max the rung shows with that reserve. Just right ends it there too,
/// with the working sets at the rung's weight. 2–4 and 5+ re-plan the next
/// rung: the weight the max they imply leaves about one rep in reserve on a
/// 5-rep set, never less than the usual +10% rung. Or a specific jump
/// (jump_lb): the next rung is the rung's weight plus it, snapped to what
/// the lift can load (at least one step up); the ramp goes on, and the
/// rung's max counts the usual one rep in reserve. Exactly one of reps_left
/// and jump_lb is set; jump_lb must be over 0 and at most twice the rung's
/// weight. Applies only to the open question
/// (GetWorkoutResponse.rung_question_set_id); otherwise a no-op.
class AnswerRungRequest extends $pb.GeneratedMessage {
  factory AnswerRungRequest({
    $core.String? workoutId,
    $core.String? proposedSetId,
    RepsLeft? repsLeft,
    $core.double? jumpLb,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (proposedSetId != null) result.proposedSetId = proposedSetId;
    if (repsLeft != null) result.repsLeft = repsLeft;
    if (jumpLb != null) result.jumpLb = jumpLb;
    return result;
  }

  AnswerRungRequest._();

  factory AnswerRungRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory AnswerRungRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'AnswerRungRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'proposedSetId')
    ..aE<RepsLeft>(3, _omitFieldNames ? '' : 'repsLeft',
        enumValues: RepsLeft.values)
    ..aD(4, _omitFieldNames ? '' : 'jumpLb', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AnswerRungRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AnswerRungRequest copyWith(void Function(AnswerRungRequest) updates) =>
      super.copyWith((message) => updates(message as AnswerRungRequest))
          as AnswerRungRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static AnswerRungRequest create() => AnswerRungRequest._();
  @$core.override
  AnswerRungRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static AnswerRungRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<AnswerRungRequest>(create);
  static AnswerRungRequest? _defaultInstance;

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
  RepsLeft get repsLeft => $_getN(2);
  @$pb.TagNumber(3)
  set repsLeft(RepsLeft value) => $_setField(3, value);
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

/// How a lift went, once its sets are all done with every rep hit: easy,
/// perfect or hard. Said again, the last one counts.
class AnswerLiftRequest extends $pb.GeneratedMessage {
  factory AnswerLiftRequest({
    $core.String? workoutId,
    $core.String? exercise,
    LiftAnswer? answer,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (exercise != null) result.exercise = exercise;
    if (answer != null) result.answer = answer;
    return result;
  }

  AnswerLiftRequest._();

  factory AnswerLiftRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory AnswerLiftRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'AnswerLiftRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'exercise')
    ..aE<LiftAnswer>(3, _omitFieldNames ? '' : 'answer',
        enumValues: LiftAnswer.values)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AnswerLiftRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AnswerLiftRequest copyWith(void Function(AnswerLiftRequest) updates) =>
      super.copyWith((message) => updates(message as AnswerLiftRequest))
          as AnswerLiftRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static AnswerLiftRequest create() => AnswerLiftRequest._();
  @$core.override
  AnswerLiftRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static AnswerLiftRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<AnswerLiftRequest>(create);
  static AnswerLiftRequest? _defaultInstance;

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
  LiftAnswer get answer => $_getN(2);
  @$pb.TagNumber(3)
  set answer(LiftAnswer value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasAnswer() => $_has(2);
  @$pb.TagNumber(3)
  void clearAnswer() => $_clearField(3);
}

/// The answer to a set's effort target: reps left in the tank. Nothing asks
/// any more (26.51.8); it stays because older apps and changes already sent
/// hold it.
class AnswerEffortRequest extends $pb.GeneratedMessage {
  factory AnswerEffortRequest({
    $core.String? workoutId,
    $core.String? proposedSetId,
    RepsLeft? repsLeft,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (proposedSetId != null) result.proposedSetId = proposedSetId;
    if (repsLeft != null) result.repsLeft = repsLeft;
    return result;
  }

  AnswerEffortRequest._();

  factory AnswerEffortRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory AnswerEffortRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'AnswerEffortRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'proposedSetId')
    ..aE<RepsLeft>(3, _omitFieldNames ? '' : 'repsLeft',
        enumValues: RepsLeft.values)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AnswerEffortRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AnswerEffortRequest copyWith(void Function(AnswerEffortRequest) updates) =>
      super.copyWith((message) => updates(message as AnswerEffortRequest))
          as AnswerEffortRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static AnswerEffortRequest create() => AnswerEffortRequest._();
  @$core.override
  AnswerEffortRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static AnswerEffortRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<AnswerEffortRequest>(create);
  static AnswerEffortRequest? _defaultInstance;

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
  RepsLeft get repsLeft => $_getN(2);
  @$pb.TagNumber(3)
  set repsLeft(RepsLeft value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasRepsLeft() => $_has(2);
  @$pb.TagNumber(3)
  void clearRepsLeft() => $_clearField(3);
}

/// Begin a set: the workout is LIFTING it until its Done. Starting another
/// set moves the start to it; starting a done or cancelled set is a no-op.
class StartSetRequest extends $pb.GeneratedMessage {
  factory StartSetRequest({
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

  StartSetRequest._();

  factory StartSetRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory StartSetRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'StartSetRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'proposedSetId')
    ..aInt64(3, _omitFieldNames ? '' : 'startedAtMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  StartSetRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  StartSetRequest copyWith(void Function(StartSetRequest) updates) =>
      super.copyWith((message) => updates(message as StartSetRequest))
          as StartSetRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static StartSetRequest create() => StartSetRequest._();
  @$core.override
  StartSetRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static StartSetRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<StartSetRequest>(create);
  static StartSetRequest? _defaultInstance;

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

class CompleteSetRequest extends $pb.GeneratedMessage {
  factory CompleteSetRequest({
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

  CompleteSetRequest._();

  factory CompleteSetRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory CompleteSetRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'CompleteSetRequest',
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
  CompleteSetRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  CompleteSetRequest copyWith(void Function(CompleteSetRequest) updates) =>
      super.copyWith((message) => updates(message as CompleteSetRequest))
          as CompleteSetRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static CompleteSetRequest create() => CompleteSetRequest._();
  @$core.override
  CompleteSetRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static CompleteSetRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<CompleteSetRequest>(create);
  static CompleteSetRequest? _defaultInstance;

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

class DeleteCompletedSetRequest extends $pb.GeneratedMessage {
  factory DeleteCompletedSetRequest({
    $core.String? workoutId,
    $core.String? completedSetId,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (completedSetId != null) result.completedSetId = completedSetId;
    return result;
  }

  DeleteCompletedSetRequest._();

  factory DeleteCompletedSetRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory DeleteCompletedSetRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'DeleteCompletedSetRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'completedSetId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  DeleteCompletedSetRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  DeleteCompletedSetRequest copyWith(
          void Function(DeleteCompletedSetRequest) updates) =>
      super.copyWith((message) => updates(message as DeleteCompletedSetRequest))
          as DeleteCompletedSetRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static DeleteCompletedSetRequest create() => DeleteCompletedSetRequest._();
  @$core.override
  DeleteCompletedSetRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static DeleteCompletedSetRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<DeleteCompletedSetRequest>(create);
  static DeleteCompletedSetRequest? _defaultInstance;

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

/// Correct a done set after the fact (fewer reps, a different weight).
class EditCompletedSetRequest extends $pb.GeneratedMessage {
  factory EditCompletedSetRequest({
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

  EditCompletedSetRequest._();

  factory EditCompletedSetRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory EditCompletedSetRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'EditCompletedSetRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'completedSetId')
    ..aI(3, _omitFieldNames ? '' : 'actualReps')
    ..aD(4, _omitFieldNames ? '' : 'actualWeight',
        fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EditCompletedSetRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EditCompletedSetRequest copyWith(
          void Function(EditCompletedSetRequest) updates) =>
      super.copyWith((message) => updates(message as EditCompletedSetRequest))
          as EditCompletedSetRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static EditCompletedSetRequest create() => EditCompletedSetRequest._();
  @$core.override
  EditCompletedSetRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static EditCompletedSetRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<EditCompletedSetRequest>(create);
  static EditCompletedSetRequest? _defaultInstance;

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

class EndWorkoutRequest extends $pb.GeneratedMessage {
  factory EndWorkoutRequest({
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

  EndWorkoutRequest._();

  factory EndWorkoutRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory EndWorkoutRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'EndWorkoutRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aInt64(2, _omitFieldNames ? '' : 'endedAtMs')
    ..aI(3, _omitFieldNames ? '' : 'rating')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EndWorkoutRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EndWorkoutRequest copyWith(void Function(EndWorkoutRequest) updates) =>
      super.copyWith((message) => updates(message as EndWorkoutRequest))
          as EndWorkoutRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static EndWorkoutRequest create() => EndWorkoutRequest._();
  @$core.override
  EndWorkoutRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static EndWorkoutRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<EndWorkoutRequest>(create);
  static EndWorkoutRequest? _defaultInstance;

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

  @$pb.TagNumber(3)
  $core.int get rating => $_getIZ(2);
  @$pb.TagNumber(3)
  set rating($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasRating() => $_has(2);
  @$pb.TagNumber(3)
  void clearRating() => $_clearField(3);
}

/// Throw a workout away, under way or finished: it is gone from the account
/// (history, plans, maxes) as if it never happened.
class DiscardWorkoutRequest extends $pb.GeneratedMessage {
  factory DiscardWorkoutRequest({
    $core.String? workoutId,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    return result;
  }

  DiscardWorkoutRequest._();

  factory DiscardWorkoutRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory DiscardWorkoutRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'DiscardWorkoutRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  DiscardWorkoutRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  DiscardWorkoutRequest copyWith(
          void Function(DiscardWorkoutRequest) updates) =>
      super.copyWith((message) => updates(message as DiscardWorkoutRequest))
          as DiscardWorkoutRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static DiscardWorkoutRequest create() => DiscardWorkoutRequest._();
  @$core.override
  DiscardWorkoutRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static DiscardWorkoutRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<DiscardWorkoutRequest>(create);
  static DiscardWorkoutRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);
}

class DiscardWorkoutResponse extends $pb.GeneratedMessage {
  factory DiscardWorkoutResponse() => create();

  DiscardWorkoutResponse._();

  factory DiscardWorkoutResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory DiscardWorkoutResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'DiscardWorkoutResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  DiscardWorkoutResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  DiscardWorkoutResponse copyWith(
          void Function(DiscardWorkoutResponse) updates) =>
      super.copyWith((message) => updates(message as DiscardWorkoutResponse))
          as DiscardWorkoutResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static DiscardWorkoutResponse create() => DiscardWorkoutResponse._();
  @$core.override
  DiscardWorkoutResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static DiscardWorkoutResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<DiscardWorkoutResponse>(create);
  static DiscardWorkoutResponse? _defaultInstance;
}

class EndWorkoutResponse extends $pb.GeneratedMessage {
  factory EndWorkoutResponse({
    Workout? workout,
  }) {
    final result = create();
    if (workout != null) result.workout = workout;
    return result;
  }

  EndWorkoutResponse._();

  factory EndWorkoutResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory EndWorkoutResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'EndWorkoutResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<Workout>(1, _omitFieldNames ? '' : 'workout',
        subBuilder: Workout.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EndWorkoutResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EndWorkoutResponse copyWith(void Function(EndWorkoutResponse) updates) =>
      super.copyWith((message) => updates(message as EndWorkoutResponse))
          as EndWorkoutResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static EndWorkoutResponse create() => EndWorkoutResponse._();
  @$core.override
  EndWorkoutResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static EndWorkoutResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<EndWorkoutResponse>(create);
  static EndWorkoutResponse? _defaultInstance;

  @$pb.TagNumber(1)
  Workout get workout => $_getN(0);
  @$pb.TagNumber(1)
  set workout(Workout value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkout() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkout() => $_clearField(1);
  @$pb.TagNumber(1)
  Workout ensureWorkout() => $_ensure(0);
}

/// "Save these lifts as a template": the lifts done in a workout that
/// started from no template (each with a done working set, in workout order).
class TemplateOffer extends $pb.GeneratedMessage {
  factory TemplateOffer({
    $core.Iterable<$core.String>? exercises,
  }) {
    final result = create();
    if (exercises != null) result.exercises.addAll(exercises);
    return result;
  }

  TemplateOffer._();

  factory TemplateOffer.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory TemplateOffer.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'TemplateOffer',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPS(4, _omitFieldNames ? '' : 'exercises')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TemplateOffer clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TemplateOffer copyWith(void Function(TemplateOffer) updates) =>
      super.copyWith((message) => updates(message as TemplateOffer))
          as TemplateOffer;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static TemplateOffer create() => TemplateOffer._();
  @$core.override
  TemplateOffer createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static TemplateOffer getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<TemplateOffer>(create);
  static TemplateOffer? _defaultInstance;

  @$pb.TagNumber(4)
  $pb.PbList<$core.String> get exercises => $_getList(0);
}

/// One of the program's workouts (`workouts` in the program document): a
/// named, ordered list of exercises. Sets, reps, rest and weight come from
/// each exercise's progression. The list's order is the user's.
class WorkoutTemplate extends $pb.GeneratedMessage {
  factory WorkoutTemplate({
    $core.String? id,
    $core.String? name,
    $core.bool? inRotation,
    $core.Iterable<$core.String>? exercises,
    $core.String? notes,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (name != null) result.name = name;
    if (inRotation != null) result.inRotation = inRotation;
    if (exercises != null) result.exercises.addAll(exercises);
    if (notes != null) result.notes = notes;
    return result;
  }

  WorkoutTemplate._();

  factory WorkoutTemplate.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WorkoutTemplate.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WorkoutTemplate',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aOB(9, _omitFieldNames ? '' : 'inRotation')
    ..pPS(11, _omitFieldNames ? '' : 'exercises')
    ..aOS(12, _omitFieldNames ? '' : 'notes')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutTemplate clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutTemplate copyWith(void Function(WorkoutTemplate) updates) =>
      super.copyWith((message) => updates(message as WorkoutTemplate))
          as WorkoutTemplate;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WorkoutTemplate create() => WorkoutTemplate._();
  @$core.override
  WorkoutTemplate createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WorkoutTemplate getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WorkoutTemplate>(create);
  static WorkoutTemplate? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  /// In the rotation the suggestion picks from; out of it, a reserve (on
  /// Home, never suggested).
  @$pb.TagNumber(9)
  $core.bool get inRotation => $_getBF(2);
  @$pb.TagNumber(9)
  set inRotation($core.bool value) => $_setBool(2, value);
  @$pb.TagNumber(9)
  $core.bool hasInRotation() => $_has(2);
  @$pb.TagNumber(9)
  void clearInRotation() => $_clearField(9);

  @$pb.TagNumber(11)
  $pb.PbList<$core.String> get exercises => $_getList(3);

  /// Free text from whoever wrote it.
  @$pb.TagNumber(12)
  $core.String get notes => $_getSZ(4);
  @$pb.TagNumber(12)
  set notes($core.String value) => $_setString(4, value);
  @$pb.TagNumber(12)
  $core.bool hasNotes() => $_has(4);
  @$pb.TagNumber(12)
  void clearNotes() => $_clearField(12);
}

/// One entry of the template library (templates/library.yaml): a workout
/// anyone can copy into their own list. Copies are ordinary templates.
class LibraryTemplate extends $pb.GeneratedMessage {
  factory LibraryTemplate({
    $core.String? id,
    $core.String? name,
    $core.String? blurb,
    $core.String? groupLabel,
    $core.bool? isDefault,
    $core.Iterable<$core.String>? exercises,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (name != null) result.name = name;
    if (blurb != null) result.blurb = blurb;
    if (groupLabel != null) result.groupLabel = groupLabel;
    if (isDefault != null) result.isDefault = isDefault;
    if (exercises != null) result.exercises.addAll(exercises);
    return result;
  }

  LibraryTemplate._();

  factory LibraryTemplate.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory LibraryTemplate.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'LibraryTemplate',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aOS(3, _omitFieldNames ? '' : 'blurb')
    ..aOS(5, _omitFieldNames ? '' : 'groupLabel')
    ..aOB(7, _omitFieldNames ? '' : 'isDefault')
    ..pPS(8, _omitFieldNames ? '' : 'exercises')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LibraryTemplate clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LibraryTemplate copyWith(void Function(LibraryTemplate) updates) =>
      super.copyWith((message) => updates(message as LibraryTemplate))
          as LibraryTemplate;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static LibraryTemplate create() => LibraryTemplate._();
  @$core.override
  LibraryTemplate createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static LibraryTemplate getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<LibraryTemplate>(create);
  static LibraryTemplate? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get blurb => $_getSZ(2);
  @$pb.TagNumber(3)
  set blurb($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasBlurb() => $_has(2);
  @$pb.TagNumber(3)
  void clearBlurb() => $_clearField(3);

  @$pb.TagNumber(5)
  $core.String get groupLabel => $_getSZ(3);
  @$pb.TagNumber(5)
  set groupLabel($core.String value) => $_setString(3, value);
  @$pb.TagNumber(5)
  $core.bool hasGroupLabel() => $_has(3);
  @$pb.TagNumber(5)
  void clearGroupLabel() => $_clearField(5);

  @$pb.TagNumber(7)
  $core.bool get isDefault => $_getBF(4);
  @$pb.TagNumber(7)
  set isDefault($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(7)
  $core.bool hasIsDefault() => $_has(4);
  @$pb.TagNumber(7)
  void clearIsDefault() => $_clearField(7);

  @$pb.TagNumber(8)
  $pb.PbList<$core.String> get exercises => $_getList(5);
}

/// The template library and the ready-made plans it can make, answered by
/// the core.
class ListTemplateLibraryRequest extends $pb.GeneratedMessage {
  factory ListTemplateLibraryRequest() => create();

  ListTemplateLibraryRequest._();

  factory ListTemplateLibraryRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListTemplateLibraryRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListTemplateLibraryRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListTemplateLibraryRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListTemplateLibraryRequest copyWith(
          void Function(ListTemplateLibraryRequest) updates) =>
      super.copyWith(
              (message) => updates(message as ListTemplateLibraryRequest))
          as ListTemplateLibraryRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListTemplateLibraryRequest create() => ListTemplateLibraryRequest._();
  @$core.override
  ListTemplateLibraryRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListTemplateLibraryRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListTemplateLibraryRequest>(create);
  static ListTemplateLibraryRequest? _defaultInstance;
}

class ListTemplateLibraryResponse extends $pb.GeneratedMessage {
  factory ListTemplateLibraryResponse({
    $core.Iterable<LibraryTemplate>? templates,
    $core.Iterable<LibraryPlan>? plans,
  }) {
    final result = create();
    if (templates != null) result.templates.addAll(templates);
    if (plans != null) result.plans.addAll(plans);
    return result;
  }

  ListTemplateLibraryResponse._();

  factory ListTemplateLibraryResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListTemplateLibraryResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListTemplateLibraryResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<LibraryTemplate>(1, _omitFieldNames ? '' : 'templates',
        subBuilder: LibraryTemplate.create)
    ..pPM<LibraryPlan>(2, _omitFieldNames ? '' : 'plans',
        subBuilder: LibraryPlan.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListTemplateLibraryResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListTemplateLibraryResponse copyWith(
          void Function(ListTemplateLibraryResponse) updates) =>
      super.copyWith(
              (message) => updates(message as ListTemplateLibraryResponse))
          as ListTemplateLibraryResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListTemplateLibraryResponse create() =>
      ListTemplateLibraryResponse._();
  @$core.override
  ListTemplateLibraryResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListTemplateLibraryResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListTemplateLibraryResponse>(create);
  static ListTemplateLibraryResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<LibraryTemplate> get templates => $_getList(0);

  /// The ready-made rotations, each naming only templates listed here.
  /// Filled by the core from the plans built in; the server's sync leaves
  /// it empty.
  @$pb.TagNumber(2)
  $pb.PbList<LibraryPlan> get plans => $_getList(1);
}

/// A ready-made rotation (templates/library.yaml, `plans`): library
/// entries, in the order the rotation takes them.
class LibraryPlan extends $pb.GeneratedMessage {
  factory LibraryPlan({
    $core.String? id,
    $core.String? name,
    $core.String? blurb,
    $core.Iterable<$core.String>? libraryIds,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (name != null) result.name = name;
    if (blurb != null) result.blurb = blurb;
    if (libraryIds != null) result.libraryIds.addAll(libraryIds);
    return result;
  }

  LibraryPlan._();

  factory LibraryPlan.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory LibraryPlan.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'LibraryPlan',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aOS(3, _omitFieldNames ? '' : 'blurb')
    ..pPS(4, _omitFieldNames ? '' : 'libraryIds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LibraryPlan clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LibraryPlan copyWith(void Function(LibraryPlan) updates) =>
      super.copyWith((message) => updates(message as LibraryPlan))
          as LibraryPlan;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static LibraryPlan create() => LibraryPlan._();
  @$core.override
  LibraryPlan createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static LibraryPlan getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<LibraryPlan>(create);
  static LibraryPlan? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get blurb => $_getSZ(2);
  @$pb.TagNumber(3)
  set blurb($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasBlurb() => $_has(2);
  @$pb.TagNumber(3)
  void clearBlurb() => $_clearField(3);

  @$pb.TagNumber(4)
  $pb.PbList<$core.String> get libraryIds => $_getList(3);
}

/// Makes a ready-made plan the rotation: its entries the user does not
/// have are copied into the program, then the user's workout for each entry
/// goes first, in the plan's order, as the rotation, and everything else
/// after it as reserves. Nothing is deleted. One program edit.
class ApplyLibraryPlanRequest extends $pb.GeneratedMessage {
  factory ApplyLibraryPlanRequest({
    $core.String? planId,
  }) {
    final result = create();
    if (planId != null) result.planId = planId;
    return result;
  }

  ApplyLibraryPlanRequest._();

  factory ApplyLibraryPlanRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ApplyLibraryPlanRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ApplyLibraryPlanRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'planId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ApplyLibraryPlanRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ApplyLibraryPlanRequest copyWith(
          void Function(ApplyLibraryPlanRequest) updates) =>
      super.copyWith((message) => updates(message as ApplyLibraryPlanRequest))
          as ApplyLibraryPlanRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ApplyLibraryPlanRequest create() => ApplyLibraryPlanRequest._();
  @$core.override
  ApplyLibraryPlanRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ApplyLibraryPlanRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ApplyLibraryPlanRequest>(create);
  static ApplyLibraryPlanRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get planId => $_getSZ(0);
  @$pb.TagNumber(1)
  set planId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasPlanId() => $_has(0);
  @$pb.TagNumber(1)
  void clearPlanId() => $_clearField(1);
}

class ApplyLibraryPlanResponse extends $pb.GeneratedMessage {
  factory ApplyLibraryPlanResponse() => create();

  ApplyLibraryPlanResponse._();

  factory ApplyLibraryPlanResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ApplyLibraryPlanResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ApplyLibraryPlanResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ApplyLibraryPlanResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ApplyLibraryPlanResponse copyWith(
          void Function(ApplyLibraryPlanResponse) updates) =>
      super.copyWith((message) => updates(message as ApplyLibraryPlanResponse))
          as ApplyLibraryPlanResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ApplyLibraryPlanResponse create() => ApplyLibraryPlanResponse._();
  @$core.override
  ApplyLibraryPlanResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ApplyLibraryPlanResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ApplyLibraryPlanResponse>(create);
  static ApplyLibraryPlanResponse? _defaultInstance;
}

/// Copies library entries into the program's workouts, skipping any the
/// caller already has (a workout copied from it).
class AddLibraryTemplatesRequest extends $pb.GeneratedMessage {
  factory AddLibraryTemplatesRequest({
    $core.Iterable<$core.String>? libraryIds,
    $core.bool? inRotation,
  }) {
    final result = create();
    if (libraryIds != null) result.libraryIds.addAll(libraryIds);
    if (inRotation != null) result.inRotation = inRotation;
    return result;
  }

  AddLibraryTemplatesRequest._();

  factory AddLibraryTemplatesRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory AddLibraryTemplatesRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'AddLibraryTemplatesRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPS(1, _omitFieldNames ? '' : 'libraryIds')
    ..aOB(3, _omitFieldNames ? '' : 'inRotation')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AddLibraryTemplatesRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AddLibraryTemplatesRequest copyWith(
          void Function(AddLibraryTemplatesRequest) updates) =>
      super.copyWith(
              (message) => updates(message as AddLibraryTemplatesRequest))
          as AddLibraryTemplatesRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static AddLibraryTemplatesRequest create() => AddLibraryTemplatesRequest._();
  @$core.override
  AddLibraryTemplatesRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static AddLibraryTemplatesRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<AddLibraryTemplatesRequest>(create);
  static AddLibraryTemplatesRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<$core.String> get libraryIds => $_getList(0);

  /// Into the rotation; otherwise (the default) they are reserves.
  @$pb.TagNumber(3)
  $core.bool get inRotation => $_getBF(1);
  @$pb.TagNumber(3)
  set inRotation($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(3)
  $core.bool hasInRotation() => $_has(1);
  @$pb.TagNumber(3)
  void clearInRotation() => $_clearField(3);
}

class AddLibraryTemplatesResponse extends $pb.GeneratedMessage {
  factory AddLibraryTemplatesResponse() => create();

  AddLibraryTemplatesResponse._();

  factory AddLibraryTemplatesResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory AddLibraryTemplatesResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'AddLibraryTemplatesResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AddLibraryTemplatesResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AddLibraryTemplatesResponse copyWith(
          void Function(AddLibraryTemplatesResponse) updates) =>
      super.copyWith(
              (message) => updates(message as AddLibraryTemplatesResponse))
          as AddLibraryTemplatesResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static AddLibraryTemplatesResponse create() =>
      AddLibraryTemplatesResponse._();
  @$core.override
  AddLibraryTemplatesResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static AddLibraryTemplatesResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<AddLibraryTemplatesResponse>(create);
  static AddLibraryTemplatesResponse? _defaultInstance;
}

/// Weighted hard sets for one muscle over the program's window. A
/// completed working set counts what its lift's weights say for the muscle
/// (1 a whole set); warmups and cancelled sets count 0.
class MuscleVolume extends $pb.GeneratedMessage {
  factory MuscleVolume({
    $core.double? completedSets7d,
    $core.int? targetLow,
    $core.int? targetHigh,
    $core.String? key,
    $core.double? completion,
  }) {
    final result = create();
    if (completedSets7d != null) result.completedSets7d = completedSets7d;
    if (targetLow != null) result.targetLow = targetLow;
    if (targetHigh != null) result.targetHigh = targetHigh;
    if (key != null) result.key = key;
    if (completion != null) result.completion = completion;
    return result;
  }

  MuscleVolume._();

  factory MuscleVolume.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory MuscleVolume.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MuscleVolume',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aD(2, _omitFieldNames ? '' : 'completedSets7d',
        protoName: 'completed_sets_7d', fieldType: $pb.PbFieldType.OF)
    ..aI(3, _omitFieldNames ? '' : 'targetLow')
    ..aI(4, _omitFieldNames ? '' : 'targetHigh')
    ..aOS(5, _omitFieldNames ? '' : 'key')
    ..aD(6, _omitFieldNames ? '' : 'completion', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MuscleVolume clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MuscleVolume copyWith(void Function(MuscleVolume) updates) =>
      super.copyWith((message) => updates(message as MuscleVolume))
          as MuscleVolume;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static MuscleVolume create() => MuscleVolume._();
  @$core.override
  MuscleVolume createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static MuscleVolume getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MuscleVolume>(create);
  static MuscleVolume? _defaultInstance;

  /// For a muscle group of small muscles, its completion as sets of
  /// target_low, so a bar of one over the other is right.
  @$pb.TagNumber(2)
  $core.double get completedSets7d => $_getN(0);
  @$pb.TagNumber(2)
  set completedSets7d($core.double value) => $_setFloat(0, value);
  @$pb.TagNumber(2)
  $core.bool hasCompletedSets7d() => $_has(0);
  @$pb.TagNumber(2)
  void clearCompletedSets7d() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get targetLow => $_getIZ(1);
  @$pb.TagNumber(3)
  set targetLow($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(3)
  $core.bool hasTargetLow() => $_has(1);
  @$pb.TagNumber(3)
  void clearTargetLow() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get targetHigh => $_getIZ(2);
  @$pb.TagNumber(4)
  set targetHigh($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(4)
  $core.bool hasTargetHigh() => $_has(2);
  @$pb.TagNumber(4)
  void clearTargetHigh() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.String get key => $_getSZ(3);
  @$pb.TagNumber(5)
  set key($core.String value) => $_setString(3, value);
  @$pb.TagNumber(5)
  $core.bool hasKey() => $_has(3);
  @$pb.TagNumber(5)
  void clearKey() => $_clearField(5);

  /// How much of its week it has had, 0 to 1 (core/src/muscles.rs).
  @$pb.TagNumber(6)
  $core.double get completion => $_getN(4);
  @$pb.TagNumber(6)
  set completion($core.double value) => $_setFloat(4, value);
  @$pb.TagNumber(6)
  $core.bool hasCompletion() => $_has(4);
  @$pb.TagNumber(6)
  void clearCompletion() => $_clearField(6);
}

class MuscleRecoveryStatus extends $pb.GeneratedMessage {
  factory MuscleRecoveryStatus({
    $fixnum.Int64? hoursRemaining,
    $core.bool? recovered,
    $core.String? key,
  }) {
    final result = create();
    if (hoursRemaining != null) result.hoursRemaining = hoursRemaining;
    if (recovered != null) result.recovered = recovered;
    if (key != null) result.key = key;
    return result;
  }

  MuscleRecoveryStatus._();

  factory MuscleRecoveryStatus.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory MuscleRecoveryStatus.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MuscleRecoveryStatus',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aInt64(6, _omitFieldNames ? '' : 'hoursRemaining')
    ..aOB(7, _omitFieldNames ? '' : 'recovered')
    ..aOS(10, _omitFieldNames ? '' : 'key')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MuscleRecoveryStatus clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MuscleRecoveryStatus copyWith(void Function(MuscleRecoveryStatus) updates) =>
      super.copyWith((message) => updates(message as MuscleRecoveryStatus))
          as MuscleRecoveryStatus;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static MuscleRecoveryStatus create() => MuscleRecoveryStatus._();
  @$core.override
  MuscleRecoveryStatus createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static MuscleRecoveryStatus getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MuscleRecoveryStatus>(create);
  static MuscleRecoveryStatus? _defaultInstance;

  @$pb.TagNumber(6)
  $fixnum.Int64 get hoursRemaining => $_getI64(0);
  @$pb.TagNumber(6)
  set hoursRemaining($fixnum.Int64 value) => $_setInt64(0, value);
  @$pb.TagNumber(6)
  $core.bool hasHoursRemaining() => $_has(0);
  @$pb.TagNumber(6)
  void clearHoursRemaining() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.bool get recovered => $_getBF(1);
  @$pb.TagNumber(7)
  set recovered($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(7)
  $core.bool hasRecovered() => $_has(1);
  @$pb.TagNumber(7)
  void clearRecovered() => $_clearField(7);

  @$pb.TagNumber(10)
  $core.String get key => $_getSZ(2);
  @$pb.TagNumber(10)
  set key($core.String value) => $_setString(2, value);
  @$pb.TagNumber(10)
  $core.bool hasKey() => $_has(2);
  @$pb.TagNumber(10)
  void clearKey() => $_clearField(10);
}

class GetHomeRequest extends $pb.GeneratedMessage {
  factory GetHomeRequest({
    $core.int? utcOffsetSeconds,
  }) {
    final result = create();
    if (utcOffsetSeconds != null) result.utcOffsetSeconds = utcOffsetSeconds;
    return result;
  }

  GetHomeRequest._();

  factory GetHomeRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetHomeRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetHomeRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aI(2, _omitFieldNames ? '' : 'utcOffsetSeconds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetHomeRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetHomeRequest copyWith(void Function(GetHomeRequest) updates) =>
      super.copyWith((message) => updates(message as GetHomeRequest))
          as GetHomeRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetHomeRequest create() => GetHomeRequest._();
  @$core.override
  GetHomeRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetHomeRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetHomeRequest>(create);
  static GetHomeRequest? _defaultInstance;

  /// The phone's offset from UTC, in seconds east: which day it is for a
  /// program that schedules by the day of the week.
  @$pb.TagNumber(2)
  $core.int get utcOffsetSeconds => $_getIZ(0);
  @$pb.TagNumber(2)
  set utcOffsetSeconds($core.int value) => $_setSignedInt32(0, value);
  @$pb.TagNumber(2)
  $core.bool hasUtcOffsetSeconds() => $_has(0);
  @$pb.TagNumber(2)
  void clearUtcOffsetSeconds() => $_clearField(2);
}

class GetHomeResponse extends $pb.GeneratedMessage {
  factory GetHomeResponse({
    $core.Iterable<WorkoutTemplate>? templates,
    $core.String? activeWorkoutId,
    $core.Iterable<MuscleVolume>? volume,
    $core.Iterable<MuscleRecoveryStatus>? recovery,
    $core.String? suggestedTemplateId,
    $core.bool? onboarded,
    $core.Iterable<ExercisePlan>? plans,
    $core.Iterable<TemplatePlan>? templatePlans,
    SuggestionReason? suggestionReason,
    RotationCheck? rotationCheck,
    $core.Iterable<$core.String>? addableLibraryIds,
    $core.String? currentPlanId,
    $core.Iterable<$fixnum.Int64>? recentStartedAtMs,
    $core.Iterable<UpcomingWorkout>? upcoming,
    PhaseStatus? phase,
    $core.bool? setupDone,
    $core.Iterable<MuscleStanding>? muscles,
    $core.Iterable<GroupStanding>? groups,
    $core.bool? smallMuscles,
  }) {
    final result = create();
    if (templates != null) result.templates.addAll(templates);
    if (activeWorkoutId != null) result.activeWorkoutId = activeWorkoutId;
    if (volume != null) result.volume.addAll(volume);
    if (recovery != null) result.recovery.addAll(recovery);
    if (suggestedTemplateId != null)
      result.suggestedTemplateId = suggestedTemplateId;
    if (onboarded != null) result.onboarded = onboarded;
    if (plans != null) result.plans.addAll(plans);
    if (templatePlans != null) result.templatePlans.addAll(templatePlans);
    if (suggestionReason != null) result.suggestionReason = suggestionReason;
    if (rotationCheck != null) result.rotationCheck = rotationCheck;
    if (addableLibraryIds != null)
      result.addableLibraryIds.addAll(addableLibraryIds);
    if (currentPlanId != null) result.currentPlanId = currentPlanId;
    if (recentStartedAtMs != null)
      result.recentStartedAtMs.addAll(recentStartedAtMs);
    if (upcoming != null) result.upcoming.addAll(upcoming);
    if (phase != null) result.phase = phase;
    if (setupDone != null) result.setupDone = setupDone;
    if (muscles != null) result.muscles.addAll(muscles);
    if (groups != null) result.groups.addAll(groups);
    if (smallMuscles != null) result.smallMuscles = smallMuscles;
    return result;
  }

  GetHomeResponse._();

  factory GetHomeResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetHomeResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetHomeResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<WorkoutTemplate>(1, _omitFieldNames ? '' : 'templates',
        subBuilder: WorkoutTemplate.create)
    ..aOS(3, _omitFieldNames ? '' : 'activeWorkoutId')
    ..pPM<MuscleVolume>(5, _omitFieldNames ? '' : 'volume',
        subBuilder: MuscleVolume.create)
    ..pPM<MuscleRecoveryStatus>(6, _omitFieldNames ? '' : 'recovery',
        subBuilder: MuscleRecoveryStatus.create)
    ..aOS(7, _omitFieldNames ? '' : 'suggestedTemplateId')
    ..aOB(9, _omitFieldNames ? '' : 'onboarded')
    ..pPM<ExercisePlan>(10, _omitFieldNames ? '' : 'plans',
        subBuilder: ExercisePlan.create)
    ..pPM<TemplatePlan>(11, _omitFieldNames ? '' : 'templatePlans',
        subBuilder: TemplatePlan.create)
    ..aOM<SuggestionReason>(13, _omitFieldNames ? '' : 'suggestionReason',
        subBuilder: SuggestionReason.create)
    ..aOM<RotationCheck>(14, _omitFieldNames ? '' : 'rotationCheck',
        subBuilder: RotationCheck.create)
    ..pPS(16, _omitFieldNames ? '' : 'addableLibraryIds')
    ..aOS(17, _omitFieldNames ? '' : 'currentPlanId')
    ..p<$fixnum.Int64>(
        19, _omitFieldNames ? '' : 'recentStartedAtMs', $pb.PbFieldType.K6)
    ..pPM<UpcomingWorkout>(20, _omitFieldNames ? '' : 'upcoming',
        subBuilder: UpcomingWorkout.create)
    ..aOM<PhaseStatus>(21, _omitFieldNames ? '' : 'phase',
        subBuilder: PhaseStatus.create)
    ..aOB(22, _omitFieldNames ? '' : 'setupDone')
    ..pPM<MuscleStanding>(23, _omitFieldNames ? '' : 'muscles',
        subBuilder: MuscleStanding.create)
    ..pPM<GroupStanding>(24, _omitFieldNames ? '' : 'groups',
        subBuilder: GroupStanding.create)
    ..aOB(25, _omitFieldNames ? '' : 'smallMuscles')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetHomeResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetHomeResponse copyWith(void Function(GetHomeResponse) updates) =>
      super.copyWith((message) => updates(message as GetHomeResponse))
          as GetHomeResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetHomeResponse create() => GetHomeResponse._();
  @$core.override
  GetHomeResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetHomeResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetHomeResponse>(create);
  static GetHomeResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<WorkoutTemplate> get templates => $_getList(0);

  @$pb.TagNumber(3)
  $core.String get activeWorkoutId => $_getSZ(1);
  @$pb.TagNumber(3)
  set activeWorkoutId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(3)
  $core.bool hasActiveWorkoutId() => $_has(1);
  @$pb.TagNumber(3)
  void clearActiveWorkoutId() => $_clearField(3);

  @$pb.TagNumber(5)
  $pb.PbList<MuscleVolume> get volume => $_getList(2);

  @$pb.TagNumber(6)
  $pb.PbList<MuscleRecoveryStatus> get recovery => $_getList(3);

  /// A stateless suggestion from the rotation: the template whose
  /// recovered muscles are furthest below the volume band, ties (within
  /// 20% of the best) to the least recently started. Never a
  /// gate: any template can be started. Empty when nothing is in rotation.
  @$pb.TagNumber(7)
  $core.String get suggestedTemplateId => $_getSZ(4);
  @$pb.TagNumber(7)
  set suggestedTemplateId($core.String value) => $_setString(4, value);
  @$pb.TagNumber(7)
  $core.bool hasSuggestedTemplateId() => $_has(4);
  @$pb.TagNumber(7)
  void clearSuggestedTemplateId() => $_clearField(7);

  @$pb.TagNumber(9)
  $core.bool get onboarded => $_getBF(5);
  @$pb.TagNumber(9)
  set onboarded($core.bool value) => $_setBool(5, value);
  @$pb.TagNumber(9)
  $core.bool hasOnboarded() => $_has(5);
  @$pb.TagNumber(9)
  void clearOnboarded() => $_clearField(9);

  /// Every exercise in the program, planned at the home's now on its own (a
  /// workout of that one lift).
  @$pb.TagNumber(10)
  $pb.PbList<ExercisePlan> get plans => $_getList(6);

  /// Each template's lifts, planned at the home's now: exactly
  /// what starting it then records.
  @$pb.TagNumber(11)
  $pb.PbList<TemplatePlan> get templatePlans => $_getList(7);

  @$pb.TagNumber(13)
  SuggestionReason get suggestionReason => $_getN(8);
  @$pb.TagNumber(13)
  set suggestionReason(SuggestionReason value) => $_setField(13, value);
  @$pb.TagNumber(13)
  $core.bool hasSuggestionReason() => $_has(8);
  @$pb.TagNumber(13)
  void clearSuggestionReason() => $_clearField(13);
  @$pb.TagNumber(13)
  SuggestionReason ensureSuggestionReason() => $_ensure(8);

  /// The rotation's shape, one pass through it: sets per muscle, what is
  /// wrong with it, and what each workout outside it would add.
  @$pb.TagNumber(14)
  RotationCheck get rotationCheck => $_getN(9);
  @$pb.TagNumber(14)
  set rotationCheck(RotationCheck value) => $_setField(14, value);
  @$pb.TagNumber(14)
  $core.bool hasRotationCheck() => $_has(9);
  @$pb.TagNumber(14)
  void clearRotationCheck() => $_clearField(14);
  @$pb.TagNumber(14)
  RotationCheck ensureRotationCheck() => $_ensure(9);

  /// The library entries the user does not have (no template follows one or
  /// was made from it): what the Add sheet offers.
  @$pb.TagNumber(16)
  $pb.PbList<$core.String> get addableLibraryIds => $_getList(10);

  /// The ready-made plan (LibraryPlan.id) the rotation already is: the same
  /// workouts, each following or made from one of its entries, in any
  /// order. Empty when none.
  @$pb.TagNumber(17)
  $core.String get currentPlanId => $_getSZ(11);
  @$pb.TagNumber(17)
  set currentPlanId($core.String value) => $_setString(11, value);
  @$pb.TagNumber(17)
  $core.bool hasCurrentPlanId() => $_has(11);
  @$pb.TagNumber(17)
  void clearCurrentPlanId() => $_clearField(17);

  /// When each workout of the last two weeks started (unix ms), oldest
  /// first: Home's week marks the days.
  @$pb.TagNumber(19)
  $pb.PbList<$fixnum.Int64> get recentStartedAtMs => $_getList(12);

  /// The suggestion and those after it, each as if the one before were
  /// done when it was due: Home's week marks the days they fall on.
  @$pb.TagNumber(20)
  $pb.PbList<UpcomingWorkout> get upcoming => $_getList(13);

  /// Where the programme's phases are; unset without phases (or before
  /// they're started).
  @$pb.TagNumber(21)
  PhaseStatus get phase => $_getN(14);
  @$pb.TagNumber(21)
  set phase(PhaseStatus value) => $_setField(21, value);
  @$pb.TagNumber(21)
  $core.bool hasPhase() => $_has(14);
  @$pb.TagNumber(21)
  void clearPhase() => $_clearField(21);
  @$pb.TagNumber(21)
  PhaseStatus ensurePhase() => $_ensure(14);

  /// Setup was finished, on any phone, or something was trained (or
  /// imported): never send them through setup again. `onboarded` alone can
  /// mean an assistant saved workouts while they were still in it.
  @$pb.TagNumber(22)
  $core.bool get setupDone => $_getBF(15);
  @$pb.TagNumber(22)
  set setupDone($core.bool value) => $_setBool(15, value);
  @$pb.TagNumber(22)
  $core.bool hasSetupDone() => $_has(15);
  @$pb.TagNumber(22)
  void clearSetupDone() => $_clearField(22);

  /// Every small muscle with a set this week or some recovery left.
  @$pb.TagNumber(23)
  $pb.PbList<MuscleStanding> get muscles => $_getList(16);

  /// The groups on Home, in order.
  @$pb.TagNumber(24)
  $pb.PbList<GroupStanding> get groups => $_getList(17);

  /// The account counts its sets for small muscles (ListExercisesResponse).
  @$pb.TagNumber(25)
  $core.bool get smallMuscles => $_getBF(18);
  @$pb.TagNumber(25)
  set smallMuscles($core.bool value) => $_setBool(18, value);
  @$pb.TagNumber(25)
  $core.bool hasSmallMuscles() => $_has(18);
  @$pb.TagNumber(25)
  void clearSmallMuscles() => $_clearField(25);
}

/// The phase running and where in it.
class PhaseStatus extends $pb.GeneratedMessage {
  factory PhaseStatus({
    $core.String? phaseId,
    $core.String? name,
    $core.int? week,
    $core.int? weeks,
    $core.double? scale,
    $core.bool? detour,
    $core.String? nextName,
  }) {
    final result = create();
    if (phaseId != null) result.phaseId = phaseId;
    if (name != null) result.name = name;
    if (week != null) result.week = week;
    if (weeks != null) result.weeks = weeks;
    if (scale != null) result.scale = scale;
    if (detour != null) result.detour = detour;
    if (nextName != null) result.nextName = nextName;
    return result;
  }

  PhaseStatus._();

  factory PhaseStatus.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory PhaseStatus.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PhaseStatus',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'phaseId')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aI(3, _omitFieldNames ? '' : 'week')
    ..aI(4, _omitFieldNames ? '' : 'weeks')
    ..aD(5, _omitFieldNames ? '' : 'scale', fieldType: $pb.PbFieldType.OF)
    ..aOB(6, _omitFieldNames ? '' : 'detour')
    ..aOS(7, _omitFieldNames ? '' : 'nextName')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PhaseStatus clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PhaseStatus copyWith(void Function(PhaseStatus) updates) =>
      super.copyWith((message) => updates(message as PhaseStatus))
          as PhaseStatus;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static PhaseStatus create() => PhaseStatus._();
  @$core.override
  PhaseStatus createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static PhaseStatus getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PhaseStatus>(create);
  static PhaseStatus? _defaultInstance;

  /// "" for the programme's own deload (one with no phase that deloads).
  @$pb.TagNumber(1)
  $core.String get phaseId => $_getSZ(0);
  @$pb.TagNumber(1)
  set phaseId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasPhaseId() => $_has(0);
  @$pb.TagNumber(1)
  void clearPhaseId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  /// 1 in its first week, of `weeks`.
  @$pb.TagNumber(3)
  $core.int get week => $_getIZ(2);
  @$pb.TagNumber(3)
  set week($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasWeek() => $_has(2);
  @$pb.TagNumber(3)
  void clearWeek() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get weeks => $_getIZ(3);
  @$pb.TagNumber(4)
  set weeks($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasWeeks() => $_has(3);
  @$pb.TagNumber(4)
  void clearWeeks() => $_clearField(4);

  /// Every planned weight times this: a deload's 0.6, else 1.
  @$pb.TagNumber(5)
  $core.double get scale => $_getN(4);
  @$pb.TagNumber(5)
  set scale($core.double value) => $_setFloat(4, value);
  @$pb.TagNumber(5)
  $core.bool hasScale() => $_has(4);
  @$pb.TagNumber(5)
  void clearScale() => $_clearField(5);

  /// A "deload now", not the phases in their order.
  @$pb.TagNumber(6)
  $core.bool get detour => $_getBF(5);
  @$pb.TagNumber(6)
  set detour($core.bool value) => $_setBool(5, value);
  @$pb.TagNumber(6)
  $core.bool hasDetour() => $_has(5);
  @$pb.TagNumber(6)
  void clearDetour() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.String get nextName => $_getSZ(6);
  @$pb.TagNumber(7)
  set nextName($core.String value) => $_setString(6, value);
  @$pb.TagNumber(7)
  $core.bool hasNextName() => $_has(6);
  @$pb.TagNumber(7)
  void clearNextName() => $_clearField(7);
}

/// Run the programme's phases from `phase_id` now, or (deload) run a deload
/// now and come back to where they were.
class StartPhaseRequest extends $pb.GeneratedMessage {
  factory StartPhaseRequest({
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

  StartPhaseRequest._();

  factory StartPhaseRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory StartPhaseRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'StartPhaseRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'phaseId')
    ..aOB(2, _omitFieldNames ? '' : 'deload')
    ..aI(3, _omitFieldNames ? '' : 'utcOffsetSeconds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  StartPhaseRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  StartPhaseRequest copyWith(void Function(StartPhaseRequest) updates) =>
      super.copyWith((message) => updates(message as StartPhaseRequest))
          as StartPhaseRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static StartPhaseRequest create() => StartPhaseRequest._();
  @$core.override
  StartPhaseRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static StartPhaseRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<StartPhaseRequest>(create);
  static StartPhaseRequest? _defaultInstance;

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

  /// The phone's, east of UTC: the weeks are counted in it. Unset (an
  /// assistant): the last phases' offset.
  @$pb.TagNumber(3)
  $core.int get utcOffsetSeconds => $_getIZ(2);
  @$pb.TagNumber(3)
  set utcOffsetSeconds($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasUtcOffsetSeconds() => $_has(2);
  @$pb.TagNumber(3)
  void clearUtcOffsetSeconds() => $_clearField(3);
}

class StartPhaseResponse extends $pb.GeneratedMessage {
  factory StartPhaseResponse({
    PhaseStatus? phase,
  }) {
    final result = create();
    if (phase != null) result.phase = phase;
    return result;
  }

  StartPhaseResponse._();

  factory StartPhaseResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory StartPhaseResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'StartPhaseResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<PhaseStatus>(1, _omitFieldNames ? '' : 'phase',
        subBuilder: PhaseStatus.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  StartPhaseResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  StartPhaseResponse copyWith(void Function(StartPhaseResponse) updates) =>
      super.copyWith((message) => updates(message as StartPhaseResponse))
          as StartPhaseResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static StartPhaseResponse create() => StartPhaseResponse._();
  @$core.override
  StartPhaseResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static StartPhaseResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<StartPhaseResponse>(create);
  static StartPhaseResponse? _defaultInstance;

  @$pb.TagNumber(1)
  PhaseStatus get phase => $_getN(0);
  @$pb.TagNumber(1)
  set phase(PhaseStatus value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasPhase() => $_has(0);
  @$pb.TagNumber(1)
  void clearPhase() => $_clearField(1);
  @$pb.TagNumber(1)
  PhaseStatus ensurePhase() => $_ensure(0);
}

class UpcomingWorkout extends $pb.GeneratedMessage {
  factory UpcomingWorkout({
    $core.String? templateId,
    $fixnum.Int64? dueAtMs,
  }) {
    final result = create();
    if (templateId != null) result.templateId = templateId;
    if (dueAtMs != null) result.dueAtMs = dueAtMs;
    return result;
  }

  UpcomingWorkout._();

  factory UpcomingWorkout.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory UpcomingWorkout.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'UpcomingWorkout',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'templateId')
    ..aInt64(2, _omitFieldNames ? '' : 'dueAtMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UpcomingWorkout clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UpcomingWorkout copyWith(void Function(UpcomingWorkout) updates) =>
      super.copyWith((message) => updates(message as UpcomingWorkout))
          as UpcomingWorkout;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static UpcomingWorkout create() => UpcomingWorkout._();
  @$core.override
  UpcomingWorkout createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static UpcomingWorkout getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<UpcomingWorkout>(create);
  static UpcomingWorkout? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get templateId => $_getSZ(0);
  @$pb.TagNumber(1)
  set templateId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasTemplateId() => $_has(0);
  @$pb.TagNumber(1)
  void clearTemplateId() => $_clearField(1);

  /// When it's due (unix ms; 0: now).
  @$pb.TagNumber(2)
  $fixnum.Int64 get dueAtMs => $_getI64(1);
  @$pb.TagNumber(2)
  set dueAtMs($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasDueAtMs() => $_has(1);
  @$pb.TagNumber(2)
  void clearDueAtMs() => $_clearField(2);
}

/// Why the suggestion is the template it is.
class SuggestionReason extends $pb.GeneratedMessage {
  factory SuggestionReason({
    $core.Iterable<SuggestionMuscle>? behind,
    $core.Iterable<RecoveringMuscle>? recovering,
    $core.bool? fallback,
    RecoveringMuscle? firstLiftRecovering,
    NextRule? rule,
    $core.int? daysUntil,
    $core.double? score,
    $fixnum.Int64? dueAtMs,
  }) {
    final result = create();
    if (behind != null) result.behind.addAll(behind);
    if (recovering != null) result.recovering.addAll(recovering);
    if (fallback != null) result.fallback = fallback;
    if (firstLiftRecovering != null)
      result.firstLiftRecovering = firstLiftRecovering;
    if (rule != null) result.rule = rule;
    if (daysUntil != null) result.daysUntil = daysUntil;
    if (score != null) result.score = score;
    if (dueAtMs != null) result.dueAtMs = dueAtMs;
    return result;
  }

  SuggestionReason._();

  factory SuggestionReason.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SuggestionReason.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SuggestionReason',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<SuggestionMuscle>(1, _omitFieldNames ? '' : 'behind',
        subBuilder: SuggestionMuscle.create)
    ..pPM<RecoveringMuscle>(2, _omitFieldNames ? '' : 'recovering',
        subBuilder: RecoveringMuscle.create)
    ..aOB(3, _omitFieldNames ? '' : 'fallback')
    ..aOM<RecoveringMuscle>(5, _omitFieldNames ? '' : 'firstLiftRecovering',
        subBuilder: RecoveringMuscle.create)
    ..aE<NextRule>(6, _omitFieldNames ? '' : 'rule',
        enumValues: NextRule.values)
    ..aI(7, _omitFieldNames ? '' : 'daysUntil')
    ..aD(8, _omitFieldNames ? '' : 'score', fieldType: $pb.PbFieldType.OF)
    ..aInt64(9, _omitFieldNames ? '' : 'dueAtMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SuggestionReason clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SuggestionReason copyWith(void Function(SuggestionReason) updates) =>
      super.copyWith((message) => updates(message as SuggestionReason))
          as SuggestionReason;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SuggestionReason create() => SuggestionReason._();
  @$core.override
  SuggestionReason createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SuggestionReason getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SuggestionReason>(create);
  static SuggestionReason? _defaultInstance;

  /// The suggested template's primary muscles that are recovered and below
  /// the weekly band: what it scored on, most behind first.
  @$pb.TagNumber(1)
  $pb.PbList<SuggestionMuscle> get behind => $_getList(0);

  /// Muscles the rotation trains that are below the band but still
  /// recovering, so they scored nothing: most behind first.
  @$pb.TagNumber(2)
  $pb.PbList<RecoveringMuscle> get recovering => $_getList(1);

  /// Nothing in rotation was both recovered and behind: the suggestion is
  /// the rotation template started least recently.
  @$pb.TagNumber(3)
  $core.bool get fallback => $_getBF(2);
  @$pb.TagNumber(3)
  set fallback($core.bool value) => $_setBool(2, value);
  @$pb.TagNumber(3)
  $core.bool hasFallback() => $_has(2);
  @$pb.TagNumber(3)
  void clearFallback() => $_clearField(3);

  /// Every rotation template's first lift trains a muscle still
  /// recovering: the suggestion is the one whose first lift's muscle
  /// recovers soonest, and this is that muscle.
  @$pb.TagNumber(5)
  RecoveringMuscle get firstLiftRecovering => $_getN(3);
  @$pb.TagNumber(5)
  set firstLiftRecovering(RecoveringMuscle value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasFirstLiftRecovering() => $_has(3);
  @$pb.TagNumber(5)
  void clearFirstLiftRecovering() => $_clearField(5);
  @$pb.TagNumber(5)
  RecoveringMuscle ensureFirstLiftRecovering() => $_ensure(3);

  /// How the program picks (its `next`): by volume (the fields above), in
  /// the rotation's order, or by the day of the week.
  @$pb.TagNumber(6)
  NextRule get rule => $_getN(4);
  @$pb.TagNumber(6)
  set rule(NextRule value) => $_setField(6, value);
  @$pb.TagNumber(6)
  $core.bool hasRule() => $_has(4);
  @$pb.TagNumber(6)
  void clearRule() => $_clearField(6);

  /// By the day: days from today to the day it's for (0 = today).
  @$pb.TagNumber(7)
  $core.int get daysUntil => $_getIZ(5);
  @$pb.TagNumber(7)
  set daysUntil($core.int value) => $_setSignedInt32(5, value);
  @$pb.TagNumber(7)
  $core.bool hasDaysUntil() => $_has(5);
  @$pb.TagNumber(7)
  void clearDaysUntil() => $_clearField(7);

  /// By volume: the sets of the behind muscles' gaps the workout closes,
  /// what it was picked on.
  @$pb.TagNumber(8)
  $core.double get score => $_getN(6);
  @$pb.TagNumber(8)
  set score($core.double value) => $_setFloat(6, value);
  @$pb.TagNumber(8)
  $core.bool hasScore() => $_has(6);
  @$pb.TagNumber(8)
  void clearScore() => $_clearField(8);

  /// When it's due (unix ms): by the day, the start of its day; in order,
  /// `rest_hours` after the last workout started; by volume, when its
  /// first lift's muscle has recovered and no sooner than that. 0 when
  /// nothing has been done yet: due now.
  @$pb.TagNumber(9)
  $fixnum.Int64 get dueAtMs => $_getI64(7);
  @$pb.TagNumber(9)
  set dueAtMs($fixnum.Int64 value) => $_setInt64(7, value);
  @$pb.TagNumber(9)
  $core.bool hasDueAtMs() => $_has(7);
  @$pb.TagNumber(9)
  void clearDueAtMs() => $_clearField(9);
}

class SuggestionMuscle extends $pb.GeneratedMessage {
  factory SuggestionMuscle({
    $core.double? sets7d,
    $core.int? target,
    $core.String? key,
    $core.double? completion,
  }) {
    final result = create();
    if (sets7d != null) result.sets7d = sets7d;
    if (target != null) result.target = target;
    if (key != null) result.key = key;
    if (completion != null) result.completion = completion;
    return result;
  }

  SuggestionMuscle._();

  factory SuggestionMuscle.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SuggestionMuscle.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SuggestionMuscle',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aD(2, _omitFieldNames ? '' : 'sets7d',
        protoName: 'sets_7d', fieldType: $pb.PbFieldType.OF)
    ..aI(3, _omitFieldNames ? '' : 'target')
    ..aOS(4, _omitFieldNames ? '' : 'key')
    ..aD(5, _omitFieldNames ? '' : 'completion', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SuggestionMuscle clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SuggestionMuscle copyWith(void Function(SuggestionMuscle) updates) =>
      super.copyWith((message) => updates(message as SuggestionMuscle))
          as SuggestionMuscle;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SuggestionMuscle create() => SuggestionMuscle._();
  @$core.override
  SuggestionMuscle createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SuggestionMuscle getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SuggestionMuscle>(create);
  static SuggestionMuscle? _defaultInstance;

  @$pb.TagNumber(2)
  $core.double get sets7d => $_getN(0);
  @$pb.TagNumber(2)
  set sets7d($core.double value) => $_setFloat(0, value);
  @$pb.TagNumber(2)
  $core.bool hasSets7d() => $_has(0);
  @$pb.TagNumber(2)
  void clearSets7d() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get target => $_getIZ(1);
  @$pb.TagNumber(3)
  set target($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(3)
  $core.bool hasTarget() => $_has(1);
  @$pb.TagNumber(3)
  void clearTarget() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.String get key => $_getSZ(2);
  @$pb.TagNumber(4)
  set key($core.String value) => $_setString(2, value);
  @$pb.TagNumber(4)
  $core.bool hasKey() => $_has(2);
  @$pb.TagNumber(4)
  void clearKey() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.double get completion => $_getN(3);
  @$pb.TagNumber(5)
  set completion($core.double value) => $_setFloat(3, value);
  @$pb.TagNumber(5)
  $core.bool hasCompletion() => $_has(3);
  @$pb.TagNumber(5)
  void clearCompletion() => $_clearField(5);
}

class RecoveringMuscle extends $pb.GeneratedMessage {
  factory RecoveringMuscle({
    $core.int? hoursRemaining,
    $core.String? key,
    $core.String? muscle,
  }) {
    final result = create();
    if (hoursRemaining != null) result.hoursRemaining = hoursRemaining;
    if (key != null) result.key = key;
    if (muscle != null) result.muscle = muscle;
    return result;
  }

  RecoveringMuscle._();

  factory RecoveringMuscle.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RecoveringMuscle.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RecoveringMuscle',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aI(2, _omitFieldNames ? '' : 'hoursRemaining')
    ..aOS(3, _omitFieldNames ? '' : 'key')
    ..aOS(4, _omitFieldNames ? '' : 'muscle')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecoveringMuscle clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecoveringMuscle copyWith(void Function(RecoveringMuscle) updates) =>
      super.copyWith((message) => updates(message as RecoveringMuscle))
          as RecoveringMuscle;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RecoveringMuscle create() => RecoveringMuscle._();
  @$core.override
  RecoveringMuscle createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RecoveringMuscle getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RecoveringMuscle>(create);
  static RecoveringMuscle? _defaultInstance;

  @$pb.TagNumber(2)
  $core.int get hoursRemaining => $_getIZ(0);
  @$pb.TagNumber(2)
  set hoursRemaining($core.int value) => $_setSignedInt32(0, value);
  @$pb.TagNumber(2)
  $core.bool hasHoursRemaining() => $_has(0);
  @$pb.TagNumber(2)
  void clearHoursRemaining() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get key => $_getSZ(1);
  @$pb.TagNumber(3)
  set key($core.String value) => $_setString(1, value);
  @$pb.TagNumber(3)
  $core.bool hasKey() => $_has(1);
  @$pb.TagNumber(3)
  void clearKey() => $_clearField(3);

  /// The small muscle itself; "" for a programme that counts by groups.
  @$pb.TagNumber(4)
  $core.String get muscle => $_getSZ(2);
  @$pb.TagNumber(4)
  set muscle($core.String value) => $_setString(2, value);
  @$pb.TagNumber(4)
  $core.bool hasMuscle() => $_has(2);
  @$pb.TagNumber(4)
  void clearMuscle() => $_clearField(4);
}

/// One pass through the rotation, each template once with three working
/// sets a lift, counted the way Home counts the week (primary 1.0,
/// secondary 0.5).
class RotationCheck extends $pb.GeneratedMessage {
  factory RotationCheck({
    $core.Iterable<MuscleVolume>? volume,
    $core.Iterable<RotationWarning>? warnings,
    $core.Iterable<RotationAddition>? additions,
  }) {
    final result = create();
    if (volume != null) result.volume.addAll(volume);
    if (warnings != null) result.warnings.addAll(warnings);
    if (additions != null) result.additions.addAll(additions);
    return result;
  }

  RotationCheck._();

  factory RotationCheck.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RotationCheck.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RotationCheck',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<MuscleVolume>(1, _omitFieldNames ? '' : 'volume',
        subBuilder: MuscleVolume.create)
    ..pPM<RotationWarning>(2, _omitFieldNames ? '' : 'warnings',
        subBuilder: RotationWarning.create)
    ..pPM<RotationAddition>(3, _omitFieldNames ? '' : 'additions',
        subBuilder: RotationAddition.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RotationCheck clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RotationCheck copyWith(void Function(RotationCheck) updates) =>
      super.copyWith((message) => updates(message as RotationCheck))
          as RotationCheck;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RotationCheck create() => RotationCheck._();
  @$core.override
  RotationCheck createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RotationCheck getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RotationCheck>(create);
  static RotationCheck? _defaultInstance;

  /// One entry per muscle; completed_sets_7d holds the pass's sets.
  @$pb.TagNumber(1)
  $pb.PbList<MuscleVolume> get volume => $_getList(0);

  /// Empty when nothing is wrong.
  @$pb.TagNumber(2)
  $pb.PbList<RotationWarning> get warnings => $_getList(1);

  /// Each reserve (a template out of rotation) and each library entry the
  /// user does not have whose lifts train first a muscle the pass trains
  /// none of; the rest are not listed.
  @$pb.TagNumber(3)
  $pb.PbList<RotationAddition> get additions => $_getList(2);
}

/// What one workout would add to the rotation.
class RotationAddition extends $pb.GeneratedMessage {
  factory RotationAddition({
    $core.String? templateId,
    $core.String? libraryId,
    $core.Iterable<$core.String>? muscleKeys,
  }) {
    final result = create();
    if (templateId != null) result.templateId = templateId;
    if (libraryId != null) result.libraryId = libraryId;
    if (muscleKeys != null) result.muscleKeys.addAll(muscleKeys);
    return result;
  }

  RotationAddition._();

  factory RotationAddition.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RotationAddition.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RotationAddition',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'templateId')
    ..aOS(2, _omitFieldNames ? '' : 'libraryId')
    ..pPS(4, _omitFieldNames ? '' : 'muscleKeys')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RotationAddition clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RotationAddition copyWith(void Function(RotationAddition) updates) =>
      super.copyWith((message) => updates(message as RotationAddition))
          as RotationAddition;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RotationAddition create() => RotationAddition._();
  @$core.override
  RotationAddition createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RotationAddition getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RotationAddition>(create);
  static RotationAddition? _defaultInstance;

  /// One of the two: the user's template, or the library entry.
  @$pb.TagNumber(1)
  $core.String get templateId => $_getSZ(0);
  @$pb.TagNumber(1)
  set templateId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasTemplateId() => $_has(0);
  @$pb.TagNumber(1)
  void clearTemplateId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get libraryId => $_getSZ(1);
  @$pb.TagNumber(2)
  set libraryId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasLibraryId() => $_has(1);
  @$pb.TagNumber(2)
  void clearLibraryId() => $_clearField(2);

  /// The muscles, in Home's order, by key.
  @$pb.TagNumber(4)
  $pb.PbList<$core.String> get muscleKeys => $_getList(2);
}

class RotationWarning extends $pb.GeneratedMessage {
  factory RotationWarning({
    RotationWarningKind? kind,
    $core.Iterable<$core.String>? templateIds,
    $core.int? shared,
    $core.int? of,
    $core.Iterable<$core.String>? muscleKeys,
  }) {
    final result = create();
    if (kind != null) result.kind = kind;
    if (templateIds != null) result.templateIds.addAll(templateIds);
    if (shared != null) result.shared = shared;
    if (of != null) result.of = of;
    if (muscleKeys != null) result.muscleKeys.addAll(muscleKeys);
    return result;
  }

  RotationWarning._();

  factory RotationWarning.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RotationWarning.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RotationWarning',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aE<RotationWarningKind>(1, _omitFieldNames ? '' : 'kind',
        enumValues: RotationWarningKind.values)
    ..pPS(3, _omitFieldNames ? '' : 'templateIds')
    ..aI(4, _omitFieldNames ? '' : 'shared')
    ..aI(5, _omitFieldNames ? '' : 'of')
    ..pPS(6, _omitFieldNames ? '' : 'muscleKeys')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RotationWarning clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RotationWarning copyWith(void Function(RotationWarning) updates) =>
      super.copyWith((message) => updates(message as RotationWarning))
          as RotationWarning;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RotationWarning create() => RotationWarning._();
  @$core.override
  RotationWarning createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RotationWarning getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RotationWarning>(create);
  static RotationWarning? _defaultInstance;

  @$pb.TagNumber(1)
  RotationWarningKind get kind => $_getN(0);
  @$pb.TagNumber(1)
  set kind(RotationWarningKind value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasKind() => $_has(0);
  @$pb.TagNumber(1)
  void clearKind() => $_clearField(1);

  /// OVERLAP: the two templates.
  @$pb.TagNumber(3)
  $pb.PbList<$core.String> get templateIds => $_getList(1);

  /// OVERLAP: lifts the two share, and the smaller template's count.
  @$pb.TagNumber(4)
  $core.int get shared => $_getIZ(2);
  @$pb.TagNumber(4)
  set shared($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(4)
  $core.bool hasShared() => $_has(2);
  @$pb.TagNumber(4)
  void clearShared() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get of => $_getIZ(3);
  @$pb.TagNumber(5)
  set of($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(5)
  $core.bool hasOf() => $_has(3);
  @$pb.TagNumber(5)
  void clearOf() => $_clearField(5);

  /// GAP: every muscle nothing trains, by key.
  @$pb.TagNumber(6)
  $pb.PbList<$core.String> get muscleKeys => $_getList(4);
}

class TemplatePlan extends $pb.GeneratedMessage {
  factory TemplatePlan({
    $core.String? templateId,
    $core.Iterable<ExercisePlan>? plans,
    $core.int? estimatedSeconds,
  }) {
    final result = create();
    if (templateId != null) result.templateId = templateId;
    if (plans != null) result.plans.addAll(plans);
    if (estimatedSeconds != null) result.estimatedSeconds = estimatedSeconds;
    return result;
  }

  TemplatePlan._();

  factory TemplatePlan.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory TemplatePlan.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'TemplatePlan',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'templateId')
    ..pPM<ExercisePlan>(2, _omitFieldNames ? '' : 'plans',
        subBuilder: ExercisePlan.create)
    ..aI(3, _omitFieldNames ? '' : 'estimatedSeconds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TemplatePlan clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TemplatePlan copyWith(void Function(TemplatePlan) updates) =>
      super.copyWith((message) => updates(message as TemplatePlan))
          as TemplatePlan;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static TemplatePlan create() => TemplatePlan._();
  @$core.override
  TemplatePlan createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static TemplatePlan getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<TemplatePlan>(create);
  static TemplatePlan? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get templateId => $_getSZ(0);
  @$pb.TagNumber(1)
  set templateId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasTemplateId() => $_has(0);
  @$pb.TagNumber(1)
  void clearTemplateId() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<ExercisePlan> get plans => $_getList(1);

  /// The workout's estimated length.
  @$pb.TagNumber(3)
  $core.int get estimatedSeconds => $_getIZ(2);
  @$pb.TagNumber(3)
  set estimatedSeconds($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasEstimatedSeconds() => $_has(2);
  @$pb.TagNumber(3)
  void clearEstimatedSeconds() => $_clearField(3);
}

/// A list of lifts planned at now as one workout, as starting
/// a template of them would plan it: the template editor's rows, saved or
/// not.
class GetTemplatePlanRequest extends $pb.GeneratedMessage {
  factory GetTemplatePlanRequest({
    $core.Iterable<$core.String>? exercises,
    $core.String? templateId,
  }) {
    final result = create();
    if (exercises != null) result.exercises.addAll(exercises);
    if (templateId != null) result.templateId = templateId;
    return result;
  }

  GetTemplatePlanRequest._();

  factory GetTemplatePlanRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetTemplatePlanRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetTemplatePlanRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPS(3, _omitFieldNames ? '' : 'exercises')
    ..aOS(4, _omitFieldNames ? '' : 'templateId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetTemplatePlanRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetTemplatePlanRequest copyWith(
          void Function(GetTemplatePlanRequest) updates) =>
      super.copyWith((message) => updates(message as GetTemplatePlanRequest))
          as GetTemplatePlanRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetTemplatePlanRequest create() => GetTemplatePlanRequest._();
  @$core.override
  GetTemplatePlanRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetTemplatePlanRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetTemplatePlanRequest>(create);
  static GetTemplatePlanRequest? _defaultInstance;

  @$pb.TagNumber(3)
  $pb.PbList<$core.String> get exercises => $_getList(0);

  /// The template being edited ("" for a new one): how it does its lifts.
  @$pb.TagNumber(4)
  $core.String get templateId => $_getSZ(1);
  @$pb.TagNumber(4)
  set templateId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(4)
  $core.bool hasTemplateId() => $_has(1);
  @$pb.TagNumber(4)
  void clearTemplateId() => $_clearField(4);
}

class GetTemplatePlanResponse extends $pb.GeneratedMessage {
  factory GetTemplatePlanResponse({
    TemplatePlan? plan,
  }) {
    final result = create();
    if (plan != null) result.plan = plan;
    return result;
  }

  GetTemplatePlanResponse._();

  factory GetTemplatePlanResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetTemplatePlanResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetTemplatePlanResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<TemplatePlan>(1, _omitFieldNames ? '' : 'plan',
        subBuilder: TemplatePlan.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetTemplatePlanResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetTemplatePlanResponse copyWith(
          void Function(GetTemplatePlanResponse) updates) =>
      super.copyWith((message) => updates(message as GetTemplatePlanResponse))
          as GetTemplatePlanResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetTemplatePlanResponse create() => GetTemplatePlanResponse._();
  @$core.override
  GetTemplatePlanResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetTemplatePlanResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetTemplatePlanResponse>(create);
  static GetTemplatePlanResponse? _defaultInstance;

  /// template_id empty.
  @$pb.TagNumber(1)
  TemplatePlan get plan => $_getN(0);
  @$pb.TagNumber(1)
  set plan(TemplatePlan value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasPlan() => $_has(0);
  @$pb.TagNumber(1)
  void clearPlan() => $_clearField(1);
  @$pb.TagNumber(1)
  TemplatePlan ensurePlan() => $_ensure(0);
}

/// Create when id is empty; update when it exists.
class SaveTemplateRequest extends $pb.GeneratedMessage {
  factory SaveTemplateRequest({
    WorkoutTemplate? template,
  }) {
    final result = create();
    if (template != null) result.template = template;
    return result;
  }

  SaveTemplateRequest._();

  factory SaveTemplateRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SaveTemplateRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SaveTemplateRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<WorkoutTemplate>(1, _omitFieldNames ? '' : 'template',
        subBuilder: WorkoutTemplate.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SaveTemplateRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SaveTemplateRequest copyWith(void Function(SaveTemplateRequest) updates) =>
      super.copyWith((message) => updates(message as SaveTemplateRequest))
          as SaveTemplateRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SaveTemplateRequest create() => SaveTemplateRequest._();
  @$core.override
  SaveTemplateRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SaveTemplateRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SaveTemplateRequest>(create);
  static SaveTemplateRequest? _defaultInstance;

  @$pb.TagNumber(1)
  WorkoutTemplate get template => $_getN(0);
  @$pb.TagNumber(1)
  set template(WorkoutTemplate value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasTemplate() => $_has(0);
  @$pb.TagNumber(1)
  void clearTemplate() => $_clearField(1);
  @$pb.TagNumber(1)
  WorkoutTemplate ensureTemplate() => $_ensure(0);
}

class SaveTemplateResponse extends $pb.GeneratedMessage {
  factory SaveTemplateResponse({
    WorkoutTemplate? template,
  }) {
    final result = create();
    if (template != null) result.template = template;
    return result;
  }

  SaveTemplateResponse._();

  factory SaveTemplateResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SaveTemplateResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SaveTemplateResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<WorkoutTemplate>(1, _omitFieldNames ? '' : 'template',
        subBuilder: WorkoutTemplate.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SaveTemplateResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SaveTemplateResponse copyWith(void Function(SaveTemplateResponse) updates) =>
      super.copyWith((message) => updates(message as SaveTemplateResponse))
          as SaveTemplateResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SaveTemplateResponse create() => SaveTemplateResponse._();
  @$core.override
  SaveTemplateResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SaveTemplateResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SaveTemplateResponse>(create);
  static SaveTemplateResponse? _defaultInstance;

  @$pb.TagNumber(1)
  WorkoutTemplate get template => $_getN(0);
  @$pb.TagNumber(1)
  set template(WorkoutTemplate value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasTemplate() => $_has(0);
  @$pb.TagNumber(1)
  void clearTemplate() => $_clearField(1);
  @$pb.TagNumber(1)
  WorkoutTemplate ensureTemplate() => $_ensure(0);
}

class DeleteTemplateRequest extends $pb.GeneratedMessage {
  factory DeleteTemplateRequest({
    $core.String? templateId,
  }) {
    final result = create();
    if (templateId != null) result.templateId = templateId;
    return result;
  }

  DeleteTemplateRequest._();

  factory DeleteTemplateRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory DeleteTemplateRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'DeleteTemplateRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'templateId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  DeleteTemplateRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  DeleteTemplateRequest copyWith(
          void Function(DeleteTemplateRequest) updates) =>
      super.copyWith((message) => updates(message as DeleteTemplateRequest))
          as DeleteTemplateRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static DeleteTemplateRequest create() => DeleteTemplateRequest._();
  @$core.override
  DeleteTemplateRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static DeleteTemplateRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<DeleteTemplateRequest>(create);
  static DeleteTemplateRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get templateId => $_getSZ(0);
  @$pb.TagNumber(1)
  set templateId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasTemplateId() => $_has(0);
  @$pb.TagNumber(1)
  void clearTemplateId() => $_clearField(1);
}

class DeleteTemplateResponse extends $pb.GeneratedMessage {
  factory DeleteTemplateResponse() => create();

  DeleteTemplateResponse._();

  factory DeleteTemplateResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory DeleteTemplateResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'DeleteTemplateResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  DeleteTemplateResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  DeleteTemplateResponse copyWith(
          void Function(DeleteTemplateResponse) updates) =>
      super.copyWith((message) => updates(message as DeleteTemplateResponse))
          as DeleteTemplateResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static DeleteTemplateResponse create() => DeleteTemplateResponse._();
  @$core.override
  DeleteTemplateResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static DeleteTemplateResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<DeleteTemplateResponse>(create);
  static DeleteTemplateResponse? _defaultInstance;
}

/// The user's order of their templates. With rotation_count, the list is
/// also split there: the first rotation_count are in rotation, the rest
/// reserves (the Manage sheet's drag between the rotation and the
/// reserves). Without it, only the order changes.
class ReorderTemplatesRequest extends $pb.GeneratedMessage {
  factory ReorderTemplatesRequest({
    $core.Iterable<$core.String>? templateIds,
    $core.int? rotationCount,
  }) {
    final result = create();
    if (templateIds != null) result.templateIds.addAll(templateIds);
    if (rotationCount != null) result.rotationCount = rotationCount;
    return result;
  }

  ReorderTemplatesRequest._();

  factory ReorderTemplatesRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ReorderTemplatesRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ReorderTemplatesRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPS(1, _omitFieldNames ? '' : 'templateIds')
    ..aI(2, _omitFieldNames ? '' : 'rotationCount')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ReorderTemplatesRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ReorderTemplatesRequest copyWith(
          void Function(ReorderTemplatesRequest) updates) =>
      super.copyWith((message) => updates(message as ReorderTemplatesRequest))
          as ReorderTemplatesRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ReorderTemplatesRequest create() => ReorderTemplatesRequest._();
  @$core.override
  ReorderTemplatesRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ReorderTemplatesRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ReorderTemplatesRequest>(create);
  static ReorderTemplatesRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<$core.String> get templateIds => $_getList(0);

  @$pb.TagNumber(2)
  $core.int get rotationCount => $_getIZ(1);
  @$pb.TagNumber(2)
  set rotationCount($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasRotationCount() => $_has(1);
  @$pb.TagNumber(2)
  void clearRotationCount() => $_clearField(2);
}

class ReorderTemplatesResponse extends $pb.GeneratedMessage {
  factory ReorderTemplatesResponse() => create();

  ReorderTemplatesResponse._();

  factory ReorderTemplatesResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ReorderTemplatesResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ReorderTemplatesResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ReorderTemplatesResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ReorderTemplatesResponse copyWith(
          void Function(ReorderTemplatesResponse) updates) =>
      super.copyWith((message) => updates(message as ReorderTemplatesResponse))
          as ReorderTemplatesResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ReorderTemplatesResponse create() => ReorderTemplatesResponse._();
  @$core.override
  ReorderTemplatesResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ReorderTemplatesResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ReorderTemplatesResponse>(create);
  static ReorderTemplatesResponse? _defaultInstance;
}

/// The weight and reps (and optionally sets) the user sets by hand for one
/// lift (the sheet in the template editor). It is converted to the max that
/// prescribes it and is a new starting point: the plan carries on from it.
/// Reps of 0 removes it.
class SetOverrideRequest extends $pb.GeneratedMessage {
  factory SetOverrideRequest({
    $core.double? weight,
    $core.int? reps,
    $core.int? sets,
    $core.String? exercise,
  }) {
    final result = create();
    if (weight != null) result.weight = weight;
    if (reps != null) result.reps = reps;
    if (sets != null) result.sets = sets;
    if (exercise != null) result.exercise = exercise;
    return result;
  }

  SetOverrideRequest._();

  factory SetOverrideRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SetOverrideRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SetOverrideRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aD(2, _omitFieldNames ? '' : 'weight', fieldType: $pb.PbFieldType.OF)
    ..aI(3, _omitFieldNames ? '' : 'reps')
    ..aI(4, _omitFieldNames ? '' : 'sets')
    ..aOS(5, _omitFieldNames ? '' : 'exercise')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetOverrideRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetOverrideRequest copyWith(void Function(SetOverrideRequest) updates) =>
      super.copyWith((message) => updates(message as SetOverrideRequest))
          as SetOverrideRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SetOverrideRequest create() => SetOverrideRequest._();
  @$core.override
  SetOverrideRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SetOverrideRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SetOverrideRequest>(create);
  static SetOverrideRequest? _defaultInstance;

  @$pb.TagNumber(2)
  $core.double get weight => $_getN(0);
  @$pb.TagNumber(2)
  set weight($core.double value) => $_setFloat(0, value);
  @$pb.TagNumber(2)
  $core.bool hasWeight() => $_has(0);
  @$pb.TagNumber(2)
  void clearWeight() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get reps => $_getIZ(1);
  @$pb.TagNumber(3)
  set reps($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(3)
  $core.bool hasReps() => $_has(1);
  @$pb.TagNumber(3)
  void clearReps() => $_clearField(3);

  /// None: the lift's settings'.
  @$pb.TagNumber(4)
  $core.int get sets => $_getIZ(2);
  @$pb.TagNumber(4)
  set sets($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(4)
  $core.bool hasSets() => $_has(2);
  @$pb.TagNumber(4)
  void clearSets() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.String get exercise => $_getSZ(3);
  @$pb.TagNumber(5)
  set exercise($core.String value) => $_setString(3, value);
  @$pb.TagNumber(5)
  $core.bool hasExercise() => $_has(3);
  @$pb.TagNumber(5)
  void clearExercise() => $_clearField(5);
}

class SetOverrideResponse extends $pb.GeneratedMessage {
  factory SetOverrideResponse({
    ExercisePlan? plan,
  }) {
    final result = create();
    if (plan != null) result.plan = plan;
    return result;
  }

  SetOverrideResponse._();

  factory SetOverrideResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SetOverrideResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SetOverrideResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<ExercisePlan>(1, _omitFieldNames ? '' : 'plan',
        subBuilder: ExercisePlan.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetOverrideResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetOverrideResponse copyWith(void Function(SetOverrideResponse) updates) =>
      super.copyWith((message) => updates(message as SetOverrideResponse))
          as SetOverrideResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SetOverrideResponse create() => SetOverrideResponse._();
  @$core.override
  SetOverrideResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SetOverrideResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SetOverrideResponse>(create);
  static SetOverrideResponse? _defaultInstance;

  @$pb.TagNumber(1)
  ExercisePlan get plan => $_getN(0);
  @$pb.TagNumber(1)
  set plan(ExercisePlan value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasPlan() => $_has(0);
  @$pb.TagNumber(1)
  void clearPlan() => $_clearField(1);
  @$pb.TagNumber(1)
  ExercisePlan ensurePlan() => $_ensure(0);
}

/// Finishes setup: saves the unit and copies the chosen library templates.
/// Only the unit changes when templates already exist. A lift never done
/// starts from the program's typical weight for the person's body figure.
class CompleteOnboardingRequest extends $pb.GeneratedMessage {
  factory CompleteOnboardingRequest({
    $1.WeightUnit? unit,
    $core.Iterable<$core.String>? libraryIds,
  }) {
    final result = create();
    if (unit != null) result.unit = unit;
    if (libraryIds != null) result.libraryIds.addAll(libraryIds);
    return result;
  }

  CompleteOnboardingRequest._();

  factory CompleteOnboardingRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory CompleteOnboardingRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'CompleteOnboardingRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aE<$1.WeightUnit>(3, _omitFieldNames ? '' : 'unit',
        enumValues: $1.WeightUnit.values)
    ..pPS(5, _omitFieldNames ? '' : 'libraryIds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  CompleteOnboardingRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  CompleteOnboardingRequest copyWith(
          void Function(CompleteOnboardingRequest) updates) =>
      super.copyWith((message) => updates(message as CompleteOnboardingRequest))
          as CompleteOnboardingRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static CompleteOnboardingRequest create() => CompleteOnboardingRequest._();
  @$core.override
  CompleteOnboardingRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static CompleteOnboardingRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<CompleteOnboardingRequest>(create);
  static CompleteOnboardingRequest? _defaultInstance;

  @$pb.TagNumber(3)
  $1.WeightUnit get unit => $_getN(0);
  @$pb.TagNumber(3)
  set unit($1.WeightUnit value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasUnit() => $_has(0);
  @$pb.TagNumber(3)
  void clearUnit() => $_clearField(3);

  /// The library entries to copy in. Empty means the library's defaults.
  @$pb.TagNumber(5)
  $pb.PbList<$core.String> get libraryIds => $_getList(1);
}

class ExerciseWeight extends $pb.GeneratedMessage {
  factory ExerciseWeight({
    $core.double? weightLb,
    $core.String? exercise,
  }) {
    final result = create();
    if (weightLb != null) result.weightLb = weightLb;
    if (exercise != null) result.exercise = exercise;
    return result;
  }

  ExerciseWeight._();

  factory ExerciseWeight.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ExerciseWeight.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ExerciseWeight',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aD(2, _omitFieldNames ? '' : 'weightLb', fieldType: $pb.PbFieldType.OF)
    ..aOS(3, _omitFieldNames ? '' : 'exercise')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseWeight clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseWeight copyWith(void Function(ExerciseWeight) updates) =>
      super.copyWith((message) => updates(message as ExerciseWeight))
          as ExerciseWeight;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ExerciseWeight create() => ExerciseWeight._();
  @$core.override
  ExerciseWeight createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ExerciseWeight getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ExerciseWeight>(create);
  static ExerciseWeight? _defaultInstance;

  @$pb.TagNumber(2)
  $core.double get weightLb => $_getN(0);
  @$pb.TagNumber(2)
  set weightLb($core.double value) => $_setFloat(0, value);
  @$pb.TagNumber(2)
  $core.bool hasWeightLb() => $_has(0);
  @$pb.TagNumber(2)
  void clearWeightLb() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get exercise => $_getSZ(1);
  @$pb.TagNumber(3)
  set exercise($core.String value) => $_setString(1, value);
  @$pb.TagNumber(3)
  $core.bool hasExercise() => $_has(1);
  @$pb.TagNumber(3)
  void clearExercise() => $_clearField(3);
}

class CompleteOnboardingResponse extends $pb.GeneratedMessage {
  factory CompleteOnboardingResponse() => create();

  CompleteOnboardingResponse._();

  factory CompleteOnboardingResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory CompleteOnboardingResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'CompleteOnboardingResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  CompleteOnboardingResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  CompleteOnboardingResponse copyWith(
          void Function(CompleteOnboardingResponse) updates) =>
      super.copyWith(
              (message) => updates(message as CompleteOnboardingResponse))
          as CompleteOnboardingResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static CompleteOnboardingResponse create() => CompleteOnboardingResponse._();
  @$core.override
  CompleteOnboardingResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static CompleteOnboardingResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<CompleteOnboardingResponse>(create);
  static CompleteOnboardingResponse? _defaultInstance;
}

class GetActiveWorkoutRequest extends $pb.GeneratedMessage {
  factory GetActiveWorkoutRequest() => create();

  GetActiveWorkoutRequest._();

  factory GetActiveWorkoutRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetActiveWorkoutRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetActiveWorkoutRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetActiveWorkoutRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetActiveWorkoutRequest copyWith(
          void Function(GetActiveWorkoutRequest) updates) =>
      super.copyWith((message) => updates(message as GetActiveWorkoutRequest))
          as GetActiveWorkoutRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetActiveWorkoutRequest create() => GetActiveWorkoutRequest._();
  @$core.override
  GetActiveWorkoutRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetActiveWorkoutRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetActiveWorkoutRequest>(create);
  static GetActiveWorkoutRequest? _defaultInstance;
}

class GetActiveWorkoutResponse extends $pb.GeneratedMessage {
  factory GetActiveWorkoutResponse({
    Workout? workout,
  }) {
    final result = create();
    if (workout != null) result.workout = workout;
    return result;
  }

  GetActiveWorkoutResponse._();

  factory GetActiveWorkoutResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetActiveWorkoutResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetActiveWorkoutResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<Workout>(1, _omitFieldNames ? '' : 'workout',
        subBuilder: Workout.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetActiveWorkoutResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetActiveWorkoutResponse copyWith(
          void Function(GetActiveWorkoutResponse) updates) =>
      super.copyWith((message) => updates(message as GetActiveWorkoutResponse))
          as GetActiveWorkoutResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetActiveWorkoutResponse create() => GetActiveWorkoutResponse._();
  @$core.override
  GetActiveWorkoutResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetActiveWorkoutResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetActiveWorkoutResponse>(create);
  static GetActiveWorkoutResponse? _defaultInstance;

  @$pb.TagNumber(1)
  Workout get workout => $_getN(0);
  @$pb.TagNumber(1)
  set workout(Workout value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkout() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkout() => $_clearField(1);
  @$pb.TagNumber(1)
  Workout ensureWorkout() => $_ensure(0);
}

class WorkoutHeartRatePoint extends $pb.GeneratedMessage {
  factory WorkoutHeartRatePoint({
    $fixnum.Int64? sampledAtMs,
    $core.double? bpm,
  }) {
    final result = create();
    if (sampledAtMs != null) result.sampledAtMs = sampledAtMs;
    if (bpm != null) result.bpm = bpm;
    return result;
  }

  WorkoutHeartRatePoint._();

  factory WorkoutHeartRatePoint.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WorkoutHeartRatePoint.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WorkoutHeartRatePoint',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aInt64(1, _omitFieldNames ? '' : 'sampledAtMs')
    ..aD(2, _omitFieldNames ? '' : 'bpm', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutHeartRatePoint clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutHeartRatePoint copyWith(
          void Function(WorkoutHeartRatePoint) updates) =>
      super.copyWith((message) => updates(message as WorkoutHeartRatePoint))
          as WorkoutHeartRatePoint;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WorkoutHeartRatePoint create() => WorkoutHeartRatePoint._();
  @$core.override
  WorkoutHeartRatePoint createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WorkoutHeartRatePoint getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WorkoutHeartRatePoint>(create);
  static WorkoutHeartRatePoint? _defaultInstance;

  @$pb.TagNumber(1)
  $fixnum.Int64 get sampledAtMs => $_getI64(0);
  @$pb.TagNumber(1)
  set sampledAtMs($fixnum.Int64 value) => $_setInt64(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSampledAtMs() => $_has(0);
  @$pb.TagNumber(1)
  void clearSampledAtMs() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.double get bpm => $_getN(1);
  @$pb.TagNumber(2)
  set bpm($core.double value) => $_setFloat(1, value);
  @$pb.TagNumber(2)
  $core.bool hasBpm() => $_has(1);
  @$pb.TagNumber(2)
  void clearBpm() => $_clearField(2);
}

class AppendWorkoutHeartRateRequest extends $pb.GeneratedMessage {
  factory AppendWorkoutHeartRateRequest({
    $core.String? workoutId,
    $core.Iterable<WorkoutHeartRatePoint>? samples,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (samples != null) result.samples.addAll(samples);
    return result;
  }

  AppendWorkoutHeartRateRequest._();

  factory AppendWorkoutHeartRateRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory AppendWorkoutHeartRateRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'AppendWorkoutHeartRateRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..pPM<WorkoutHeartRatePoint>(2, _omitFieldNames ? '' : 'samples',
        subBuilder: WorkoutHeartRatePoint.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AppendWorkoutHeartRateRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AppendWorkoutHeartRateRequest copyWith(
          void Function(AppendWorkoutHeartRateRequest) updates) =>
      super.copyWith(
              (message) => updates(message as AppendWorkoutHeartRateRequest))
          as AppendWorkoutHeartRateRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static AppendWorkoutHeartRateRequest create() =>
      AppendWorkoutHeartRateRequest._();
  @$core.override
  AppendWorkoutHeartRateRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static AppendWorkoutHeartRateRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<AppendWorkoutHeartRateRequest>(create);
  static AppendWorkoutHeartRateRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<WorkoutHeartRatePoint> get samples => $_getList(1);
}

class AppendWorkoutHeartRateResponse extends $pb.GeneratedMessage {
  factory AppendWorkoutHeartRateResponse() => create();

  AppendWorkoutHeartRateResponse._();

  factory AppendWorkoutHeartRateResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory AppendWorkoutHeartRateResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'AppendWorkoutHeartRateResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AppendWorkoutHeartRateResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AppendWorkoutHeartRateResponse copyWith(
          void Function(AppendWorkoutHeartRateResponse) updates) =>
      super.copyWith(
              (message) => updates(message as AppendWorkoutHeartRateResponse))
          as AppendWorkoutHeartRateResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static AppendWorkoutHeartRateResponse create() =>
      AppendWorkoutHeartRateResponse._();
  @$core.override
  AppendWorkoutHeartRateResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static AppendWorkoutHeartRateResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<AppendWorkoutHeartRateResponse>(create);
  static AppendWorkoutHeartRateResponse? _defaultInstance;
}

class GetWorkoutHeartRateRequest extends $pb.GeneratedMessage {
  factory GetWorkoutHeartRateRequest({
    $core.String? workoutId,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    return result;
  }

  GetWorkoutHeartRateRequest._();

  factory GetWorkoutHeartRateRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetWorkoutHeartRateRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetWorkoutHeartRateRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetWorkoutHeartRateRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetWorkoutHeartRateRequest copyWith(
          void Function(GetWorkoutHeartRateRequest) updates) =>
      super.copyWith(
              (message) => updates(message as GetWorkoutHeartRateRequest))
          as GetWorkoutHeartRateRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetWorkoutHeartRateRequest create() => GetWorkoutHeartRateRequest._();
  @$core.override
  GetWorkoutHeartRateRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetWorkoutHeartRateRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetWorkoutHeartRateRequest>(create);
  static GetWorkoutHeartRateRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);
}

class GetWorkoutHeartRateResponse extends $pb.GeneratedMessage {
  factory GetWorkoutHeartRateResponse({
    $core.Iterable<WorkoutHeartRatePoint>? samples,
  }) {
    final result = create();
    if (samples != null) result.samples.addAll(samples);
    return result;
  }

  GetWorkoutHeartRateResponse._();

  factory GetWorkoutHeartRateResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetWorkoutHeartRateResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetWorkoutHeartRateResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<WorkoutHeartRatePoint>(1, _omitFieldNames ? '' : 'samples',
        subBuilder: WorkoutHeartRatePoint.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetWorkoutHeartRateResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetWorkoutHeartRateResponse copyWith(
          void Function(GetWorkoutHeartRateResponse) updates) =>
      super.copyWith(
              (message) => updates(message as GetWorkoutHeartRateResponse))
          as GetWorkoutHeartRateResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetWorkoutHeartRateResponse create() =>
      GetWorkoutHeartRateResponse._();
  @$core.override
  GetWorkoutHeartRateResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetWorkoutHeartRateResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetWorkoutHeartRateResponse>(create);
  static GetWorkoutHeartRateResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<WorkoutHeartRatePoint> get samples => $_getList(0);
}

/// A finished workout's heart rate as recorded: HeartRateRecorded's
/// readings (events.proto). No readings: none. (3 was them packed as text.)
class RecordedHeartRate extends $pb.GeneratedMessage {
  factory RecordedHeartRate({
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

  RecordedHeartRate._();

  factory RecordedHeartRate.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RecordedHeartRate.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RecordedHeartRate',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aInt64(2, _omitFieldNames ? '' : 'startMs')
    ..p<$core.int>(4, _omitFieldNames ? '' : 'gapsMs', $pb.PbFieldType.KU3)
    ..p<$core.int>(5, _omitFieldNames ? '' : 'bpmChanges', $pb.PbFieldType.KS3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecordedHeartRate clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecordedHeartRate copyWith(void Function(RecordedHeartRate) updates) =>
      super.copyWith((message) => updates(message as RecordedHeartRate))
          as RecordedHeartRate;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RecordedHeartRate create() => RecordedHeartRate._();
  @$core.override
  RecordedHeartRate createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RecordedHeartRate getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RecordedHeartRate>(create);
  static RecordedHeartRate? _defaultInstance;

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

  @$pb.TagNumber(4)
  $pb.PbList<$core.int> get gapsMs => $_getList(2);

  @$pb.TagNumber(5)
  $pb.PbList<$core.int> get bpmChanges => $_getList(3);
}

class ListHeartRatesRequest extends $pb.GeneratedMessage {
  factory ListHeartRatesRequest() => create();

  ListHeartRatesRequest._();

  factory ListHeartRatesRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListHeartRatesRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListHeartRatesRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListHeartRatesRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListHeartRatesRequest copyWith(
          void Function(ListHeartRatesRequest) updates) =>
      super.copyWith((message) => updates(message as ListHeartRatesRequest))
          as ListHeartRatesRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListHeartRatesRequest create() => ListHeartRatesRequest._();
  @$core.override
  ListHeartRatesRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListHeartRatesRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListHeartRatesRequest>(create);
  static ListHeartRatesRequest? _defaultInstance;
}

/// The caller's workouts the server holds heart rate for (written to its
/// files), from its index alone; on the phone (asked of its own file), its
/// finished workouts with none kept yet, newest first.
class ListHeartRatesResponse extends $pb.GeneratedMessage {
  factory ListHeartRatesResponse({
    $core.Iterable<$core.String>? workoutIds,
  }) {
    final result = create();
    if (workoutIds != null) result.workoutIds.addAll(workoutIds);
    return result;
  }

  ListHeartRatesResponse._();

  factory ListHeartRatesResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListHeartRatesResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListHeartRatesResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPS(1, _omitFieldNames ? '' : 'workoutIds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListHeartRatesResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListHeartRatesResponse copyWith(
          void Function(ListHeartRatesResponse) updates) =>
      super.copyWith((message) => updates(message as ListHeartRatesResponse))
          as ListHeartRatesResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListHeartRatesResponse create() => ListHeartRatesResponse._();
  @$core.override
  ListHeartRatesResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListHeartRatesResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListHeartRatesResponse>(create);
  static ListHeartRatesResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<$core.String> get workoutIds => $_getList(0);
}

/// At most 50 workouts a call.
class GetHeartRatesRequest extends $pb.GeneratedMessage {
  factory GetHeartRatesRequest({
    $core.Iterable<$core.String>? workoutIds,
  }) {
    final result = create();
    if (workoutIds != null) result.workoutIds.addAll(workoutIds);
    return result;
  }

  GetHeartRatesRequest._();

  factory GetHeartRatesRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetHeartRatesRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetHeartRatesRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPS(1, _omitFieldNames ? '' : 'workoutIds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetHeartRatesRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetHeartRatesRequest copyWith(void Function(GetHeartRatesRequest) updates) =>
      super.copyWith((message) => updates(message as GetHeartRatesRequest))
          as GetHeartRatesRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetHeartRatesRequest create() => GetHeartRatesRequest._();
  @$core.override
  GetHeartRatesRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetHeartRatesRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetHeartRatesRequest>(create);
  static GetHeartRatesRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<$core.String> get workoutIds => $_getList(0);
}

/// Those of the asked the server holds heart rate for.
class GetHeartRatesResponse extends $pb.GeneratedMessage {
  factory GetHeartRatesResponse({
    $core.Iterable<RecordedHeartRate>? heartRates,
  }) {
    final result = create();
    if (heartRates != null) result.heartRates.addAll(heartRates);
    return result;
  }

  GetHeartRatesResponse._();

  factory GetHeartRatesResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetHeartRatesResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetHeartRatesResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<RecordedHeartRate>(1, _omitFieldNames ? '' : 'heartRates',
        subBuilder: RecordedHeartRate.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetHeartRatesResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetHeartRatesResponse copyWith(
          void Function(GetHeartRatesResponse) updates) =>
      super.copyWith((message) => updates(message as GetHeartRatesResponse))
          as GetHeartRatesResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetHeartRatesResponse create() => GetHeartRatesResponse._();
  @$core.override
  GetHeartRatesResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetHeartRatesResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetHeartRatesResponse>(create);
  static GetHeartRatesResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<RecordedHeartRate> get heartRates => $_getList(0);
}

/// The phone keeping heart rate the server sent (asked of its own file):
/// `heart_rates` as recorded, and `none`: workouts the server holds none for.
class KeepHeartRatesRequest extends $pb.GeneratedMessage {
  factory KeepHeartRatesRequest({
    $core.Iterable<RecordedHeartRate>? heartRates,
    $core.Iterable<$core.String>? none,
  }) {
    final result = create();
    if (heartRates != null) result.heartRates.addAll(heartRates);
    if (none != null) result.none.addAll(none);
    return result;
  }

  KeepHeartRatesRequest._();

  factory KeepHeartRatesRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory KeepHeartRatesRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'KeepHeartRatesRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<RecordedHeartRate>(1, _omitFieldNames ? '' : 'heartRates',
        subBuilder: RecordedHeartRate.create)
    ..pPS(2, _omitFieldNames ? '' : 'none')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  KeepHeartRatesRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  KeepHeartRatesRequest copyWith(
          void Function(KeepHeartRatesRequest) updates) =>
      super.copyWith((message) => updates(message as KeepHeartRatesRequest))
          as KeepHeartRatesRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static KeepHeartRatesRequest create() => KeepHeartRatesRequest._();
  @$core.override
  KeepHeartRatesRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static KeepHeartRatesRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<KeepHeartRatesRequest>(create);
  static KeepHeartRatesRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<RecordedHeartRate> get heartRates => $_getList(0);

  @$pb.TagNumber(2)
  $pb.PbList<$core.String> get none => $_getList(1);
}

class KeepHeartRatesResponse extends $pb.GeneratedMessage {
  factory KeepHeartRatesResponse() => create();

  KeepHeartRatesResponse._();

  factory KeepHeartRatesResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory KeepHeartRatesResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'KeepHeartRatesResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  KeepHeartRatesResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  KeepHeartRatesResponse copyWith(
          void Function(KeepHeartRatesResponse) updates) =>
      super.copyWith((message) => updates(message as KeepHeartRatesResponse))
          as KeepHeartRatesResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static KeepHeartRatesResponse create() => KeepHeartRatesResponse._();
  @$core.override
  KeepHeartRatesResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static KeepHeartRatesResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<KeepHeartRatesResponse>(create);
  static KeepHeartRatesResponse? _defaultInstance;
}

/// A finished workout as a file other training apps import (TCX: Strava,
/// intervals.icu, Garmin Connect), for the phone's share sheet.
class GetWorkoutFileRequest extends $pb.GeneratedMessage {
  factory GetWorkoutFileRequest({
    $core.String? workoutId,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    return result;
  }

  GetWorkoutFileRequest._();

  factory GetWorkoutFileRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetWorkoutFileRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetWorkoutFileRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetWorkoutFileRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetWorkoutFileRequest copyWith(
          void Function(GetWorkoutFileRequest) updates) =>
      super.copyWith((message) => updates(message as GetWorkoutFileRequest))
          as GetWorkoutFileRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetWorkoutFileRequest create() => GetWorkoutFileRequest._();
  @$core.override
  GetWorkoutFileRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetWorkoutFileRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetWorkoutFileRequest>(create);
  static GetWorkoutFileRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);
}

class GetWorkoutFileResponse extends $pb.GeneratedMessage {
  factory GetWorkoutFileResponse({
    $core.String? fileName,
    $core.String? tcx,
    $core.String? name,
    $core.String? description,
  }) {
    final result = create();
    if (fileName != null) result.fileName = fileName;
    if (tcx != null) result.tcx = tcx;
    if (name != null) result.name = name;
    if (description != null) result.description = description;
    return result;
  }

  GetWorkoutFileResponse._();

  factory GetWorkoutFileResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetWorkoutFileResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetWorkoutFileResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'fileName')
    ..aOS(2, _omitFieldNames ? '' : 'tcx')
    ..aOS(3, _omitFieldNames ? '' : 'name')
    ..aOS(4, _omitFieldNames ? '' : 'description')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetWorkoutFileResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetWorkoutFileResponse copyWith(
          void Function(GetWorkoutFileResponse) updates) =>
      super.copyWith((message) => updates(message as GetWorkoutFileResponse))
          as GetWorkoutFileResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetWorkoutFileResponse create() => GetWorkoutFileResponse._();
  @$core.override
  GetWorkoutFileResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetWorkoutFileResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetWorkoutFileResponse>(create);
  static GetWorkoutFileResponse? _defaultInstance;

  /// "schlift-2026-12-07-stronglifts-b.tcx".
  @$pb.TagNumber(1)
  $core.String get fileName => $_getSZ(0);
  @$pb.TagNumber(1)
  set fileName($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasFileName() => $_has(0);
  @$pb.TagNumber(1)
  void clearFileName() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get tcx => $_getSZ(1);
  @$pb.TagNumber(2)
  set tcx($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasTcx() => $_has(1);
  @$pb.TagNumber(2)
  void clearTcx() => $_clearField(2);

  /// The activity's title and description, as the file holds them.
  @$pb.TagNumber(3)
  $core.String get name => $_getSZ(2);
  @$pb.TagNumber(3)
  set name($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasName() => $_has(2);
  @$pb.TagNumber(3)
  void clearName() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.String get description => $_getSZ(3);
  @$pb.TagNumber(4)
  set description($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasDescription() => $_has(3);
  @$pb.TagNumber(4)
  void clearDescription() => $_clearField(4);
}

/// The multiplayer session a workout is being trained in, as the server said
/// when the phone heard (joining mid-workout included): what "trained with"
/// on its summary reads.
class SetWorkoutSessionRequest extends $pb.GeneratedMessage {
  factory SetWorkoutSessionRequest({
    $core.String? workoutId,
    $core.String? sessionId,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (sessionId != null) result.sessionId = sessionId;
    return result;
  }

  SetWorkoutSessionRequest._();

  factory SetWorkoutSessionRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SetWorkoutSessionRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SetWorkoutSessionRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'sessionId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetWorkoutSessionRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetWorkoutSessionRequest copyWith(
          void Function(SetWorkoutSessionRequest) updates) =>
      super.copyWith((message) => updates(message as SetWorkoutSessionRequest))
          as SetWorkoutSessionRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SetWorkoutSessionRequest create() => SetWorkoutSessionRequest._();
  @$core.override
  SetWorkoutSessionRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SetWorkoutSessionRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SetWorkoutSessionRequest>(create);
  static SetWorkoutSessionRequest? _defaultInstance;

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

/// A note written, or one changed: an empty `note_id` writes a new one at
/// `written_at` (0: now) about `set_id` (a proposed set of the workout; ""
/// for the whole workout); one naming a note replaces its text, and empty
/// text removes it.
class WriteWorkoutNoteRequest extends $pb.GeneratedMessage {
  factory WriteWorkoutNoteRequest({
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

  WriteWorkoutNoteRequest._();

  factory WriteWorkoutNoteRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WriteWorkoutNoteRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WriteWorkoutNoteRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'noteId')
    ..aOS(3, _omitFieldNames ? '' : 'text')
    ..aOS(5, _omitFieldNames ? '' : 'setId')
    ..aOB(6, _omitFieldNames ? '' : 'draft')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WriteWorkoutNoteRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WriteWorkoutNoteRequest copyWith(
          void Function(WriteWorkoutNoteRequest) updates) =>
      super.copyWith((message) => updates(message as WriteWorkoutNoteRequest))
          as WriteWorkoutNoteRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WriteWorkoutNoteRequest create() => WriteWorkoutNoteRequest._();
  @$core.override
  WriteWorkoutNoteRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WriteWorkoutNoteRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WriteWorkoutNoteRequest>(create);
  static WriteWorkoutNoteRequest? _defaultInstance;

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

  @$pb.TagNumber(5)
  $core.String get setId => $_getSZ(3);
  @$pb.TagNumber(5)
  set setId($core.String value) => $_setString(3, value);
  @$pb.TagNumber(5)
  $core.bool hasSetId() => $_has(3);
  @$pb.TagNumber(5)
  void clearSetId() => $_clearField(5);

  /// Kept as a draft, not submitted (a submitted note stays submitted).
  @$pb.TagNumber(6)
  $core.bool get draft => $_getBF(4);
  @$pb.TagNumber(6)
  set draft($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(6)
  $core.bool hasDraft() => $_has(4);
  @$pb.TagNumber(6)
  void clearDraft() => $_clearField(6);
}

/// One body weight: entered by the person (at the tap's time) or read from
/// Health (at when Health measured it). The account keeps every one.
class BodyWeightReading extends $pb.GeneratedMessage {
  factory BodyWeightReading({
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

  BodyWeightReading._();

  factory BodyWeightReading.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory BodyWeightReading.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'BodyWeightReading',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aD(1, _omitFieldNames ? '' : 'weightKg', fieldType: $pb.PbFieldType.OF)
    ..aInt64(2, _omitFieldNames ? '' : 'measuredAtMs')
    ..aOB(3, _omitFieldNames ? '' : 'fromHealth')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyWeightReading clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyWeightReading copyWith(void Function(BodyWeightReading) updates) =>
      super.copyWith((message) => updates(message as BodyWeightReading))
          as BodyWeightReading;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static BodyWeightReading create() => BodyWeightReading._();
  @$core.override
  BodyWeightReading createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static BodyWeightReading getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<BodyWeightReading>(create);
  static BodyWeightReading? _defaultInstance;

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

/// Record a body weight. With `if_newer` (a reading from Health, or one the
/// profile held) it is recorded only when measured after the account's latest;
/// without (one the person entered) it always is. One already recorded (the
/// same weight at the same time) is not recorded again.
class RecordBodyWeightRequest extends $pb.GeneratedMessage {
  factory RecordBodyWeightRequest({
    $core.double? weightKg,
    $fixnum.Int64? measuredAtMs,
    $core.bool? fromHealth,
    $core.bool? ifNewer,
  }) {
    final result = create();
    if (weightKg != null) result.weightKg = weightKg;
    if (measuredAtMs != null) result.measuredAtMs = measuredAtMs;
    if (fromHealth != null) result.fromHealth = fromHealth;
    if (ifNewer != null) result.ifNewer = ifNewer;
    return result;
  }

  RecordBodyWeightRequest._();

  factory RecordBodyWeightRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RecordBodyWeightRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RecordBodyWeightRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aD(1, _omitFieldNames ? '' : 'weightKg', fieldType: $pb.PbFieldType.OF)
    ..aInt64(2, _omitFieldNames ? '' : 'measuredAtMs')
    ..aOB(3, _omitFieldNames ? '' : 'fromHealth')
    ..aOB(4, _omitFieldNames ? '' : 'ifNewer')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecordBodyWeightRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecordBodyWeightRequest copyWith(
          void Function(RecordBodyWeightRequest) updates) =>
      super.copyWith((message) => updates(message as RecordBodyWeightRequest))
          as RecordBodyWeightRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RecordBodyWeightRequest create() => RecordBodyWeightRequest._();
  @$core.override
  RecordBodyWeightRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RecordBodyWeightRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RecordBodyWeightRequest>(create);
  static RecordBodyWeightRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.double get weightKg => $_getN(0);
  @$pb.TagNumber(1)
  set weightKg($core.double value) => $_setFloat(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWeightKg() => $_has(0);
  @$pb.TagNumber(1)
  void clearWeightKg() => $_clearField(1);

  /// Unix ms: the tap's time for one entered, Health's for one read from it.
  /// 0 = now.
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

  @$pb.TagNumber(4)
  $core.bool get ifNewer => $_getBF(3);
  @$pb.TagNumber(4)
  set ifNewer($core.bool value) => $_setBool(3, value);
  @$pb.TagNumber(4)
  $core.bool hasIfNewer() => $_has(3);
  @$pb.TagNumber(4)
  void clearIfNewer() => $_clearField(4);
}

class RecordBodyWeightResponse extends $pb.GeneratedMessage {
  factory RecordBodyWeightResponse({
    $core.bool? recorded,
  }) {
    final result = create();
    if (recorded != null) result.recorded = recorded;
    return result;
  }

  RecordBodyWeightResponse._();

  factory RecordBodyWeightResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RecordBodyWeightResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RecordBodyWeightResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOB(1, _omitFieldNames ? '' : 'recorded')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecordBodyWeightResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecordBodyWeightResponse copyWith(
          void Function(RecordBodyWeightResponse) updates) =>
      super.copyWith((message) => updates(message as RecordBodyWeightResponse))
          as RecordBodyWeightResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RecordBodyWeightResponse create() => RecordBodyWeightResponse._();
  @$core.override
  RecordBodyWeightResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RecordBodyWeightResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RecordBodyWeightResponse>(create);
  static RecordBodyWeightResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $core.bool get recorded => $_getBF(0);
  @$pb.TagNumber(1)
  set recorded($core.bool value) => $_setBool(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRecorded() => $_has(0);
  @$pb.TagNumber(1)
  void clearRecorded() => $_clearField(1);
}

class GetBodyWeightRequest extends $pb.GeneratedMessage {
  factory GetBodyWeightRequest() => create();

  GetBodyWeightRequest._();

  factory GetBodyWeightRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetBodyWeightRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetBodyWeightRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetBodyWeightRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetBodyWeightRequest copyWith(void Function(GetBodyWeightRequest) updates) =>
      super.copyWith((message) => updates(message as GetBodyWeightRequest))
          as GetBodyWeightRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetBodyWeightRequest create() => GetBodyWeightRequest._();
  @$core.override
  GetBodyWeightRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetBodyWeightRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetBodyWeightRequest>(create);
  static GetBodyWeightRequest? _defaultInstance;
}

class GetBodyWeightResponse extends $pb.GeneratedMessage {
  factory GetBodyWeightResponse({
    $core.Iterable<BodyWeightReading>? readings,
  }) {
    final result = create();
    if (readings != null) result.readings.addAll(readings);
    return result;
  }

  GetBodyWeightResponse._();

  factory GetBodyWeightResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetBodyWeightResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetBodyWeightResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<BodyWeightReading>(1, _omitFieldNames ? '' : 'readings',
        subBuilder: BodyWeightReading.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetBodyWeightResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetBodyWeightResponse copyWith(
          void Function(GetBodyWeightResponse) updates) =>
      super.copyWith((message) => updates(message as GetBodyWeightResponse))
          as GetBodyWeightResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetBodyWeightResponse create() => GetBodyWeightResponse._();
  @$core.override
  GetBodyWeightResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetBodyWeightResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetBodyWeightResponse>(create);
  static GetBodyWeightResponse? _defaultInstance;

  /// By when each was measured, oldest first: the last is the person's weight.
  @$pb.TagNumber(1)
  $pb.PbList<BodyWeightReading> get readings => $_getList(0);
}

/// Something the person measures of their body besides their weight (a waist,
/// an arm, body fat): named by them, in a unit they say, with every reading.
class BodyMeasure extends $pb.GeneratedMessage {
  factory BodyMeasure({
    $core.String? id,
    $core.String? name,
    $core.String? unit,
    $core.Iterable<BodyMeasureReading>? readings,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (name != null) result.name = name;
    if (unit != null) result.unit = unit;
    if (readings != null) result.readings.addAll(readings);
    return result;
  }

  BodyMeasure._();

  factory BodyMeasure.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory BodyMeasure.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'BodyMeasure',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aOS(3, _omitFieldNames ? '' : 'unit')
    ..pPM<BodyMeasureReading>(4, _omitFieldNames ? '' : 'readings',
        subBuilder: BodyMeasureReading.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyMeasure clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyMeasure copyWith(void Function(BodyMeasure) updates) =>
      super.copyWith((message) => updates(message as BodyMeasure))
          as BodyMeasure;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static BodyMeasure create() => BodyMeasure._();
  @$core.override
  BodyMeasure createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static BodyMeasure getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<BodyMeasure>(create);
  static BodyMeasure? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  /// As they write it: cm, in, %. May be empty.
  @$pb.TagNumber(3)
  $core.String get unit => $_getSZ(2);
  @$pb.TagNumber(3)
  set unit($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasUnit() => $_has(2);
  @$pb.TagNumber(3)
  void clearUnit() => $_clearField(3);

  /// By when each was measured, oldest first.
  @$pb.TagNumber(4)
  $pb.PbList<BodyMeasureReading> get readings => $_getList(3);
}

class BodyMeasureReading extends $pb.GeneratedMessage {
  factory BodyMeasureReading({
    $fixnum.Int64? measuredAtMs,
    $core.double? value,
  }) {
    final result = create();
    if (measuredAtMs != null) result.measuredAtMs = measuredAtMs;
    if (value != null) result.value = value;
    return result;
  }

  BodyMeasureReading._();

  factory BodyMeasureReading.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory BodyMeasureReading.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'BodyMeasureReading',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aInt64(1, _omitFieldNames ? '' : 'measuredAtMs')
    ..aD(2, _omitFieldNames ? '' : 'value', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyMeasureReading clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyMeasureReading copyWith(void Function(BodyMeasureReading) updates) =>
      super.copyWith((message) => updates(message as BodyMeasureReading))
          as BodyMeasureReading;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static BodyMeasureReading create() => BodyMeasureReading._();
  @$core.override
  BodyMeasureReading createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static BodyMeasureReading getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<BodyMeasureReading>(create);
  static BodyMeasureReading? _defaultInstance;

  @$pb.TagNumber(1)
  $fixnum.Int64 get measuredAtMs => $_getI64(0);
  @$pb.TagNumber(1)
  set measuredAtMs($fixnum.Int64 value) => $_setInt64(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMeasuredAtMs() => $_has(0);
  @$pb.TagNumber(1)
  void clearMeasuredAtMs() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.double get value => $_getN(1);
  @$pb.TagNumber(2)
  set value($core.double value) => $_setFloat(1, value);
  @$pb.TagNumber(2)
  $core.bool hasValue() => $_has(1);
  @$pb.TagNumber(2)
  void clearValue() => $_clearField(2);
}

/// Start measuring something.
class AddBodyMeasureRequest extends $pb.GeneratedMessage {
  factory AddBodyMeasureRequest({
    $core.String? name,
    $core.String? unit,
  }) {
    final result = create();
    if (name != null) result.name = name;
    if (unit != null) result.unit = unit;
    return result;
  }

  AddBodyMeasureRequest._();

  factory AddBodyMeasureRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory AddBodyMeasureRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'AddBodyMeasureRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'name')
    ..aOS(2, _omitFieldNames ? '' : 'unit')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AddBodyMeasureRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AddBodyMeasureRequest copyWith(
          void Function(AddBodyMeasureRequest) updates) =>
      super.copyWith((message) => updates(message as AddBodyMeasureRequest))
          as AddBodyMeasureRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static AddBodyMeasureRequest create() => AddBodyMeasureRequest._();
  @$core.override
  AddBodyMeasureRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static AddBodyMeasureRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<AddBodyMeasureRequest>(create);
  static AddBodyMeasureRequest? _defaultInstance;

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

class AddBodyMeasureResponse extends $pb.GeneratedMessage {
  factory AddBodyMeasureResponse({
    $core.String? id,
  }) {
    final result = create();
    if (id != null) result.id = id;
    return result;
  }

  AddBodyMeasureResponse._();

  factory AddBodyMeasureResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory AddBodyMeasureResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'AddBodyMeasureResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AddBodyMeasureResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AddBodyMeasureResponse copyWith(
          void Function(AddBodyMeasureResponse) updates) =>
      super.copyWith((message) => updates(message as AddBodyMeasureResponse))
          as AddBodyMeasureResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static AddBodyMeasureResponse create() => AddBodyMeasureResponse._();
  @$core.override
  AddBodyMeasureResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static AddBodyMeasureResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<AddBodyMeasureResponse>(create);
  static AddBodyMeasureResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);
}

/// A measure's name and unit, changed. Its readings stay as they were.
class EditBodyMeasureRequest extends $pb.GeneratedMessage {
  factory EditBodyMeasureRequest({
    $core.String? id,
    $core.String? name,
    $core.String? unit,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (name != null) result.name = name;
    if (unit != null) result.unit = unit;
    return result;
  }

  EditBodyMeasureRequest._();

  factory EditBodyMeasureRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory EditBodyMeasureRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'EditBodyMeasureRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aOS(3, _omitFieldNames ? '' : 'unit')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EditBodyMeasureRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EditBodyMeasureRequest copyWith(
          void Function(EditBodyMeasureRequest) updates) =>
      super.copyWith((message) => updates(message as EditBodyMeasureRequest))
          as EditBodyMeasureRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static EditBodyMeasureRequest create() => EditBodyMeasureRequest._();
  @$core.override
  EditBodyMeasureRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static EditBodyMeasureRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<EditBodyMeasureRequest>(create);
  static EditBodyMeasureRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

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

class EditBodyMeasureResponse extends $pb.GeneratedMessage {
  factory EditBodyMeasureResponse() => create();

  EditBodyMeasureResponse._();

  factory EditBodyMeasureResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory EditBodyMeasureResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'EditBodyMeasureResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EditBodyMeasureResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EditBodyMeasureResponse copyWith(
          void Function(EditBodyMeasureResponse) updates) =>
      super.copyWith((message) => updates(message as EditBodyMeasureResponse))
          as EditBodyMeasureResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static EditBodyMeasureResponse create() => EditBodyMeasureResponse._();
  @$core.override
  EditBodyMeasureResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static EditBodyMeasureResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<EditBodyMeasureResponse>(create);
  static EditBodyMeasureResponse? _defaultInstance;
}

/// Stop measuring something: it goes, with its readings.
class RemoveBodyMeasureRequest extends $pb.GeneratedMessage {
  factory RemoveBodyMeasureRequest({
    $core.String? id,
  }) {
    final result = create();
    if (id != null) result.id = id;
    return result;
  }

  RemoveBodyMeasureRequest._();

  factory RemoveBodyMeasureRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RemoveBodyMeasureRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RemoveBodyMeasureRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RemoveBodyMeasureRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RemoveBodyMeasureRequest copyWith(
          void Function(RemoveBodyMeasureRequest) updates) =>
      super.copyWith((message) => updates(message as RemoveBodyMeasureRequest))
          as RemoveBodyMeasureRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RemoveBodyMeasureRequest create() => RemoveBodyMeasureRequest._();
  @$core.override
  RemoveBodyMeasureRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RemoveBodyMeasureRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RemoveBodyMeasureRequest>(create);
  static RemoveBodyMeasureRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);
}

class RemoveBodyMeasureResponse extends $pb.GeneratedMessage {
  factory RemoveBodyMeasureResponse() => create();

  RemoveBodyMeasureResponse._();

  factory RemoveBodyMeasureResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RemoveBodyMeasureResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RemoveBodyMeasureResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RemoveBodyMeasureResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RemoveBodyMeasureResponse copyWith(
          void Function(RemoveBodyMeasureResponse) updates) =>
      super.copyWith((message) => updates(message as RemoveBodyMeasureResponse))
          as RemoveBodyMeasureResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RemoveBodyMeasureResponse create() => RemoveBodyMeasureResponse._();
  @$core.override
  RemoveBodyMeasureResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RemoveBodyMeasureResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RemoveBodyMeasureResponse>(create);
  static RemoveBodyMeasureResponse? _defaultInstance;
}

/// One measure's value, in its unit.
class BodyMeasureValue extends $pb.GeneratedMessage {
  factory BodyMeasureValue({
    $core.String? id,
    $core.double? value,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (value != null) result.value = value;
    return result;
  }

  BodyMeasureValue._();

  factory BodyMeasureValue.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory BodyMeasureValue.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'BodyMeasureValue',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aD(2, _omitFieldNames ? '' : 'value', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyMeasureValue clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyMeasureValue copyWith(void Function(BodyMeasureValue) updates) =>
      super.copyWith((message) => updates(message as BodyMeasureValue))
          as BodyMeasureValue;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static BodyMeasureValue create() => BodyMeasureValue._();
  @$core.override
  BodyMeasureValue createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static BodyMeasureValue getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<BodyMeasureValue>(create);
  static BodyMeasureValue? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.double get value => $_getN(1);
  @$pb.TagNumber(2)
  set value($core.double value) => $_setFloat(1, value);
  @$pb.TagNumber(2)
  $core.bool hasValue() => $_has(1);
  @$pb.TagNumber(2)
  void clearValue() => $_clearField(2);
}

/// What was measured at one time: the body weight, and any of the measures.
class RecordMeasurementsRequest extends $pb.GeneratedMessage {
  factory RecordMeasurementsRequest({
    $fixnum.Int64? measuredAtMs,
    $core.double? weightKg,
    $core.Iterable<BodyMeasureValue>? values,
  }) {
    final result = create();
    if (measuredAtMs != null) result.measuredAtMs = measuredAtMs;
    if (weightKg != null) result.weightKg = weightKg;
    if (values != null) result.values.addAll(values);
    return result;
  }

  RecordMeasurementsRequest._();

  factory RecordMeasurementsRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RecordMeasurementsRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RecordMeasurementsRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aInt64(1, _omitFieldNames ? '' : 'measuredAtMs')
    ..aD(2, _omitFieldNames ? '' : 'weightKg', fieldType: $pb.PbFieldType.OF)
    ..pPM<BodyMeasureValue>(3, _omitFieldNames ? '' : 'values',
        subBuilder: BodyMeasureValue.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecordMeasurementsRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecordMeasurementsRequest copyWith(
          void Function(RecordMeasurementsRequest) updates) =>
      super.copyWith((message) => updates(message as RecordMeasurementsRequest))
          as RecordMeasurementsRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RecordMeasurementsRequest create() => RecordMeasurementsRequest._();
  @$core.override
  RecordMeasurementsRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RecordMeasurementsRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RecordMeasurementsRequest>(create);
  static RecordMeasurementsRequest? _defaultInstance;

  /// Unix ms: the tap's time. 0 = now.
  @$pb.TagNumber(1)
  $fixnum.Int64 get measuredAtMs => $_getI64(0);
  @$pb.TagNumber(1)
  set measuredAtMs($fixnum.Int64 value) => $_setInt64(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMeasuredAtMs() => $_has(0);
  @$pb.TagNumber(1)
  void clearMeasuredAtMs() => $_clearField(1);

  /// 0 = not weighed.
  @$pb.TagNumber(2)
  $core.double get weightKg => $_getN(1);
  @$pb.TagNumber(2)
  set weightKg($core.double value) => $_setFloat(1, value);
  @$pb.TagNumber(2)
  $core.bool hasWeightKg() => $_has(1);
  @$pb.TagNumber(2)
  void clearWeightKg() => $_clearField(2);

  @$pb.TagNumber(3)
  $pb.PbList<BodyMeasureValue> get values => $_getList(2);
}

class RecordMeasurementsResponse extends $pb.GeneratedMessage {
  factory RecordMeasurementsResponse() => create();

  RecordMeasurementsResponse._();

  factory RecordMeasurementsResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RecordMeasurementsResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RecordMeasurementsResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecordMeasurementsResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecordMeasurementsResponse copyWith(
          void Function(RecordMeasurementsResponse) updates) =>
      super.copyWith(
              (message) => updates(message as RecordMeasurementsResponse))
          as RecordMeasurementsResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RecordMeasurementsResponse create() => RecordMeasurementsResponse._();
  @$core.override
  RecordMeasurementsResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RecordMeasurementsResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RecordMeasurementsResponse>(create);
  static RecordMeasurementsResponse? _defaultInstance;
}

class GetBodyMeasuresRequest extends $pb.GeneratedMessage {
  factory GetBodyMeasuresRequest() => create();

  GetBodyMeasuresRequest._();

  factory GetBodyMeasuresRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetBodyMeasuresRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetBodyMeasuresRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetBodyMeasuresRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetBodyMeasuresRequest copyWith(
          void Function(GetBodyMeasuresRequest) updates) =>
      super.copyWith((message) => updates(message as GetBodyMeasuresRequest))
          as GetBodyMeasuresRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetBodyMeasuresRequest create() => GetBodyMeasuresRequest._();
  @$core.override
  GetBodyMeasuresRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetBodyMeasuresRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetBodyMeasuresRequest>(create);
  static GetBodyMeasuresRequest? _defaultInstance;
}

class GetBodyMeasuresResponse extends $pb.GeneratedMessage {
  factory GetBodyMeasuresResponse({
    $core.Iterable<BodyMeasure>? measures,
  }) {
    final result = create();
    if (measures != null) result.measures.addAll(measures);
    return result;
  }

  GetBodyMeasuresResponse._();

  factory GetBodyMeasuresResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetBodyMeasuresResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetBodyMeasuresResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<BodyMeasure>(1, _omitFieldNames ? '' : 'measures',
        subBuilder: BodyMeasure.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetBodyMeasuresResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetBodyMeasuresResponse copyWith(
          void Function(GetBodyMeasuresResponse) updates) =>
      super.copyWith((message) => updates(message as GetBodyMeasuresResponse))
          as GetBodyMeasuresResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetBodyMeasuresResponse create() => GetBodyMeasuresResponse._();
  @$core.override
  GetBodyMeasuresResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetBodyMeasuresResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetBodyMeasuresResponse>(create);
  static GetBodyMeasuresResponse? _defaultInstance;

  /// In the order they were added.
  @$pb.TagNumber(1)
  $pb.PbList<BodyMeasure> get measures => $_getList(0);
}

enum WorkoutMutation_Mutation {
  completeSet,
  deleteCompletedSet,
  endWorkout,
  addExercises,
  adjustExerciseWeight,
  removeExercise,
  reorderExercises,
  editCompletedSet,
  startSet,
  skipWarmups,
  setSession,
  answerRung,
  answerEffort,
  writeNote,
  planSets,
  groupExercises,
  ungroupExercises,
  answerLift,
  notSet
}

class WorkoutMutation extends $pb.GeneratedMessage {
  factory WorkoutMutation({
    CompleteSetRequest? completeSet,
    DeleteCompletedSetRequest? deleteCompletedSet,
    EndWorkoutRequest? endWorkout,
    AddExercisesRequest? addExercises,
    AdjustExerciseWeightRequest? adjustExerciseWeight,
    RemoveExerciseRequest? removeExercise,
    ReorderExercisesRequest? reorderExercises,
    EditCompletedSetRequest? editCompletedSet,
    StartSetRequest? startSet,
    SkipWarmupsRequest? skipWarmups,
    SetWorkoutSessionRequest? setSession,
    AnswerRungRequest? answerRung,
    AnswerEffortRequest? answerEffort,
    WriteWorkoutNoteRequest? writeNote,
    PlanSetsRequest? planSets,
    GroupExercisesRequest? groupExercises,
    UngroupExercisesRequest? ungroupExercises,
    AnswerLiftRequest? answerLift,
  }) {
    final result = create();
    if (completeSet != null) result.completeSet = completeSet;
    if (deleteCompletedSet != null)
      result.deleteCompletedSet = deleteCompletedSet;
    if (endWorkout != null) result.endWorkout = endWorkout;
    if (addExercises != null) result.addExercises = addExercises;
    if (adjustExerciseWeight != null)
      result.adjustExerciseWeight = adjustExerciseWeight;
    if (removeExercise != null) result.removeExercise = removeExercise;
    if (reorderExercises != null) result.reorderExercises = reorderExercises;
    if (editCompletedSet != null) result.editCompletedSet = editCompletedSet;
    if (startSet != null) result.startSet = startSet;
    if (skipWarmups != null) result.skipWarmups = skipWarmups;
    if (setSession != null) result.setSession = setSession;
    if (answerRung != null) result.answerRung = answerRung;
    if (answerEffort != null) result.answerEffort = answerEffort;
    if (writeNote != null) result.writeNote = writeNote;
    if (planSets != null) result.planSets = planSets;
    if (groupExercises != null) result.groupExercises = groupExercises;
    if (ungroupExercises != null) result.ungroupExercises = ungroupExercises;
    if (answerLift != null) result.answerLift = answerLift;
    return result;
  }

  WorkoutMutation._();

  factory WorkoutMutation.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WorkoutMutation.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static const $core.Map<$core.int, WorkoutMutation_Mutation>
      _WorkoutMutation_MutationByTag = {
    11: WorkoutMutation_Mutation.completeSet,
    13: WorkoutMutation_Mutation.deleteCompletedSet,
    14: WorkoutMutation_Mutation.endWorkout,
    17: WorkoutMutation_Mutation.addExercises,
    18: WorkoutMutation_Mutation.adjustExerciseWeight,
    19: WorkoutMutation_Mutation.removeExercise,
    20: WorkoutMutation_Mutation.reorderExercises,
    23: WorkoutMutation_Mutation.editCompletedSet,
    24: WorkoutMutation_Mutation.startSet,
    25: WorkoutMutation_Mutation.skipWarmups,
    26: WorkoutMutation_Mutation.setSession,
    27: WorkoutMutation_Mutation.answerRung,
    28: WorkoutMutation_Mutation.answerEffort,
    29: WorkoutMutation_Mutation.writeNote,
    30: WorkoutMutation_Mutation.planSets,
    31: WorkoutMutation_Mutation.groupExercises,
    32: WorkoutMutation_Mutation.ungroupExercises,
    33: WorkoutMutation_Mutation.answerLift,
    0: WorkoutMutation_Mutation.notSet
  };
  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WorkoutMutation',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..oo(0, [
      11,
      13,
      14,
      17,
      18,
      19,
      20,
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
      33
    ])
    ..aOM<CompleteSetRequest>(11, _omitFieldNames ? '' : 'completeSet',
        subBuilder: CompleteSetRequest.create)
    ..aOM<DeleteCompletedSetRequest>(
        13, _omitFieldNames ? '' : 'deleteCompletedSet',
        subBuilder: DeleteCompletedSetRequest.create)
    ..aOM<EndWorkoutRequest>(14, _omitFieldNames ? '' : 'endWorkout',
        subBuilder: EndWorkoutRequest.create)
    ..aOM<AddExercisesRequest>(17, _omitFieldNames ? '' : 'addExercises',
        subBuilder: AddExercisesRequest.create)
    ..aOM<AdjustExerciseWeightRequest>(
        18, _omitFieldNames ? '' : 'adjustExerciseWeight',
        subBuilder: AdjustExerciseWeightRequest.create)
    ..aOM<RemoveExerciseRequest>(19, _omitFieldNames ? '' : 'removeExercise',
        subBuilder: RemoveExerciseRequest.create)
    ..aOM<ReorderExercisesRequest>(
        20, _omitFieldNames ? '' : 'reorderExercises',
        subBuilder: ReorderExercisesRequest.create)
    ..aOM<EditCompletedSetRequest>(
        23, _omitFieldNames ? '' : 'editCompletedSet',
        subBuilder: EditCompletedSetRequest.create)
    ..aOM<StartSetRequest>(24, _omitFieldNames ? '' : 'startSet',
        subBuilder: StartSetRequest.create)
    ..aOM<SkipWarmupsRequest>(25, _omitFieldNames ? '' : 'skipWarmups',
        subBuilder: SkipWarmupsRequest.create)
    ..aOM<SetWorkoutSessionRequest>(26, _omitFieldNames ? '' : 'setSession',
        subBuilder: SetWorkoutSessionRequest.create)
    ..aOM<AnswerRungRequest>(27, _omitFieldNames ? '' : 'answerRung',
        subBuilder: AnswerRungRequest.create)
    ..aOM<AnswerEffortRequest>(28, _omitFieldNames ? '' : 'answerEffort',
        subBuilder: AnswerEffortRequest.create)
    ..aOM<WriteWorkoutNoteRequest>(29, _omitFieldNames ? '' : 'writeNote',
        subBuilder: WriteWorkoutNoteRequest.create)
    ..aOM<PlanSetsRequest>(30, _omitFieldNames ? '' : 'planSets',
        subBuilder: PlanSetsRequest.create)
    ..aOM<GroupExercisesRequest>(31, _omitFieldNames ? '' : 'groupExercises',
        subBuilder: GroupExercisesRequest.create)
    ..aOM<UngroupExercisesRequest>(
        32, _omitFieldNames ? '' : 'ungroupExercises',
        subBuilder: UngroupExercisesRequest.create)
    ..aOM<AnswerLiftRequest>(33, _omitFieldNames ? '' : 'answerLift',
        subBuilder: AnswerLiftRequest.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutMutation clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutMutation copyWith(void Function(WorkoutMutation) updates) =>
      super.copyWith((message) => updates(message as WorkoutMutation))
          as WorkoutMutation;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WorkoutMutation create() => WorkoutMutation._();
  @$core.override
  WorkoutMutation createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WorkoutMutation getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WorkoutMutation>(create);
  static WorkoutMutation? _defaultInstance;

  @$pb.TagNumber(11)
  @$pb.TagNumber(13)
  @$pb.TagNumber(14)
  @$pb.TagNumber(17)
  @$pb.TagNumber(18)
  @$pb.TagNumber(19)
  @$pb.TagNumber(20)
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
  WorkoutMutation_Mutation whichMutation() =>
      _WorkoutMutation_MutationByTag[$_whichOneof(0)]!;
  @$pb.TagNumber(11)
  @$pb.TagNumber(13)
  @$pb.TagNumber(14)
  @$pb.TagNumber(17)
  @$pb.TagNumber(18)
  @$pb.TagNumber(19)
  @$pb.TagNumber(20)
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
  void clearMutation() => $_clearField($_whichOneof(0));

  @$pb.TagNumber(11)
  CompleteSetRequest get completeSet => $_getN(0);
  @$pb.TagNumber(11)
  set completeSet(CompleteSetRequest value) => $_setField(11, value);
  @$pb.TagNumber(11)
  $core.bool hasCompleteSet() => $_has(0);
  @$pb.TagNumber(11)
  void clearCompleteSet() => $_clearField(11);
  @$pb.TagNumber(11)
  CompleteSetRequest ensureCompleteSet() => $_ensure(0);

  @$pb.TagNumber(13)
  DeleteCompletedSetRequest get deleteCompletedSet => $_getN(1);
  @$pb.TagNumber(13)
  set deleteCompletedSet(DeleteCompletedSetRequest value) =>
      $_setField(13, value);
  @$pb.TagNumber(13)
  $core.bool hasDeleteCompletedSet() => $_has(1);
  @$pb.TagNumber(13)
  void clearDeleteCompletedSet() => $_clearField(13);
  @$pb.TagNumber(13)
  DeleteCompletedSetRequest ensureDeleteCompletedSet() => $_ensure(1);

  @$pb.TagNumber(14)
  EndWorkoutRequest get endWorkout => $_getN(2);
  @$pb.TagNumber(14)
  set endWorkout(EndWorkoutRequest value) => $_setField(14, value);
  @$pb.TagNumber(14)
  $core.bool hasEndWorkout() => $_has(2);
  @$pb.TagNumber(14)
  void clearEndWorkout() => $_clearField(14);
  @$pb.TagNumber(14)
  EndWorkoutRequest ensureEndWorkout() => $_ensure(2);

  @$pb.TagNumber(17)
  AddExercisesRequest get addExercises => $_getN(3);
  @$pb.TagNumber(17)
  set addExercises(AddExercisesRequest value) => $_setField(17, value);
  @$pb.TagNumber(17)
  $core.bool hasAddExercises() => $_has(3);
  @$pb.TagNumber(17)
  void clearAddExercises() => $_clearField(17);
  @$pb.TagNumber(17)
  AddExercisesRequest ensureAddExercises() => $_ensure(3);

  @$pb.TagNumber(18)
  AdjustExerciseWeightRequest get adjustExerciseWeight => $_getN(4);
  @$pb.TagNumber(18)
  set adjustExerciseWeight(AdjustExerciseWeightRequest value) =>
      $_setField(18, value);
  @$pb.TagNumber(18)
  $core.bool hasAdjustExerciseWeight() => $_has(4);
  @$pb.TagNumber(18)
  void clearAdjustExerciseWeight() => $_clearField(18);
  @$pb.TagNumber(18)
  AdjustExerciseWeightRequest ensureAdjustExerciseWeight() => $_ensure(4);

  @$pb.TagNumber(19)
  RemoveExerciseRequest get removeExercise => $_getN(5);
  @$pb.TagNumber(19)
  set removeExercise(RemoveExerciseRequest value) => $_setField(19, value);
  @$pb.TagNumber(19)
  $core.bool hasRemoveExercise() => $_has(5);
  @$pb.TagNumber(19)
  void clearRemoveExercise() => $_clearField(19);
  @$pb.TagNumber(19)
  RemoveExerciseRequest ensureRemoveExercise() => $_ensure(5);

  @$pb.TagNumber(20)
  ReorderExercisesRequest get reorderExercises => $_getN(6);
  @$pb.TagNumber(20)
  set reorderExercises(ReorderExercisesRequest value) => $_setField(20, value);
  @$pb.TagNumber(20)
  $core.bool hasReorderExercises() => $_has(6);
  @$pb.TagNumber(20)
  void clearReorderExercises() => $_clearField(20);
  @$pb.TagNumber(20)
  ReorderExercisesRequest ensureReorderExercises() => $_ensure(6);

  @$pb.TagNumber(23)
  EditCompletedSetRequest get editCompletedSet => $_getN(7);
  @$pb.TagNumber(23)
  set editCompletedSet(EditCompletedSetRequest value) => $_setField(23, value);
  @$pb.TagNumber(23)
  $core.bool hasEditCompletedSet() => $_has(7);
  @$pb.TagNumber(23)
  void clearEditCompletedSet() => $_clearField(23);
  @$pb.TagNumber(23)
  EditCompletedSetRequest ensureEditCompletedSet() => $_ensure(7);

  @$pb.TagNumber(24)
  StartSetRequest get startSet => $_getN(8);
  @$pb.TagNumber(24)
  set startSet(StartSetRequest value) => $_setField(24, value);
  @$pb.TagNumber(24)
  $core.bool hasStartSet() => $_has(8);
  @$pb.TagNumber(24)
  void clearStartSet() => $_clearField(24);
  @$pb.TagNumber(24)
  StartSetRequest ensureStartSet() => $_ensure(8);

  @$pb.TagNumber(25)
  SkipWarmupsRequest get skipWarmups => $_getN(9);
  @$pb.TagNumber(25)
  set skipWarmups(SkipWarmupsRequest value) => $_setField(25, value);
  @$pb.TagNumber(25)
  $core.bool hasSkipWarmups() => $_has(9);
  @$pb.TagNumber(25)
  void clearSkipWarmups() => $_clearField(25);
  @$pb.TagNumber(25)
  SkipWarmupsRequest ensureSkipWarmups() => $_ensure(9);

  @$pb.TagNumber(26)
  SetWorkoutSessionRequest get setSession => $_getN(10);
  @$pb.TagNumber(26)
  set setSession(SetWorkoutSessionRequest value) => $_setField(26, value);
  @$pb.TagNumber(26)
  $core.bool hasSetSession() => $_has(10);
  @$pb.TagNumber(26)
  void clearSetSession() => $_clearField(26);
  @$pb.TagNumber(26)
  SetWorkoutSessionRequest ensureSetSession() => $_ensure(10);

  @$pb.TagNumber(27)
  AnswerRungRequest get answerRung => $_getN(11);
  @$pb.TagNumber(27)
  set answerRung(AnswerRungRequest value) => $_setField(27, value);
  @$pb.TagNumber(27)
  $core.bool hasAnswerRung() => $_has(11);
  @$pb.TagNumber(27)
  void clearAnswerRung() => $_clearField(27);
  @$pb.TagNumber(27)
  AnswerRungRequest ensureAnswerRung() => $_ensure(11);

  @$pb.TagNumber(28)
  AnswerEffortRequest get answerEffort => $_getN(12);
  @$pb.TagNumber(28)
  set answerEffort(AnswerEffortRequest value) => $_setField(28, value);
  @$pb.TagNumber(28)
  $core.bool hasAnswerEffort() => $_has(12);
  @$pb.TagNumber(28)
  void clearAnswerEffort() => $_clearField(28);
  @$pb.TagNumber(28)
  AnswerEffortRequest ensureAnswerEffort() => $_ensure(12);

  @$pb.TagNumber(29)
  WriteWorkoutNoteRequest get writeNote => $_getN(13);
  @$pb.TagNumber(29)
  set writeNote(WriteWorkoutNoteRequest value) => $_setField(29, value);
  @$pb.TagNumber(29)
  $core.bool hasWriteNote() => $_has(13);
  @$pb.TagNumber(29)
  void clearWriteNote() => $_clearField(29);
  @$pb.TagNumber(29)
  WriteWorkoutNoteRequest ensureWriteNote() => $_ensure(13);

  @$pb.TagNumber(30)
  PlanSetsRequest get planSets => $_getN(14);
  @$pb.TagNumber(30)
  set planSets(PlanSetsRequest value) => $_setField(30, value);
  @$pb.TagNumber(30)
  $core.bool hasPlanSets() => $_has(14);
  @$pb.TagNumber(30)
  void clearPlanSets() => $_clearField(30);
  @$pb.TagNumber(30)
  PlanSetsRequest ensurePlanSets() => $_ensure(14);

  @$pb.TagNumber(31)
  GroupExercisesRequest get groupExercises => $_getN(15);
  @$pb.TagNumber(31)
  set groupExercises(GroupExercisesRequest value) => $_setField(31, value);
  @$pb.TagNumber(31)
  $core.bool hasGroupExercises() => $_has(15);
  @$pb.TagNumber(31)
  void clearGroupExercises() => $_clearField(31);
  @$pb.TagNumber(31)
  GroupExercisesRequest ensureGroupExercises() => $_ensure(15);

  @$pb.TagNumber(32)
  UngroupExercisesRequest get ungroupExercises => $_getN(16);
  @$pb.TagNumber(32)
  set ungroupExercises(UngroupExercisesRequest value) => $_setField(32, value);
  @$pb.TagNumber(32)
  $core.bool hasUngroupExercises() => $_has(16);
  @$pb.TagNumber(32)
  void clearUngroupExercises() => $_clearField(32);
  @$pb.TagNumber(32)
  UngroupExercisesRequest ensureUngroupExercises() => $_ensure(16);

  @$pb.TagNumber(33)
  AnswerLiftRequest get answerLift => $_getN(17);
  @$pb.TagNumber(33)
  set answerLift(AnswerLiftRequest value) => $_setField(33, value);
  @$pb.TagNumber(33)
  $core.bool hasAnswerLift() => $_has(17);
  @$pb.TagNumber(33)
  void clearAnswerLift() => $_clearField(33);
  @$pb.TagNumber(33)
  AnswerLiftRequest ensureAnswerLift() => $_ensure(17);
}

class AppendWorkoutMutationsRequest extends $pb.GeneratedMessage {
  factory AppendWorkoutMutationsRequest({
    $core.Iterable<WorkoutMutation>? mutations,
  }) {
    final result = create();
    if (mutations != null) result.mutations.addAll(mutations);
    return result;
  }

  AppendWorkoutMutationsRequest._();

  factory AppendWorkoutMutationsRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory AppendWorkoutMutationsRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'AppendWorkoutMutationsRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<WorkoutMutation>(1, _omitFieldNames ? '' : 'mutations',
        subBuilder: WorkoutMutation.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AppendWorkoutMutationsRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AppendWorkoutMutationsRequest copyWith(
          void Function(AppendWorkoutMutationsRequest) updates) =>
      super.copyWith(
              (message) => updates(message as AppendWorkoutMutationsRequest))
          as AppendWorkoutMutationsRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static AppendWorkoutMutationsRequest create() =>
      AppendWorkoutMutationsRequest._();
  @$core.override
  AppendWorkoutMutationsRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static AppendWorkoutMutationsRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<AppendWorkoutMutationsRequest>(create);
  static AppendWorkoutMutationsRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<WorkoutMutation> get mutations => $_getList(0);
}

class AppendWorkoutMutationsResponse extends $pb.GeneratedMessage {
  factory AppendWorkoutMutationsResponse({
    GetWorkoutResponse? workoutState,
    $core.Iterable<$core.String>? eventIds,
  }) {
    final result = create();
    if (workoutState != null) result.workoutState = workoutState;
    if (eventIds != null) result.eventIds.addAll(eventIds);
    return result;
  }

  AppendWorkoutMutationsResponse._();

  factory AppendWorkoutMutationsResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory AppendWorkoutMutationsResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'AppendWorkoutMutationsResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<GetWorkoutResponse>(2, _omitFieldNames ? '' : 'workoutState',
        subBuilder: GetWorkoutResponse.create)
    ..pPS(3, _omitFieldNames ? '' : 'eventIds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AppendWorkoutMutationsResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AppendWorkoutMutationsResponse copyWith(
          void Function(AppendWorkoutMutationsResponse) updates) =>
      super.copyWith(
              (message) => updates(message as AppendWorkoutMutationsResponse))
          as AppendWorkoutMutationsResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static AppendWorkoutMutationsResponse create() =>
      AppendWorkoutMutationsResponse._();
  @$core.override
  AppendWorkoutMutationsResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static AppendWorkoutMutationsResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<AppendWorkoutMutationsResponse>(create);
  static AppendWorkoutMutationsResponse? _defaultInstance;

  @$pb.TagNumber(2)
  GetWorkoutResponse get workoutState => $_getN(0);
  @$pb.TagNumber(2)
  set workoutState(GetWorkoutResponse value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasWorkoutState() => $_has(0);
  @$pb.TagNumber(2)
  void clearWorkoutState() => $_clearField(2);
  @$pb.TagNumber(2)
  GetWorkoutResponse ensureWorkoutState() => $_ensure(0);

  /// What was recorded, to take back (RevertChange).
  @$pb.TagNumber(3)
  $pb.PbList<$core.String> get eventIds => $_getList(1);
}

/// Which program, and who set it.
class ProgramSummary extends $pb.GeneratedMessage {
  factory ProgramSummary({
    $core.String? id,
    $core.String? name,
    $core.String? author,
    $core.String? note,
    $fixnum.Int64? setAtMs,
    $core.bool? builtinRules,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (name != null) result.name = name;
    if (author != null) result.author = author;
    if (note != null) result.note = note;
    if (setAtMs != null) result.setAtMs = setAtMs;
    if (builtinRules != null) result.builtinRules = builtinRules;
    return result;
  }

  ProgramSummary._();

  factory ProgramSummary.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ProgramSummary.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ProgramSummary',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aOS(3, _omitFieldNames ? '' : 'author')
    ..aOS(4, _omitFieldNames ? '' : 'note')
    ..aInt64(5, _omitFieldNames ? '' : 'setAtMs')
    ..aOB(6, _omitFieldNames ? '' : 'builtinRules')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProgramSummary clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProgramSummary copyWith(void Function(ProgramSummary) updates) =>
      super.copyWith((message) => updates(message as ProgramSummary))
          as ProgramSummary;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ProgramSummary create() => ProgramSummary._();
  @$core.override
  ProgramSummary createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ProgramSummary getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ProgramSummary>(create);
  static ProgramSummary? _defaultInstance;

  /// The ProgramSet event's id; empty for the built-in program.
  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  /// "builtin", "app", "migration" or "mcp:<client>".
  @$pb.TagNumber(3)
  $core.String get author => $_getSZ(2);
  @$pb.TagNumber(3)
  set author($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasAuthor() => $_has(2);
  @$pb.TagNumber(3)
  void clearAuthor() => $_clearField(3);

  /// The author's one line on why.
  @$pb.TagNumber(4)
  $core.String get note => $_getSZ(3);
  @$pb.TagNumber(4)
  set note($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasNote() => $_has(3);
  @$pb.TagNumber(4)
  void clearNote() => $_clearField(4);

  /// When it was set (Unix seconds); 0 for the built-in program.
  @$pb.TagNumber(5)
  $fixnum.Int64 get setAtMs => $_getI64(4);
  @$pb.TagNumber(5)
  set setAtMs($fixnum.Int64 value) => $_setInt64(4, value);
  @$pb.TagNumber(5)
  $core.bool hasSetAtMs() => $_has(4);
  @$pb.TagNumber(5)
  void clearSetAtMs() => $_clearField(5);

  /// It plans by the built-in rules (its workouts aside): nothing to reset.
  @$pb.TagNumber(6)
  $core.bool get builtinRules => $_getBF(5);
  @$pb.TagNumber(6)
  set builtinRules($core.bool value) => $_setBool(5, value);
  @$pb.TagNumber(6)
  $core.bool hasBuiltinRules() => $_has(5);
  @$pb.TagNumber(6)
  void clearBuiltinRules() => $_clearField(6);
}

class GetProgramRequest extends $pb.GeneratedMessage {
  factory GetProgramRequest() => create();

  GetProgramRequest._();

  factory GetProgramRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetProgramRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetProgramRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetProgramRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetProgramRequest copyWith(void Function(GetProgramRequest) updates) =>
      super.copyWith((message) => updates(message as GetProgramRequest))
          as GetProgramRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetProgramRequest create() => GetProgramRequest._();
  @$core.override
  GetProgramRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetProgramRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetProgramRequest>(create);
  static GetProgramRequest? _defaultInstance;
}

class GetProgramResponse extends $pb.GeneratedMessage {
  factory GetProgramResponse({
    ProgramSummary? summary,
    $core.String? programJson,
    $core.Iterable<ProgramSummary>? history,
    $core.String? guide,
  }) {
    final result = create();
    if (summary != null) result.summary = summary;
    if (programJson != null) result.programJson = programJson;
    if (history != null) result.history.addAll(history);
    if (guide != null) result.guide = guide;
    return result;
  }

  GetProgramResponse._();

  factory GetProgramResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetProgramResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetProgramResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<ProgramSummary>(1, _omitFieldNames ? '' : 'summary',
        subBuilder: ProgramSummary.create)
    ..aOS(2, _omitFieldNames ? '' : 'programJson')
    ..pPM<ProgramSummary>(3, _omitFieldNames ? '' : 'history',
        subBuilder: ProgramSummary.create)
    ..aOS(4, _omitFieldNames ? '' : 'guide')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetProgramResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetProgramResponse copyWith(void Function(GetProgramResponse) updates) =>
      super.copyWith((message) => updates(message as GetProgramResponse))
          as GetProgramResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetProgramResponse create() => GetProgramResponse._();
  @$core.override
  GetProgramResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetProgramResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetProgramResponse>(create);
  static GetProgramResponse? _defaultInstance;

  @$pb.TagNumber(1)
  ProgramSummary get summary => $_getN(0);
  @$pb.TagNumber(1)
  set summary(ProgramSummary value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasSummary() => $_has(0);
  @$pb.TagNumber(1)
  void clearSummary() => $_clearField(1);
  @$pb.TagNumber(1)
  ProgramSummary ensureSummary() => $_ensure(0);

  /// The document, as stored (pretty-printed JSON).
  @$pb.TagNumber(2)
  $core.String get programJson => $_getSZ(1);
  @$pb.TagNumber(2)
  set programJson($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasProgramJson() => $_has(1);
  @$pb.TagNumber(2)
  void clearProgramJson() => $_clearField(2);

  /// Every program set before it, newest first, without their documents.
  @$pb.TagNumber(3)
  $pb.PbList<ProgramSummary> get history => $_getList(2);

  /// What a program is and every field, for whoever writes one.
  @$pb.TagNumber(4)
  $core.String get guide => $_getSZ(3);
  @$pb.TagNumber(4)
  set guide($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasGuide() => $_has(3);
  @$pb.TagNumber(4)
  void clearGuide() => $_clearField(4);
}

class WorkoutChange extends $pb.GeneratedMessage {
  factory WorkoutChange({
    ChangeVerb? verb,
    $core.String? name,
    $core.Iterable<$core.String>? exercises,
    $core.Iterable<$core.String>? exercisesDone,
  }) {
    final result = create();
    if (verb != null) result.verb = verb;
    if (name != null) result.name = name;
    if (exercises != null) result.exercises.addAll(exercises);
    if (exercisesDone != null) result.exercisesDone.addAll(exercisesDone);
    return result;
  }

  WorkoutChange._();

  factory WorkoutChange.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WorkoutChange.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WorkoutChange',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aE<ChangeVerb>(1, _omitFieldNames ? '' : 'verb',
        enumValues: ChangeVerb.values)
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..pPS(3, _omitFieldNames ? '' : 'exercises')
    ..pPS(4, _omitFieldNames ? '' : 'exercisesDone')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutChange clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutChange copyWith(void Function(WorkoutChange) updates) =>
      super.copyWith((message) => updates(message as WorkoutChange))
          as WorkoutChange;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WorkoutChange create() => WorkoutChange._();
  @$core.override
  WorkoutChange createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WorkoutChange getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WorkoutChange>(create);
  static WorkoutChange? _defaultInstance;

  @$pb.TagNumber(1)
  ChangeVerb get verb => $_getN(0);
  @$pb.TagNumber(1)
  set verb(ChangeVerb value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasVerb() => $_has(0);
  @$pb.TagNumber(1)
  void clearVerb() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  /// Its lifts, by name, with the change.
  @$pb.TagNumber(3)
  $pb.PbList<$core.String> get exercises => $_getList(2);

  /// One added: each of `exercises` with its sets, "Lat Pulldown 3 × 8–12".
  @$pb.TagNumber(4)
  $pb.PbList<$core.String> get exercisesDone => $_getList(3);
}

/// A progression as numbers, for the app to say in a sentence.
class RuleSummary extends $pb.GeneratedMessage {
  factory RuleSummary({
    $core.String? kind,
    $core.int? sets,
    $core.int? reps,
    $core.int? repLow,
    $core.int? repHigh,
    $core.double? incrementLb,
    $core.int? deloadAfterFails,
    $core.double? deloadFactor,
    $core.int? repStep,
    $core.double? weightLb,
    $core.int? cycleSteps,
    $core.String? note,
    $core.String? scheme,
    $core.double? fraction,
    $core.int? restSeconds,
    AnswerSteps? answers,
    $core.String? hint,
  }) {
    final result = create();
    if (kind != null) result.kind = kind;
    if (sets != null) result.sets = sets;
    if (reps != null) result.reps = reps;
    if (repLow != null) result.repLow = repLow;
    if (repHigh != null) result.repHigh = repHigh;
    if (incrementLb != null) result.incrementLb = incrementLb;
    if (deloadAfterFails != null) result.deloadAfterFails = deloadAfterFails;
    if (deloadFactor != null) result.deloadFactor = deloadFactor;
    if (repStep != null) result.repStep = repStep;
    if (weightLb != null) result.weightLb = weightLb;
    if (cycleSteps != null) result.cycleSteps = cycleSteps;
    if (note != null) result.note = note;
    if (scheme != null) result.scheme = scheme;
    if (fraction != null) result.fraction = fraction;
    if (restSeconds != null) result.restSeconds = restSeconds;
    if (answers != null) result.answers = answers;
    if (hint != null) result.hint = hint;
    return result;
  }

  RuleSummary._();

  factory RuleSummary.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RuleSummary.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RuleSummary',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'kind')
    ..aI(2, _omitFieldNames ? '' : 'sets')
    ..aI(3, _omitFieldNames ? '' : 'reps')
    ..aI(4, _omitFieldNames ? '' : 'repLow')
    ..aI(5, _omitFieldNames ? '' : 'repHigh')
    ..aD(6, _omitFieldNames ? '' : 'incrementLb', fieldType: $pb.PbFieldType.OF)
    ..aI(7, _omitFieldNames ? '' : 'deloadAfterFails')
    ..aD(8, _omitFieldNames ? '' : 'deloadFactor',
        fieldType: $pb.PbFieldType.OF)
    ..aI(9, _omitFieldNames ? '' : 'repStep')
    ..aD(10, _omitFieldNames ? '' : 'weightLb', fieldType: $pb.PbFieldType.OF)
    ..aI(11, _omitFieldNames ? '' : 'cycleSteps')
    ..aOS(12, _omitFieldNames ? '' : 'note')
    ..aOS(13, _omitFieldNames ? '' : 'scheme')
    ..aD(14, _omitFieldNames ? '' : 'fraction', fieldType: $pb.PbFieldType.OF)
    ..aI(15, _omitFieldNames ? '' : 'restSeconds')
    ..aOM<AnswerSteps>(16, _omitFieldNames ? '' : 'answers',
        subBuilder: AnswerSteps.create)
    ..aOS(17, _omitFieldNames ? '' : 'hint')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RuleSummary clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RuleSummary copyWith(void Function(RuleSummary) updates) =>
      super.copyWith((message) => updates(message as RuleSummary))
          as RuleSummary;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RuleSummary create() => RuleSummary._();
  @$core.override
  RuleSummary createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RuleSummary getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RuleSummary>(create);
  static RuleSummary? _defaultInstance;

  /// estimated_max, fixed, linear, double, cycle, formula or
  /// percent_of_max.
  @$pb.TagNumber(1)
  $core.String get kind => $_getSZ(0);
  @$pb.TagNumber(1)
  set kind($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasKind() => $_has(0);
  @$pb.TagNumber(1)
  void clearKind() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get sets => $_getIZ(1);
  @$pb.TagNumber(2)
  set sets($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSets() => $_has(1);
  @$pb.TagNumber(2)
  void clearSets() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get reps => $_getIZ(2);
  @$pb.TagNumber(3)
  set reps($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasReps() => $_has(2);
  @$pb.TagNumber(3)
  void clearReps() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get repLow => $_getIZ(3);
  @$pb.TagNumber(4)
  set repLow($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasRepLow() => $_has(3);
  @$pb.TagNumber(4)
  void clearRepLow() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get repHigh => $_getIZ(4);
  @$pb.TagNumber(5)
  set repHigh($core.int value) => $_setSignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasRepHigh() => $_has(4);
  @$pb.TagNumber(5)
  void clearRepHigh() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.double get incrementLb => $_getN(5);
  @$pb.TagNumber(6)
  set incrementLb($core.double value) => $_setFloat(5, value);
  @$pb.TagNumber(6)
  $core.bool hasIncrementLb() => $_has(5);
  @$pb.TagNumber(6)
  void clearIncrementLb() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.int get deloadAfterFails => $_getIZ(6);
  @$pb.TagNumber(7)
  set deloadAfterFails($core.int value) => $_setSignedInt32(6, value);
  @$pb.TagNumber(7)
  $core.bool hasDeloadAfterFails() => $_has(6);
  @$pb.TagNumber(7)
  void clearDeloadAfterFails() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.double get deloadFactor => $_getN(7);
  @$pb.TagNumber(8)
  set deloadFactor($core.double value) => $_setFloat(7, value);
  @$pb.TagNumber(8)
  $core.bool hasDeloadFactor() => $_has(7);
  @$pb.TagNumber(8)
  void clearDeloadFactor() => $_clearField(8);

  @$pb.TagNumber(9)
  $core.int get repStep => $_getIZ(8);
  @$pb.TagNumber(9)
  set repStep($core.int value) => $_setSignedInt32(8, value);
  @$pb.TagNumber(9)
  $core.bool hasRepStep() => $_has(8);
  @$pb.TagNumber(9)
  void clearRepStep() => $_clearField(9);

  @$pb.TagNumber(10)
  $core.double get weightLb => $_getN(9);
  @$pb.TagNumber(10)
  set weightLb($core.double value) => $_setFloat(9, value);
  @$pb.TagNumber(10)
  $core.bool hasWeightLb() => $_has(9);
  @$pb.TagNumber(10)
  void clearWeightLb() => $_clearField(10);

  @$pb.TagNumber(11)
  $core.int get cycleSteps => $_getIZ(10);
  @$pb.TagNumber(11)
  set cycleSteps($core.int value) => $_setSignedInt32(10, value);
  @$pb.TagNumber(11)
  $core.bool hasCycleSteps() => $_has(10);
  @$pb.TagNumber(11)
  void clearCycleSteps() => $_clearField(11);

  /// A formula's own words for itself.
  @$pb.TagNumber(12)
  $core.String get note => $_getSZ(11);
  @$pb.TagNumber(12)
  set note($core.String value) => $_setString(11, value);
  @$pb.TagNumber(12)
  $core.bool hasNote() => $_has(11);
  @$pb.TagNumber(12)
  void clearNote() => $_clearField(12);

  /// The scheme that lays out its sets; "straight" for identical sets.
  @$pb.TagNumber(13)
  $core.String get scheme => $_getSZ(12);
  @$pb.TagNumber(13)
  set scheme($core.String value) => $_setString(12, value);
  @$pb.TagNumber(13)
  $core.bool hasScheme() => $_has(12);
  @$pb.TagNumber(13)
  void clearScheme() => $_clearField(13);

  /// percent_of_max's share of the max.
  @$pb.TagNumber(14)
  $core.double get fraction => $_getN(13);
  @$pb.TagNumber(14)
  set fraction($core.double value) => $_setFloat(13, value);
  @$pb.TagNumber(14)
  $core.bool hasFraction() => $_has(13);
  @$pb.TagNumber(14)
  void clearFraction() => $_clearField(14);

  @$pb.TagNumber(15)
  $core.int get restSeconds => $_getIZ(14);
  @$pb.TagNumber(15)
  set restSeconds($core.int value) => $_setSignedInt32(14, value);
  @$pb.TagNumber(15)
  $core.bool hasRestSeconds() => $_has(14);
  @$pb.TagNumber(15)
  void clearRestSeconds() => $_clearField(15);

  /// What each answer to "How was that?" is worth; unset when it isn't asked.
  @$pb.TagNumber(16)
  AnswerSteps get answers => $_getN(15);
  @$pb.TagNumber(16)
  set answers(AnswerSteps value) => $_setField(16, value);
  @$pb.TagNumber(16)
  $core.bool hasAnswers() => $_has(15);
  @$pb.TagNumber(16)
  void clearAnswers() => $_clearField(16);
  @$pb.TagNumber(16)
  AnswerSteps ensureAnswers() => $_ensure(15);

  /// The line shown under its name while it's done.
  @$pb.TagNumber(17)
  $core.String get hint => $_getSZ(16);
  @$pb.TagNumber(17)
  set hint($core.String value) => $_setString(16, value);
  @$pb.TagNumber(17)
  $core.bool hasHint() => $_has(16);
  @$pb.TagNumber(17)
  void clearHint() => $_clearField(17);
}

class LiftRuleChange extends $pb.GeneratedMessage {
  factory LiftRuleChange({
    $core.String? exercise,
    $core.String? name,
    RuleSummary? before,
    RuleSummary? after,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    if (name != null) result.name = name;
    if (before != null) result.before = before;
    if (after != null) result.after = after;
    return result;
  }

  LiftRuleChange._();

  factory LiftRuleChange.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory LiftRuleChange.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'LiftRuleChange',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'exercise')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aOM<RuleSummary>(3, _omitFieldNames ? '' : 'before',
        subBuilder: RuleSummary.create)
    ..aOM<RuleSummary>(4, _omitFieldNames ? '' : 'after',
        subBuilder: RuleSummary.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiftRuleChange clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiftRuleChange copyWith(void Function(LiftRuleChange) updates) =>
      super.copyWith((message) => updates(message as LiftRuleChange))
          as LiftRuleChange;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static LiftRuleChange create() => LiftRuleChange._();
  @$core.override
  LiftRuleChange createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static LiftRuleChange getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<LiftRuleChange>(create);
  static LiftRuleChange? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get exercise => $_getSZ(0);
  @$pb.TagNumber(1)
  set exercise($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasExercise() => $_has(0);
  @$pb.TagNumber(1)
  void clearExercise() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  @$pb.TagNumber(3)
  RuleSummary get before => $_getN(2);
  @$pb.TagNumber(3)
  set before(RuleSummary value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasBefore() => $_has(2);
  @$pb.TagNumber(3)
  void clearBefore() => $_clearField(3);
  @$pb.TagNumber(3)
  RuleSummary ensureBefore() => $_ensure(2);

  @$pb.TagNumber(4)
  RuleSummary get after => $_getN(3);
  @$pb.TagNumber(4)
  set after(RuleSummary value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasAfter() => $_has(3);
  @$pb.TagNumber(4)
  void clearAfter() => $_clearField(4);
  @$pb.TagNumber(4)
  RuleSummary ensureAfter() => $_ensure(3);
}

class NumberChange extends $pb.GeneratedMessage {
  factory NumberChange({
    $core.String? path,
    $core.double? before,
    $core.double? after,
  }) {
    final result = create();
    if (path != null) result.path = path;
    if (before != null) result.before = before;
    if (after != null) result.after = after;
    return result;
  }

  NumberChange._();

  factory NumberChange.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory NumberChange.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'NumberChange',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'path')
    ..aD(2, _omitFieldNames ? '' : 'before')
    ..aD(3, _omitFieldNames ? '' : 'after')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  NumberChange clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  NumberChange copyWith(void Function(NumberChange) updates) =>
      super.copyWith((message) => updates(message as NumberChange))
          as NumberChange;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static NumberChange create() => NumberChange._();
  @$core.override
  NumberChange createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static NumberChange getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<NumberChange>(create);
  static NumberChange? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get path => $_getSZ(0);
  @$pb.TagNumber(1)
  set path($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasPath() => $_has(0);
  @$pb.TagNumber(1)
  void clearPath() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.double get before => $_getN(1);
  @$pb.TagNumber(2)
  set before($core.double value) => $_setDouble(1, value);
  @$pb.TagNumber(2)
  $core.bool hasBefore() => $_has(1);
  @$pb.TagNumber(2)
  void clearBefore() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.double get after => $_getN(2);
  @$pb.TagNumber(3)
  set after($core.double value) => $_setDouble(2, value);
  @$pb.TagNumber(3)
  $core.bool hasAfter() => $_has(2);
  @$pb.TagNumber(3)
  void clearAfter() => $_clearField(3);
}

/// What a programme change does: what the week becomes, how each lift's
/// rule changes, and the other numbers it changes. Facts, not words: the
/// app says them.
class ProgramDiff extends $pb.GeneratedMessage {
  factory ProgramDiff({
    $core.Iterable<$core.String>? rotationBefore,
    $core.Iterable<$core.String>? rotationAfter,
    $core.Iterable<WorkoutChange>? workouts,
    $core.Iterable<LiftRuleChange>? lifts,
    $core.Iterable<NumberChange>? numbers,
  }) {
    final result = create();
    if (rotationBefore != null) result.rotationBefore.addAll(rotationBefore);
    if (rotationAfter != null) result.rotationAfter.addAll(rotationAfter);
    if (workouts != null) result.workouts.addAll(workouts);
    if (lifts != null) result.lifts.addAll(lifts);
    if (numbers != null) result.numbers.addAll(numbers);
    return result;
  }

  ProgramDiff._();

  factory ProgramDiff.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ProgramDiff.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ProgramDiff',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPS(1, _omitFieldNames ? '' : 'rotationBefore')
    ..pPS(2, _omitFieldNames ? '' : 'rotationAfter')
    ..pPM<WorkoutChange>(3, _omitFieldNames ? '' : 'workouts',
        subBuilder: WorkoutChange.create)
    ..pPM<LiftRuleChange>(4, _omitFieldNames ? '' : 'lifts',
        subBuilder: LiftRuleChange.create)
    ..pPM<NumberChange>(5, _omitFieldNames ? '' : 'numbers',
        subBuilder: NumberChange.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProgramDiff clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProgramDiff copyWith(void Function(ProgramDiff) updates) =>
      super.copyWith((message) => updates(message as ProgramDiff))
          as ProgramDiff;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ProgramDiff create() => ProgramDiff._();
  @$core.override
  ProgramDiff createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ProgramDiff getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ProgramDiff>(create);
  static ProgramDiff? _defaultInstance;

  /// The rotation's workouts by name, now and with the change.
  @$pb.TagNumber(1)
  $pb.PbList<$core.String> get rotationBefore => $_getList(0);

  @$pb.TagNumber(2)
  $pb.PbList<$core.String> get rotationAfter => $_getList(1);

  @$pb.TagNumber(3)
  $pb.PbList<WorkoutChange> get workouts => $_getList(2);

  @$pb.TagNumber(4)
  $pb.PbList<LiftRuleChange> get lifts => $_getList(3);

  @$pb.TagNumber(5)
  $pb.PbList<NumberChange> get numbers => $_getList(4);
}

/// One thing a change does.
class ChangeStep extends $pb.GeneratedMessage {
  factory ChangeStep({
    $core.String? kind,
    $core.Iterable<$core.String>? lines,
    ProgramDiff? diff,
    $core.String? note,
    $core.String? workoutId,
    $core.String? workoutName,
    $fixnum.Int64? workoutStartedAtMs,
    $core.String? exercise,
    $core.double? weightLb,
    $core.int? reps,
    $core.int? sets,
    $core.double? weightKg,
    $fixnum.Int64? measuredAtMs,
    $core.String? phaseId,
    $core.bool? deload,
    $core.Iterable<WorkoutLines>? inWorkouts,
    ExerciseEffect? exerciseEffect,
    $core.Iterable<MuscleGroup>? groupsBefore,
    $core.Iterable<MuscleGroup>? groupsAfter,
    $core.String? caution,
    $core.String? other,
  }) {
    final result = create();
    if (kind != null) result.kind = kind;
    if (lines != null) result.lines.addAll(lines);
    if (diff != null) result.diff = diff;
    if (note != null) result.note = note;
    if (workoutId != null) result.workoutId = workoutId;
    if (workoutName != null) result.workoutName = workoutName;
    if (workoutStartedAtMs != null)
      result.workoutStartedAtMs = workoutStartedAtMs;
    if (exercise != null) result.exercise = exercise;
    if (weightLb != null) result.weightLb = weightLb;
    if (reps != null) result.reps = reps;
    if (sets != null) result.sets = sets;
    if (weightKg != null) result.weightKg = weightKg;
    if (measuredAtMs != null) result.measuredAtMs = measuredAtMs;
    if (phaseId != null) result.phaseId = phaseId;
    if (deload != null) result.deload = deload;
    if (inWorkouts != null) result.inWorkouts.addAll(inWorkouts);
    if (exerciseEffect != null) result.exerciseEffect = exerciseEffect;
    if (groupsBefore != null) result.groupsBefore.addAll(groupsBefore);
    if (groupsAfter != null) result.groupsAfter.addAll(groupsAfter);
    if (caution != null) result.caution = caution;
    if (other != null) result.other = other;
    return result;
  }

  ChangeStep._();

  factory ChangeStep.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ChangeStep.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ChangeStep',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'kind')
    ..pPS(2, _omitFieldNames ? '' : 'lines')
    ..aOM<ProgramDiff>(3, _omitFieldNames ? '' : 'diff',
        subBuilder: ProgramDiff.create)
    ..aOS(4, _omitFieldNames ? '' : 'note')
    ..aOS(5, _omitFieldNames ? '' : 'workoutId')
    ..aOS(6, _omitFieldNames ? '' : 'workoutName')
    ..aInt64(7, _omitFieldNames ? '' : 'workoutStartedAtMs')
    ..aOS(8, _omitFieldNames ? '' : 'exercise')
    ..aD(9, _omitFieldNames ? '' : 'weightLb', fieldType: $pb.PbFieldType.OF)
    ..aI(10, _omitFieldNames ? '' : 'reps')
    ..aI(11, _omitFieldNames ? '' : 'sets')
    ..aD(12, _omitFieldNames ? '' : 'weightKg', fieldType: $pb.PbFieldType.OF)
    ..aInt64(13, _omitFieldNames ? '' : 'measuredAtMs')
    ..aOS(14, _omitFieldNames ? '' : 'phaseId')
    ..aOB(15, _omitFieldNames ? '' : 'deload')
    ..pPM<WorkoutLines>(17, _omitFieldNames ? '' : 'inWorkouts',
        subBuilder: WorkoutLines.create)
    ..aOM<ExerciseEffect>(18, _omitFieldNames ? '' : 'exerciseEffect',
        subBuilder: ExerciseEffect.create)
    ..pPM<MuscleGroup>(19, _omitFieldNames ? '' : 'groupsBefore',
        subBuilder: MuscleGroup.create)
    ..pPM<MuscleGroup>(20, _omitFieldNames ? '' : 'groupsAfter',
        subBuilder: MuscleGroup.create)
    ..aOS(21, _omitFieldNames ? '' : 'caution')
    ..aOS(22, _omitFieldNames ? '' : 'other')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeStep clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ChangeStep copyWith(void Function(ChangeStep) updates) =>
      super.copyWith((message) => updates(message as ChangeStep)) as ChangeStep;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ChangeStep create() => ChangeStep._();
  @$core.override
  ChangeStep createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ChangeStep getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ChangeStep>(create);
  static ChangeStep? _defaultInstance;

  /// set_program, set_weight, body_weight, start_phase, discard, sort_lift,
  /// workout, exercise or muscle_groups.
  @$pb.TagNumber(1)
  $core.String get kind => $_getSZ(0);
  @$pb.TagNumber(1)
  set kind($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasKind() => $_has(0);
  @$pb.TagNumber(1)
  void clearKind() => $_clearField(1);

  /// What it does, in short lines (English, from the core): "Squat: 225 lb
  /// × 5 by hand".
  @$pb.TagNumber(2)
  $pb.PbList<$core.String> get lines => $_getList(1);

  /// A set_program: what it changes, against the programme as it is now.
  @$pb.TagNumber(3)
  ProgramDiff get diff => $_getN(2);
  @$pb.TagNumber(3)
  set diff(ProgramDiff value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasDiff() => $_has(2);
  @$pb.TagNumber(3)
  void clearDiff() => $_clearField(3);
  @$pb.TagNumber(3)
  ProgramDiff ensureDiff() => $_ensure(2);

  /// A set_program: the sender's note on it.
  @$pb.TagNumber(4)
  $core.String get note => $_getSZ(3);
  @$pb.TagNumber(4)
  set note($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasNote() => $_has(3);
  @$pb.TagNumber(4)
  void clearNote() => $_clearField(4);

  /// A discard or workout: the workout, its name and when it started.
  @$pb.TagNumber(5)
  $core.String get workoutId => $_getSZ(4);
  @$pb.TagNumber(5)
  set workoutId($core.String value) => $_setString(4, value);
  @$pb.TagNumber(5)
  $core.bool hasWorkoutId() => $_has(4);
  @$pb.TagNumber(5)
  void clearWorkoutId() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.String get workoutName => $_getSZ(5);
  @$pb.TagNumber(6)
  set workoutName($core.String value) => $_setString(5, value);
  @$pb.TagNumber(6)
  $core.bool hasWorkoutName() => $_has(5);
  @$pb.TagNumber(6)
  void clearWorkoutName() => $_clearField(6);

  @$pb.TagNumber(7)
  $fixnum.Int64 get workoutStartedAtMs => $_getI64(6);
  @$pb.TagNumber(7)
  set workoutStartedAtMs($fixnum.Int64 value) => $_setInt64(6, value);
  @$pb.TagNumber(7)
  $core.bool hasWorkoutStartedAtMs() => $_has(6);
  @$pb.TagNumber(7)
  void clearWorkoutStartedAtMs() => $_clearField(7);

  /// A set_weight or sort_lift: the lift (key). A set_weight's numbers (lb).
  @$pb.TagNumber(8)
  $core.String get exercise => $_getSZ(7);
  @$pb.TagNumber(8)
  set exercise($core.String value) => $_setString(7, value);
  @$pb.TagNumber(8)
  $core.bool hasExercise() => $_has(7);
  @$pb.TagNumber(8)
  void clearExercise() => $_clearField(8);

  @$pb.TagNumber(9)
  $core.double get weightLb => $_getN(8);
  @$pb.TagNumber(9)
  set weightLb($core.double value) => $_setFloat(8, value);
  @$pb.TagNumber(9)
  $core.bool hasWeightLb() => $_has(8);
  @$pb.TagNumber(9)
  void clearWeightLb() => $_clearField(9);

  @$pb.TagNumber(10)
  $core.int get reps => $_getIZ(9);
  @$pb.TagNumber(10)
  set reps($core.int value) => $_setSignedInt32(9, value);
  @$pb.TagNumber(10)
  $core.bool hasReps() => $_has(9);
  @$pb.TagNumber(10)
  void clearReps() => $_clearField(10);

  @$pb.TagNumber(11)
  $core.int get sets => $_getIZ(10);
  @$pb.TagNumber(11)
  set sets($core.int value) => $_setSignedInt32(10, value);
  @$pb.TagNumber(11)
  $core.bool hasSets() => $_has(10);
  @$pb.TagNumber(11)
  void clearSets() => $_clearField(11);

  /// A body_weight.
  @$pb.TagNumber(12)
  $core.double get weightKg => $_getN(11);
  @$pb.TagNumber(12)
  set weightKg($core.double value) => $_setFloat(11, value);
  @$pb.TagNumber(12)
  $core.bool hasWeightKg() => $_has(11);
  @$pb.TagNumber(12)
  void clearWeightKg() => $_clearField(12);

  @$pb.TagNumber(13)
  $fixnum.Int64 get measuredAtMs => $_getI64(12);
  @$pb.TagNumber(13)
  set measuredAtMs($fixnum.Int64 value) => $_setInt64(12, value);
  @$pb.TagNumber(13)
  $core.bool hasMeasuredAtMs() => $_has(12);
  @$pb.TagNumber(13)
  void clearMeasuredAtMs() => $_clearField(13);

  /// A start_phase: the phase (empty with deload), or a deload now.
  @$pb.TagNumber(14)
  $core.String get phaseId => $_getSZ(13);
  @$pb.TagNumber(14)
  set phaseId($core.String value) => $_setString(13, value);
  @$pb.TagNumber(14)
  $core.bool hasPhaseId() => $_has(13);
  @$pb.TagNumber(14)
  void clearPhaseId() => $_clearField(14);

  @$pb.TagNumber(15)
  $core.bool get deload => $_getBF(14);
  @$pb.TagNumber(15)
  set deload($core.bool value) => $_setBool(14, value);
  @$pb.TagNumber(15)
  $core.bool hasDeload() => $_has(14);
  @$pb.TagNumber(15)
  void clearDeload() => $_clearField(15);

  /// A set_program: what changes in each workout from now on.
  @$pb.TagNumber(17)
  $pb.PbList<WorkoutLines> get inWorkouts => $_getList(15);

  /// An `exercise` step: one it makes or changes.
  @$pb.TagNumber(18)
  ExerciseEffect get exerciseEffect => $_getN(16);
  @$pb.TagNumber(18)
  set exerciseEffect(ExerciseEffect value) => $_setField(18, value);
  @$pb.TagNumber(18)
  $core.bool hasExerciseEffect() => $_has(16);
  @$pb.TagNumber(18)
  void clearExerciseEffect() => $_clearField(18);
  @$pb.TagNumber(18)
  ExerciseEffect ensureExerciseEffect() => $_ensure(16);

  /// A `muscle_groups` step: every group, before and after.
  @$pb.TagNumber(19)
  $pb.PbList<MuscleGroup> get groupsBefore => $_getList(17);

  @$pb.TagNumber(20)
  $pb.PbList<MuscleGroup> get groupsAfter => $_getList(18);

  /// Something to know of it, which doesn't stop it: `name_taken`, an
  /// exercise is called this already (`other`, its key). "" for nothing.
  @$pb.TagNumber(21)
  $core.String get caution => $_getSZ(19);
  @$pb.TagNumber(21)
  set caution($core.String value) => $_setString(19, value);
  @$pb.TagNumber(21)
  $core.bool hasCaution() => $_has(19);
  @$pb.TagNumber(21)
  void clearCaution() => $_clearField(21);

  @$pb.TagNumber(22)
  $core.String get other => $_getSZ(20);
  @$pb.TagNumber(22)
  set other($core.String value) => $_setString(20, value);
  @$pb.TagNumber(22)
  $core.bool hasOther() => $_has(20);
  @$pb.TagNumber(22)
  void clearOther() => $_clearField(22);
}

/// What becomes of one of the programme's workouts, in short lines.
class WorkoutLines extends $pb.GeneratedMessage {
  factory WorkoutLines({
    $core.String? name,
    $core.Iterable<$core.String>? lines,
  }) {
    final result = create();
    if (name != null) result.name = name;
    if (lines != null) result.lines.addAll(lines);
    return result;
  }

  WorkoutLines._();

  factory WorkoutLines.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WorkoutLines.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WorkoutLines',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'name')
    ..pPS(2, _omitFieldNames ? '' : 'lines')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutLines clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutLines copyWith(void Function(WorkoutLines) updates) =>
      super.copyWith((message) => updates(message as WorkoutLines))
          as WorkoutLines;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WorkoutLines create() => WorkoutLines._();
  @$core.override
  WorkoutLines createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WorkoutLines getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WorkoutLines>(create);
  static WorkoutLines? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get name => $_getSZ(0);
  @$pb.TagNumber(1)
  set name($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasName() => $_has(0);
  @$pb.TagNumber(1)
  void clearName() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<$core.String> get lines => $_getList(1);
}

class Change extends $pb.GeneratedMessage {
  factory Change({
    $core.String? id,
    $fixnum.Int64? atMs,
    $core.String? from,
    $core.String? fromName,
    $core.String? via,
    $core.String? note,
    $core.String? title,
    ChangeState? state,
    $fixnum.Int64? answeredAtMs,
    $core.String? problem,
    $core.bool? lapsed,
    $core.bool? programMoved,
    $core.Iterable<ChangeStep>? steps,
    $core.bool? nothingNew,
    $core.String? heldByPhase,
    $core.String? problemCode,
    $core.String? replacedBy,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (atMs != null) result.atMs = atMs;
    if (from != null) result.from = from;
    if (fromName != null) result.fromName = fromName;
    if (via != null) result.via = via;
    if (note != null) result.note = note;
    if (title != null) result.title = title;
    if (state != null) result.state = state;
    if (answeredAtMs != null) result.answeredAtMs = answeredAtMs;
    if (problem != null) result.problem = problem;
    if (lapsed != null) result.lapsed = lapsed;
    if (programMoved != null) result.programMoved = programMoved;
    if (steps != null) result.steps.addAll(steps);
    if (nothingNew != null) result.nothingNew = nothingNew;
    if (heldByPhase != null) result.heldByPhase = heldByPhase;
    if (problemCode != null) result.problemCode = problemCode;
    if (replacedBy != null) result.replacedBy = replacedBy;
    return result;
  }

  Change._();

  factory Change.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory Change.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Change',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aInt64(2, _omitFieldNames ? '' : 'atMs')
    ..aOS(3, _omitFieldNames ? '' : 'from')
    ..aOS(4, _omitFieldNames ? '' : 'fromName')
    ..aOS(5, _omitFieldNames ? '' : 'via')
    ..aOS(6, _omitFieldNames ? '' : 'note')
    ..aOS(7, _omitFieldNames ? '' : 'title')
    ..aE<ChangeState>(8, _omitFieldNames ? '' : 'state',
        enumValues: ChangeState.values)
    ..aInt64(9, _omitFieldNames ? '' : 'answeredAtMs')
    ..aOS(10, _omitFieldNames ? '' : 'problem')
    ..aOB(11, _omitFieldNames ? '' : 'lapsed')
    ..aOB(12, _omitFieldNames ? '' : 'programMoved')
    ..pPM<ChangeStep>(13, _omitFieldNames ? '' : 'steps',
        subBuilder: ChangeStep.create)
    ..aOB(14, _omitFieldNames ? '' : 'nothingNew')
    ..aOS(15, _omitFieldNames ? '' : 'heldByPhase')
    ..aOS(16, _omitFieldNames ? '' : 'problemCode')
    ..aOS(17, _omitFieldNames ? '' : 'replacedBy')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Change clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Change copyWith(void Function(Change) updates) =>
      super.copyWith((message) => updates(message as Change)) as Change;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static Change create() => Change._();
  @$core.override
  Change createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static Change getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<Change>(create);
  static Change? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $fixnum.Int64 get atMs => $_getI64(1);
  @$pb.TagNumber(2)
  set atMs($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasAtMs() => $_has(1);
  @$pb.TagNumber(2)
  void clearAtMs() => $_clearField(2);

  /// `person:<user id>`, and what to call them.
  @$pb.TagNumber(3)
  $core.String get from => $_getSZ(2);
  @$pb.TagNumber(3)
  set from($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasFrom() => $_has(2);
  @$pb.TagNumber(3)
  void clearFrom() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.String get fromName => $_getSZ(3);
  @$pb.TagNumber(4)
  set fromName($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasFromName() => $_has(3);
  @$pb.TagNumber(4)
  void clearFromName() => $_clearField(4);

  /// The assistant that made it, as it calls itself; empty: the person.
  @$pb.TagNumber(5)
  $core.String get via => $_getSZ(4);
  @$pb.TagNumber(5)
  set via($core.String value) => $_setString(4, value);
  @$pb.TagNumber(5)
  $core.bool hasVia() => $_has(4);
  @$pb.TagNumber(5)
  void clearVia() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.String get note => $_getSZ(5);
  @$pb.TagNumber(6)
  set note($core.String value) => $_setString(5, value);
  @$pb.TagNumber(6)
  $core.bool hasNote() => $_has(5);
  @$pb.TagNumber(6)
  void clearNote() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.String get title => $_getSZ(6);
  @$pb.TagNumber(7)
  set title($core.String value) => $_setString(6, value);
  @$pb.TagNumber(7)
  $core.bool hasTitle() => $_has(6);
  @$pb.TagNumber(7)
  void clearTitle() => $_clearField(7);

  @$pb.TagNumber(8)
  ChangeState get state => $_getN(7);
  @$pb.TagNumber(8)
  set state(ChangeState value) => $_setField(8, value);
  @$pb.TagNumber(8)
  $core.bool hasState() => $_has(7);
  @$pb.TagNumber(8)
  void clearState() => $_clearField(8);

  @$pb.TagNumber(9)
  $fixnum.Int64 get answeredAtMs => $_getI64(8);
  @$pb.TagNumber(9)
  set answeredAtMs($fixnum.Int64 value) => $_setInt64(8, value);
  @$pb.TagNumber(9)
  $core.bool hasAnsweredAtMs() => $_has(8);
  @$pb.TagNumber(9)
  void clearAnsweredAtMs() => $_clearField(9);

  /// Waiting, but it no longer applies to the account as it is now: why.
  /// Only declining is offered then.
  @$pb.TagNumber(10)
  $core.String get problem => $_getSZ(9);
  @$pb.TagNumber(10)
  set problem($core.String value) => $_setString(9, value);
  @$pb.TagNumber(10)
  $core.bool hasProblem() => $_has(9);
  @$pb.TagNumber(10)
  void clearProblem() => $_clearField(10);

  /// Of those: a change to a workout, whose moment has passed.
  @$pb.TagNumber(11)
  $core.bool get lapsed => $_getBF(10);
  @$pb.TagNumber(11)
  set lapsed($core.bool value) => $_setBool(10, value);
  @$pb.TagNumber(11)
  $core.bool hasLapsed() => $_has(10);
  @$pb.TagNumber(11)
  void clearLapsed() => $_clearField(11);

  /// It sets a whole programme, and theirs has changed since it was made.
  @$pb.TagNumber(12)
  $core.bool get programMoved => $_getBF(11);
  @$pb.TagNumber(12)
  set programMoved($core.bool value) => $_setBool(11, value);
  @$pb.TagNumber(12)
  $core.bool hasProgramMoved() => $_has(11);
  @$pb.TagNumber(12)
  void clearProgramMoved() => $_clearField(12);

  @$pb.TagNumber(13)
  $pb.PbList<ChangeStep> get steps => $_getList(12);

  /// Waiting, and it sets the programme, but the workouts to come would stay
  /// as they are; held_by_phase: the name of the phase running, when its
  /// settings winning over the lifts' own is why.
  @$pb.TagNumber(14)
  $core.bool get nothingNew => $_getBF(13);
  @$pb.TagNumber(14)
  set nothingNew($core.bool value) => $_setBool(13, value);
  @$pb.TagNumber(14)
  $core.bool hasNothingNew() => $_has(13);
  @$pb.TagNumber(14)
  void clearNothingNew() => $_clearField(14);

  @$pb.TagNumber(15)
  $core.String get heldByPhase => $_getSZ(14);
  @$pb.TagNumber(15)
  set heldByPhase($core.String value) => $_setString(14, value);
  @$pb.TagNumber(15)
  $core.bool hasHeldByPhase() => $_has(14);
  @$pb.TagNumber(15)
  void clearHeldByPhase() => $_clearField(15);

  /// What `problem` is, for the app to say in its own words: `gone` (what it
  /// changes isn't there any more), `name_taken` (a muscle group is called
  /// that), `old_muscles` (it changes a muscle as they were before small ones
  /// were counted), or "" (only `problem` says).
  @$pb.TagNumber(16)
  $core.String get problemCode => $_getSZ(15);
  @$pb.TagNumber(16)
  set problemCode($core.String value) => $_setString(15, value);
  @$pb.TagNumber(16)
  $core.bool hasProblemCode() => $_has(15);
  @$pb.TagNumber(16)
  void clearProblemCode() => $_clearField(16);

  /// Withdrawn: the change that took its place, if one did.
  @$pb.TagNumber(17)
  $core.String get replacedBy => $_getSZ(16);
  @$pb.TagNumber(17)
  set replacedBy($core.String value) => $_setString(16, value);
  @$pb.TagNumber(17)
  $core.bool hasReplacedBy() => $_has(16);
  @$pb.TagNumber(17)
  void clearReplacedBy() => $_clearField(17);
}

class GetChangesRequest extends $pb.GeneratedMessage {
  factory GetChangesRequest() => create();

  GetChangesRequest._();

  factory GetChangesRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetChangesRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetChangesRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetChangesRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetChangesRequest copyWith(void Function(GetChangesRequest) updates) =>
      super.copyWith((message) => updates(message as GetChangesRequest))
          as GetChangesRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetChangesRequest create() => GetChangesRequest._();
  @$core.override
  GetChangesRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetChangesRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetChangesRequest>(create);
  static GetChangesRequest? _defaultInstance;
}

class GetChangesResponse extends $pb.GeneratedMessage {
  factory GetChangesResponse({
    $core.Iterable<Change>? changes,
    $core.int? pending,
  }) {
    final result = create();
    if (changes != null) result.changes.addAll(changes);
    if (pending != null) result.pending = pending;
    return result;
  }

  GetChangesResponse._();

  factory GetChangesResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetChangesResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetChangesResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<Change>(1, _omitFieldNames ? '' : 'changes',
        subBuilder: Change.create)
    ..aI(2, _omitFieldNames ? '' : 'pending')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetChangesResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetChangesResponse copyWith(void Function(GetChangesResponse) updates) =>
      super.copyWith((message) => updates(message as GetChangesResponse))
          as GetChangesResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetChangesResponse create() => GetChangesResponse._();
  @$core.override
  GetChangesResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetChangesResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetChangesResponse>(create);
  static GetChangesResponse? _defaultInstance;

  /// Waiting first (oldest first), then the answered, newest first.
  @$pb.TagNumber(1)
  $pb.PbList<Change> get changes => $_getList(0);

  @$pb.TagNumber(2)
  $core.int get pending => $_getIZ(1);
  @$pb.TagNumber(2)
  set pending($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasPending() => $_has(1);
  @$pb.TagNumber(2)
  void clearPending() => $_clearField(2);
}

/// Accept (all of it recorded, as if the person had done it, or none) or
/// decline.
class AnswerChangeRequest extends $pb.GeneratedMessage {
  factory AnswerChangeRequest({
    $core.String? changeId,
    $core.bool? accept,
    $core.Iterable<$core.String>? changeIds,
  }) {
    final result = create();
    if (changeId != null) result.changeId = changeId;
    if (accept != null) result.accept = accept;
    if (changeIds != null) result.changeIds.addAll(changeIds);
    return result;
  }

  AnswerChangeRequest._();

  factory AnswerChangeRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory AnswerChangeRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'AnswerChangeRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'changeId')
    ..aOB(2, _omitFieldNames ? '' : 'accept')
    ..pPS(3, _omitFieldNames ? '' : 'changeIds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AnswerChangeRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AnswerChangeRequest copyWith(void Function(AnswerChangeRequest) updates) =>
      super.copyWith((message) => updates(message as AnswerChangeRequest))
          as AnswerChangeRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static AnswerChangeRequest create() => AnswerChangeRequest._();
  @$core.override
  AnswerChangeRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static AnswerChangeRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<AnswerChangeRequest>(create);
  static AnswerChangeRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get changeId => $_getSZ(0);
  @$pb.TagNumber(1)
  set changeId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasChangeId() => $_has(0);
  @$pb.TagNumber(1)
  void clearChangeId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.bool get accept => $_getBF(1);
  @$pb.TagNumber(2)
  set accept($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasAccept() => $_has(1);
  @$pb.TagNumber(2)
  void clearAccept() => $_clearField(2);

  /// Several answered together, instead of change_id, in order, each on its
  /// own.
  @$pb.TagNumber(3)
  $pb.PbList<$core.String> get changeIds => $_getList(2);
}

class AnswerChangeResponse extends $pb.GeneratedMessage {
  factory AnswerChangeResponse({
    $core.String? problem,
  }) {
    final result = create();
    if (problem != null) result.problem = problem;
    return result;
  }

  AnswerChangeResponse._();

  factory AnswerChangeResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory AnswerChangeResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'AnswerChangeResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'problem')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AnswerChangeResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AnswerChangeResponse copyWith(void Function(AnswerChangeResponse) updates) =>
      super.copyWith((message) => updates(message as AnswerChangeResponse))
          as AnswerChangeResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static AnswerChangeResponse create() => AnswerChangeResponse._();
  @$core.override
  AnswerChangeResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static AnswerChangeResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<AnswerChangeResponse>(create);
  static AnswerChangeResponse? _defaultInstance;

  /// Why accepting one didn't apply (the first, of several): nothing of it
  /// was recorded, and it goes on waiting.
  @$pb.TagNumber(1)
  $core.String get problem => $_getSZ(0);
  @$pb.TagNumber(1)
  set problem($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasProblem() => $_has(0);
  @$pb.TagNumber(1)
  void clearProblem() => $_clearField(1);
}

/// One earlier program's document (from GetProgramResponse.history), or with
/// no id the one in use: what it holds itself, to read. To edit, it is
/// GetProgramResponse.program_json.
class GetProgramVersionRequest extends $pb.GeneratedMessage {
  factory GetProgramVersionRequest({
    $core.String? id,
  }) {
    final result = create();
    if (id != null) result.id = id;
    return result;
  }

  GetProgramVersionRequest._();

  factory GetProgramVersionRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetProgramVersionRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetProgramVersionRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetProgramVersionRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetProgramVersionRequest copyWith(
          void Function(GetProgramVersionRequest) updates) =>
      super.copyWith((message) => updates(message as GetProgramVersionRequest))
          as GetProgramVersionRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetProgramVersionRequest create() => GetProgramVersionRequest._();
  @$core.override
  GetProgramVersionRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetProgramVersionRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetProgramVersionRequest>(create);
  static GetProgramVersionRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);
}

class GetProgramVersionResponse extends $pb.GeneratedMessage {
  factory GetProgramVersionResponse({
    ProgramSummary? summary,
    $core.String? programJson,
  }) {
    final result = create();
    if (summary != null) result.summary = summary;
    if (programJson != null) result.programJson = programJson;
    return result;
  }

  GetProgramVersionResponse._();

  factory GetProgramVersionResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetProgramVersionResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetProgramVersionResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<ProgramSummary>(1, _omitFieldNames ? '' : 'summary',
        subBuilder: ProgramSummary.create)
    ..aOS(2, _omitFieldNames ? '' : 'programJson')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetProgramVersionResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetProgramVersionResponse copyWith(
          void Function(GetProgramVersionResponse) updates) =>
      super.copyWith((message) => updates(message as GetProgramVersionResponse))
          as GetProgramVersionResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetProgramVersionResponse create() => GetProgramVersionResponse._();
  @$core.override
  GetProgramVersionResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetProgramVersionResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetProgramVersionResponse>(create);
  static GetProgramVersionResponse? _defaultInstance;

  @$pb.TagNumber(1)
  ProgramSummary get summary => $_getN(0);
  @$pb.TagNumber(1)
  set summary(ProgramSummary value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasSummary() => $_has(0);
  @$pb.TagNumber(1)
  void clearSummary() => $_clearField(1);
  @$pb.TagNumber(1)
  ProgramSummary ensureSummary() => $_ensure(0);

  @$pb.TagNumber(2)
  $core.String get programJson => $_getSZ(1);
  @$pb.TagNumber(2)
  set programJson($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasProgramJson() => $_has(1);
  @$pb.TagNumber(2)
  void clearProgramJson() => $_clearField(2);
}

/// Something wrong with a draft. A program with any `error` is refused;
/// warnings are only said.
class ProgramProblem extends $pb.GeneratedMessage {
  factory ProgramProblem({
    $core.String? path,
    $core.String? message,
    $core.bool? error,
  }) {
    final result = create();
    if (path != null) result.path = path;
    if (message != null) result.message = message;
    if (error != null) result.error = error;
    return result;
  }

  ProgramProblem._();

  factory ProgramProblem.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ProgramProblem.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ProgramProblem',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'path')
    ..aOS(2, _omitFieldNames ? '' : 'message')
    ..aOB(3, _omitFieldNames ? '' : 'error')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProgramProblem clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ProgramProblem copyWith(void Function(ProgramProblem) updates) =>
      super.copyWith((message) => updates(message as ProgramProblem))
          as ProgramProblem;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ProgramProblem create() => ProgramProblem._();
  @$core.override
  ProgramProblem createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ProgramProblem getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ProgramProblem>(create);
  static ProgramProblem? _defaultInstance;

  /// Where: `progressions.squat_lp.reps`, `exercises[3].muscles`.
  @$pb.TagNumber(1)
  $core.String get path => $_getSZ(0);
  @$pb.TagNumber(1)
  set path($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasPath() => $_has(0);
  @$pb.TagNumber(1)
  void clearPath() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get message => $_getSZ(1);
  @$pb.TagNumber(2)
  set message($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasMessage() => $_has(1);
  @$pb.TagNumber(2)
  void clearMessage() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.bool get error => $_getBF(2);
  @$pb.TagNumber(3)
  set error($core.bool value) => $_setBool(2, value);
  @$pb.TagNumber(3)
  $core.bool hasError() => $_has(2);
  @$pb.TagNumber(3)
  void clearError() => $_clearField(3);
}

class ValidateProgramRequest extends $pb.GeneratedMessage {
  factory ValidateProgramRequest({
    $core.String? programJson,
  }) {
    final result = create();
    if (programJson != null) result.programJson = programJson;
    return result;
  }

  ValidateProgramRequest._();

  factory ValidateProgramRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ValidateProgramRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ValidateProgramRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'programJson')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ValidateProgramRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ValidateProgramRequest copyWith(
          void Function(ValidateProgramRequest) updates) =>
      super.copyWith((message) => updates(message as ValidateProgramRequest))
          as ValidateProgramRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ValidateProgramRequest create() => ValidateProgramRequest._();
  @$core.override
  ValidateProgramRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ValidateProgramRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ValidateProgramRequest>(create);
  static ValidateProgramRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get programJson => $_getSZ(0);
  @$pb.TagNumber(1)
  set programJson($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasProgramJson() => $_has(0);
  @$pb.TagNumber(1)
  void clearProgramJson() => $_clearField(1);
}

class ValidateProgramResponse extends $pb.GeneratedMessage {
  factory ValidateProgramResponse({
    $core.Iterable<ProgramProblem>? problems,
  }) {
    final result = create();
    if (problems != null) result.problems.addAll(problems);
    return result;
  }

  ValidateProgramResponse._();

  factory ValidateProgramResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ValidateProgramResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ValidateProgramResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<ProgramProblem>(1, _omitFieldNames ? '' : 'problems',
        subBuilder: ProgramProblem.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ValidateProgramResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ValidateProgramResponse copyWith(
          void Function(ValidateProgramResponse) updates) =>
      super.copyWith((message) => updates(message as ValidateProgramResponse))
          as ValidateProgramResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ValidateProgramResponse create() => ValidateProgramResponse._();
  @$core.override
  ValidateProgramResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ValidateProgramResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ValidateProgramResponse>(create);
  static ValidateProgramResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<ProgramProblem> get problems => $_getList(0);
}

/// Replaces the program. Refused, nothing recorded, when it has errors.
class SetProgramRequest extends $pb.GeneratedMessage {
  factory SetProgramRequest({
    $core.String? programJson,
    $core.String? note,
    $core.String? author,
    $core.int? utcOffsetSeconds,
  }) {
    final result = create();
    if (programJson != null) result.programJson = programJson;
    if (note != null) result.note = note;
    if (author != null) result.author = author;
    if (utcOffsetSeconds != null) result.utcOffsetSeconds = utcOffsetSeconds;
    return result;
  }

  SetProgramRequest._();

  factory SetProgramRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SetProgramRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SetProgramRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'programJson')
    ..aOS(2, _omitFieldNames ? '' : 'note')
    ..aOS(3, _omitFieldNames ? '' : 'author')
    ..aI(4, _omitFieldNames ? '' : 'utcOffsetSeconds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetProgramRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetProgramRequest copyWith(void Function(SetProgramRequest) updates) =>
      super.copyWith((message) => updates(message as SetProgramRequest))
          as SetProgramRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SetProgramRequest create() => SetProgramRequest._();
  @$core.override
  SetProgramRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SetProgramRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SetProgramRequest>(create);
  static SetProgramRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get programJson => $_getSZ(0);
  @$pb.TagNumber(1)
  set programJson($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasProgramJson() => $_has(0);
  @$pb.TagNumber(1)
  void clearProgramJson() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get note => $_getSZ(1);
  @$pb.TagNumber(2)
  set note($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasNote() => $_has(1);
  @$pb.TagNumber(2)
  void clearNote() => $_clearField(2);

  /// Set by the host, not the caller: "app" on the phone, "mcp:<client>"
  /// from an assistant.
  @$pb.TagNumber(3)
  $core.String get author => $_getSZ(2);
  @$pb.TagNumber(3)
  set author($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasAuthor() => $_has(2);
  @$pb.TagNumber(3)
  void clearAuthor() => $_clearField(3);

  /// The phone's, east of UTC: a programme that gains phases starts them
  /// now, counting weeks in it. Unset (an assistant): the last phases'
  /// offset.
  @$pb.TagNumber(4)
  $core.int get utcOffsetSeconds => $_getIZ(3);
  @$pb.TagNumber(4)
  set utcOffsetSeconds($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasUtcOffsetSeconds() => $_has(3);
  @$pb.TagNumber(4)
  void clearUtcOffsetSeconds() => $_clearField(4);
}

class SetProgramResponse extends $pb.GeneratedMessage {
  factory SetProgramResponse({
    $core.Iterable<ProgramProblem>? problems,
    ProgramSummary? summary,
  }) {
    final result = create();
    if (problems != null) result.problems.addAll(problems);
    if (summary != null) result.summary = summary;
    return result;
  }

  SetProgramResponse._();

  factory SetProgramResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SetProgramResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SetProgramResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<ProgramProblem>(1, _omitFieldNames ? '' : 'problems',
        subBuilder: ProgramProblem.create)
    ..aOM<ProgramSummary>(2, _omitFieldNames ? '' : 'summary',
        subBuilder: ProgramSummary.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetProgramResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetProgramResponse copyWith(void Function(SetProgramResponse) updates) =>
      super.copyWith((message) => updates(message as SetProgramResponse))
          as SetProgramResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SetProgramResponse create() => SetProgramResponse._();
  @$core.override
  SetProgramResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SetProgramResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SetProgramResponse>(create);
  static SetProgramResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<ProgramProblem> get problems => $_getList(0);

  @$pb.TagNumber(2)
  ProgramSummary get summary => $_getN(1);
  @$pb.TagNumber(2)
  set summary(ProgramSummary value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasSummary() => $_has(1);
  @$pb.TagNumber(2)
  void clearSummary() => $_clearField(2);
  @$pb.TagNumber(2)
  ProgramSummary ensureSummary() => $_ensure(1);
}

/// Back to the built-in rules, or an earlier program's, the workouts as
/// they are now kept.
class ResetProgramRequest extends $pb.GeneratedMessage {
  factory ResetProgramRequest({
    $core.String? to,
  }) {
    final result = create();
    if (to != null) result.to = to;
    return result;
  }

  ResetProgramRequest._();

  factory ResetProgramRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ResetProgramRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ResetProgramRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'to')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ResetProgramRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ResetProgramRequest copyWith(void Function(ResetProgramRequest) updates) =>
      super.copyWith((message) => updates(message as ResetProgramRequest))
          as ResetProgramRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ResetProgramRequest create() => ResetProgramRequest._();
  @$core.override
  ResetProgramRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ResetProgramRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ResetProgramRequest>(create);
  static ResetProgramRequest? _defaultInstance;

  /// An earlier program's id (from GetProgramResponse.history); empty for
  /// the built-in rules.
  @$pb.TagNumber(1)
  $core.String get to => $_getSZ(0);
  @$pb.TagNumber(1)
  set to($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasTo() => $_has(0);
  @$pb.TagNumber(1)
  void clearTo() => $_clearField(1);
}

class ResetProgramResponse extends $pb.GeneratedMessage {
  factory ResetProgramResponse({
    ProgramSummary? summary,
  }) {
    final result = create();
    if (summary != null) result.summary = summary;
    return result;
  }

  ResetProgramResponse._();

  factory ResetProgramResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ResetProgramResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ResetProgramResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<ProgramSummary>(1, _omitFieldNames ? '' : 'summary',
        subBuilder: ProgramSummary.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ResetProgramResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ResetProgramResponse copyWith(void Function(ResetProgramResponse) updates) =>
      super.copyWith((message) => updates(message as ResetProgramResponse))
          as ResetProgramResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ResetProgramResponse create() => ResetProgramResponse._();
  @$core.override
  ResetProgramResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ResetProgramResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ResetProgramResponse>(create);
  static ResetProgramResponse? _defaultInstance;

  @$pb.TagNumber(1)
  ProgramSummary get summary => $_getN(0);
  @$pb.TagNumber(1)
  set summary(ProgramSummary value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasSummary() => $_has(0);
  @$pb.TagNumber(1)
  void clearSummary() => $_clearField(1);
  @$pb.TagNumber(1)
  ProgramSummary ensureSummary() => $_ensure(0);
}

/// A draft run without being set. Over the history: each finished
/// workout's lifts planned by the draft as of just before it, beside what
/// was planned and done. Forward: `sessions` workouts from now, the
/// rotation's in turn (or `template_id`'s every time), `every_days` apart,
/// each done as `effort` says, through the same API the app uses.
class SimulateProgramRequest extends $pb.GeneratedMessage {
  factory SimulateProgramRequest({
    $core.String? programJson,
    $core.int? sessions,
    $core.int? everyDays,
    SimulatedEffort? effort,
    $core.int? missEvery,
    $core.String? templateId,
    $core.int? history,
    $core.Iterable<$core.String>? exercises,
  }) {
    final result = create();
    if (programJson != null) result.programJson = programJson;
    if (sessions != null) result.sessions = sessions;
    if (everyDays != null) result.everyDays = everyDays;
    if (effort != null) result.effort = effort;
    if (missEvery != null) result.missEvery = missEvery;
    if (templateId != null) result.templateId = templateId;
    if (history != null) result.history = history;
    if (exercises != null) result.exercises.addAll(exercises);
    return result;
  }

  SimulateProgramRequest._();

  factory SimulateProgramRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SimulateProgramRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SimulateProgramRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'programJson')
    ..aI(2, _omitFieldNames ? '' : 'sessions')
    ..aI(3, _omitFieldNames ? '' : 'everyDays')
    ..aE<SimulatedEffort>(4, _omitFieldNames ? '' : 'effort',
        enumValues: SimulatedEffort.values)
    ..aI(5, _omitFieldNames ? '' : 'missEvery')
    ..aOS(6, _omitFieldNames ? '' : 'templateId')
    ..aI(8, _omitFieldNames ? '' : 'history')
    ..pPS(9, _omitFieldNames ? '' : 'exercises')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SimulateProgramRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SimulateProgramRequest copyWith(
          void Function(SimulateProgramRequest) updates) =>
      super.copyWith((message) => updates(message as SimulateProgramRequest))
          as SimulateProgramRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SimulateProgramRequest create() => SimulateProgramRequest._();
  @$core.override
  SimulateProgramRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SimulateProgramRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SimulateProgramRequest>(create);
  static SimulateProgramRequest? _defaultInstance;

  /// Empty: the current program.
  @$pb.TagNumber(1)
  $core.String get programJson => $_getSZ(0);
  @$pb.TagNumber(1)
  set programJson($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasProgramJson() => $_has(0);
  @$pb.TagNumber(1)
  void clearProgramJson() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get sessions => $_getIZ(1);
  @$pb.TagNumber(2)
  set sessions($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSessions() => $_has(1);
  @$pb.TagNumber(2)
  void clearSessions() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get everyDays => $_getIZ(2);
  @$pb.TagNumber(3)
  set everyDays($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasEveryDays() => $_has(2);
  @$pb.TagNumber(3)
  void clearEveryDays() => $_clearField(3);

  @$pb.TagNumber(4)
  SimulatedEffort get effort => $_getN(3);
  @$pb.TagNumber(4)
  set effort(SimulatedEffort value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasEffort() => $_has(3);
  @$pb.TagNumber(4)
  void clearEffort() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get missEvery => $_getIZ(4);
  @$pb.TagNumber(5)
  set missEvery($core.int value) => $_setSignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasMissEvery() => $_has(4);
  @$pb.TagNumber(5)
  void clearMissEvery() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.String get templateId => $_getSZ(5);
  @$pb.TagNumber(6)
  set templateId($core.String value) => $_setString(5, value);
  @$pb.TagNumber(6)
  $core.bool hasTemplateId() => $_has(5);
  @$pb.TagNumber(6)
  void clearTemplateId() => $_clearField(6);

  /// At most this many past workouts, newest kept; 0 = none.
  @$pb.TagNumber(8)
  $core.int get history => $_getIZ(6);
  @$pb.TagNumber(8)
  set history($core.int value) => $_setSignedInt32(6, value);
  @$pb.TagNumber(8)
  $core.bool hasHistory() => $_has(6);
  @$pb.TagNumber(8)
  void clearHistory() => $_clearField(8);

  /// Forward, these lifts in this order every time instead of a workout.
  /// With neither this nor template_id, and no workout in the program, the
  /// lifts of the last finished workout.
  @$pb.TagNumber(9)
  $pb.PbList<$core.String> get exercises => $_getList(7);
}

class SimulatedLift extends $pb.GeneratedMessage {
  factory SimulatedLift({
    $core.String? exercise,
    ExerciseDecision? decision,
    ExerciseDecision? recorded,
    $core.double? doneWeight,
    $core.int? doneReps,
    $core.bool? hit,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    if (decision != null) result.decision = decision;
    if (recorded != null) result.recorded = recorded;
    if (doneWeight != null) result.doneWeight = doneWeight;
    if (doneReps != null) result.doneReps = doneReps;
    if (hit != null) result.hit = hit;
    return result;
  }

  SimulatedLift._();

  factory SimulatedLift.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SimulatedLift.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SimulatedLift',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'exercise')
    ..aOM<ExerciseDecision>(2, _omitFieldNames ? '' : 'decision',
        subBuilder: ExerciseDecision.create)
    ..aOM<ExerciseDecision>(3, _omitFieldNames ? '' : 'recorded',
        subBuilder: ExerciseDecision.create)
    ..aD(4, _omitFieldNames ? '' : 'doneWeight', fieldType: $pb.PbFieldType.OF)
    ..aI(5, _omitFieldNames ? '' : 'doneReps')
    ..aOB(6, _omitFieldNames ? '' : 'hit')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SimulatedLift clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SimulatedLift copyWith(void Function(SimulatedLift) updates) =>
      super.copyWith((message) => updates(message as SimulatedLift))
          as SimulatedLift;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SimulatedLift create() => SimulatedLift._();
  @$core.override
  SimulatedLift createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SimulatedLift getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SimulatedLift>(create);
  static SimulatedLift? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get exercise => $_getSZ(0);
  @$pb.TagNumber(1)
  set exercise($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasExercise() => $_has(0);
  @$pb.TagNumber(1)
  void clearExercise() => $_clearField(1);

  /// As the draft plans it.
  @$pb.TagNumber(2)
  ExerciseDecision get decision => $_getN(1);
  @$pb.TagNumber(2)
  set decision(ExerciseDecision value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasDecision() => $_has(1);
  @$pb.TagNumber(2)
  void clearDecision() => $_clearField(2);
  @$pb.TagNumber(2)
  ExerciseDecision ensureDecision() => $_ensure(1);

  /// History: the decision recorded then, and the heaviest working set done
  /// (weight lb, reps). Forward: unset, and what the effort did.
  @$pb.TagNumber(3)
  ExerciseDecision get recorded => $_getN(2);
  @$pb.TagNumber(3)
  set recorded(ExerciseDecision value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasRecorded() => $_has(2);
  @$pb.TagNumber(3)
  void clearRecorded() => $_clearField(3);
  @$pb.TagNumber(3)
  ExerciseDecision ensureRecorded() => $_ensure(2);

  @$pb.TagNumber(4)
  $core.double get doneWeight => $_getN(3);
  @$pb.TagNumber(4)
  set doneWeight($core.double value) => $_setFloat(3, value);
  @$pb.TagNumber(4)
  $core.bool hasDoneWeight() => $_has(3);
  @$pb.TagNumber(4)
  void clearDoneWeight() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get doneReps => $_getIZ(4);
  @$pb.TagNumber(5)
  set doneReps($core.int value) => $_setSignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasDoneReps() => $_has(4);
  @$pb.TagNumber(5)
  void clearDoneReps() => $_clearField(5);

  /// Every rep of every working set.
  @$pb.TagNumber(6)
  $core.bool get hit => $_getBF(5);
  @$pb.TagNumber(6)
  set hit($core.bool value) => $_setBool(5, value);
  @$pb.TagNumber(6)
  $core.bool hasHit() => $_has(5);
  @$pb.TagNumber(6)
  void clearHit() => $_clearField(6);
}

class SimulatedWorkout extends $pb.GeneratedMessage {
  factory SimulatedWorkout({
    $fixnum.Int64? atMs,
    $core.String? templateId,
    $core.String? name,
    $core.bool? past,
    $core.Iterable<SimulatedLift>? lifts,
  }) {
    final result = create();
    if (atMs != null) result.atMs = atMs;
    if (templateId != null) result.templateId = templateId;
    if (name != null) result.name = name;
    if (past != null) result.past = past;
    if (lifts != null) result.lifts.addAll(lifts);
    return result;
  }

  SimulatedWorkout._();

  factory SimulatedWorkout.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SimulatedWorkout.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SimulatedWorkout',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aInt64(1, _omitFieldNames ? '' : 'atMs')
    ..aOS(2, _omitFieldNames ? '' : 'templateId')
    ..aOS(3, _omitFieldNames ? '' : 'name')
    ..aOB(4, _omitFieldNames ? '' : 'past')
    ..pPM<SimulatedLift>(5, _omitFieldNames ? '' : 'lifts',
        subBuilder: SimulatedLift.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SimulatedWorkout clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SimulatedWorkout copyWith(void Function(SimulatedWorkout) updates) =>
      super.copyWith((message) => updates(message as SimulatedWorkout))
          as SimulatedWorkout;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SimulatedWorkout create() => SimulatedWorkout._();
  @$core.override
  SimulatedWorkout createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SimulatedWorkout getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SimulatedWorkout>(create);
  static SimulatedWorkout? _defaultInstance;

  @$pb.TagNumber(1)
  $fixnum.Int64 get atMs => $_getI64(0);
  @$pb.TagNumber(1)
  set atMs($fixnum.Int64 value) => $_setInt64(0, value);
  @$pb.TagNumber(1)
  $core.bool hasAtMs() => $_has(0);
  @$pb.TagNumber(1)
  void clearAtMs() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get templateId => $_getSZ(1);
  @$pb.TagNumber(2)
  set templateId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasTemplateId() => $_has(1);
  @$pb.TagNumber(2)
  void clearTemplateId() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get name => $_getSZ(2);
  @$pb.TagNumber(3)
  set name($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasName() => $_has(2);
  @$pb.TagNumber(3)
  void clearName() => $_clearField(3);

  /// From history (true) or projected forward.
  @$pb.TagNumber(4)
  $core.bool get past => $_getBF(3);
  @$pb.TagNumber(4)
  set past($core.bool value) => $_setBool(3, value);
  @$pb.TagNumber(4)
  $core.bool hasPast() => $_has(3);
  @$pb.TagNumber(4)
  void clearPast() => $_clearField(4);

  @$pb.TagNumber(5)
  $pb.PbList<SimulatedLift> get lifts => $_getList(4);
}

class SimulateProgramResponse extends $pb.GeneratedMessage {
  factory SimulateProgramResponse({
    $core.Iterable<ProgramProblem>? problems,
    $core.Iterable<SimulatedWorkout>? workouts,
  }) {
    final result = create();
    if (problems != null) result.problems.addAll(problems);
    if (workouts != null) result.workouts.addAll(workouts);
    return result;
  }

  SimulateProgramResponse._();

  factory SimulateProgramResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SimulateProgramResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SimulateProgramResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<ProgramProblem>(1, _omitFieldNames ? '' : 'problems',
        subBuilder: ProgramProblem.create)
    ..pPM<SimulatedWorkout>(2, _omitFieldNames ? '' : 'workouts',
        subBuilder: SimulatedWorkout.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SimulateProgramResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SimulateProgramResponse copyWith(
          void Function(SimulateProgramResponse) updates) =>
      super.copyWith((message) => updates(message as SimulateProgramResponse))
          as SimulateProgramResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SimulateProgramResponse create() => SimulateProgramResponse._();
  @$core.override
  SimulateProgramResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SimulateProgramResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SimulateProgramResponse>(create);
  static SimulateProgramResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<ProgramProblem> get problems => $_getList(0);

  @$pb.TagNumber(2)
  $pb.PbList<SimulatedWorkout> get workouts => $_getList(1);
}

/// An exercise as every screen shows it, from the program.
class ExerciseInfo extends $pb.GeneratedMessage {
  factory ExerciseInfo({
    $core.String? key,
    $core.String? name,
    $core.String? shortName,
    EquipmentKind? equipment,
    $core.String? description,
    $core.Iterable<MuscleWeight>? weights,
    Measure? measure,
    $core.bool? perSide,
    $core.bool? builtin,
    $core.bool? oneDumbbell,
    $core.bool? unsorted,
    $core.String? form,
    $core.String? easier,
    $core.String? harder,
    $core.Iterable<MuscleWeight>? trains,
    $core.String? variationOf,
    $core.int? variations,
    $core.Iterable<$core.String>? changed,
    $fixnum.Int64? lastDoneMs,
    $core.bool? removable,
    $core.String? twin,
    $core.Iterable<$core.String>? mayBe,
    EquipmentKind? shownAs,
  }) {
    final result = create();
    if (key != null) result.key = key;
    if (name != null) result.name = name;
    if (shortName != null) result.shortName = shortName;
    if (equipment != null) result.equipment = equipment;
    if (description != null) result.description = description;
    if (weights != null) result.weights.addAll(weights);
    if (measure != null) result.measure = measure;
    if (perSide != null) result.perSide = perSide;
    if (builtin != null) result.builtin = builtin;
    if (oneDumbbell != null) result.oneDumbbell = oneDumbbell;
    if (unsorted != null) result.unsorted = unsorted;
    if (form != null) result.form = form;
    if (easier != null) result.easier = easier;
    if (harder != null) result.harder = harder;
    if (trains != null) result.trains.addAll(trains);
    if (variationOf != null) result.variationOf = variationOf;
    if (variations != null) result.variations = variations;
    if (changed != null) result.changed.addAll(changed);
    if (lastDoneMs != null) result.lastDoneMs = lastDoneMs;
    if (removable != null) result.removable = removable;
    if (twin != null) result.twin = twin;
    if (mayBe != null) result.mayBe.addAll(mayBe);
    if (shownAs != null) result.shownAs = shownAs;
    return result;
  }

  ExerciseInfo._();

  factory ExerciseInfo.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ExerciseInfo.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ExerciseInfo',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'key')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aOS(3, _omitFieldNames ? '' : 'shortName')
    ..aE<EquipmentKind>(4, _omitFieldNames ? '' : 'equipment',
        enumValues: EquipmentKind.values)
    ..aOS(6, _omitFieldNames ? '' : 'description')
    ..pPM<MuscleWeight>(9, _omitFieldNames ? '' : 'weights',
        subBuilder: MuscleWeight.create)
    ..aE<Measure>(10, _omitFieldNames ? '' : 'measure',
        enumValues: Measure.values)
    ..aOB(11, _omitFieldNames ? '' : 'perSide')
    ..aOB(12, _omitFieldNames ? '' : 'builtin')
    ..aOB(14, _omitFieldNames ? '' : 'oneDumbbell')
    ..aOB(15, _omitFieldNames ? '' : 'unsorted')
    ..aOS(16, _omitFieldNames ? '' : 'form')
    ..aOS(17, _omitFieldNames ? '' : 'easier')
    ..aOS(18, _omitFieldNames ? '' : 'harder')
    ..pPM<MuscleWeight>(19, _omitFieldNames ? '' : 'trains',
        subBuilder: MuscleWeight.create)
    ..aOS(20, _omitFieldNames ? '' : 'variationOf')
    ..aI(21, _omitFieldNames ? '' : 'variations')
    ..pPS(22, _omitFieldNames ? '' : 'changed')
    ..aInt64(23, _omitFieldNames ? '' : 'lastDoneMs')
    ..aOB(24, _omitFieldNames ? '' : 'removable')
    ..aOS(25, _omitFieldNames ? '' : 'twin')
    ..pPS(26, _omitFieldNames ? '' : 'mayBe')
    ..aE<EquipmentKind>(27, _omitFieldNames ? '' : 'shownAs',
        enumValues: EquipmentKind.values)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseInfo clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseInfo copyWith(void Function(ExerciseInfo) updates) =>
      super.copyWith((message) => updates(message as ExerciseInfo))
          as ExerciseInfo;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ExerciseInfo create() => ExerciseInfo._();
  @$core.override
  ExerciseInfo createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ExerciseInfo getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ExerciseInfo>(create);
  static ExerciseInfo? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get key => $_getSZ(0);
  @$pb.TagNumber(1)
  set key($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasKey() => $_has(0);
  @$pb.TagNumber(1)
  void clearKey() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get shortName => $_getSZ(2);
  @$pb.TagNumber(3)
  set shortName($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasShortName() => $_has(2);
  @$pb.TagNumber(3)
  void clearShortName() => $_clearField(3);

  @$pb.TagNumber(4)
  EquipmentKind get equipment => $_getN(3);
  @$pb.TagNumber(4)
  set equipment(EquipmentKind value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasEquipment() => $_has(3);
  @$pb.TagNumber(4)
  void clearEquipment() => $_clearField(4);

  @$pb.TagNumber(6)
  $core.String get description => $_getSZ(4);
  @$pb.TagNumber(6)
  set description($core.String value) => $_setString(4, value);
  @$pb.TagNumber(6)
  $core.bool hasDescription() => $_has(4);
  @$pb.TagNumber(6)
  void clearDescription() => $_clearField(6);

  /// What one working set counts for each muscle it trains, most first.
  @$pb.TagNumber(9)
  $pb.PbList<MuscleWeight> get weights => $_getList(5);

  @$pb.TagNumber(10)
  Measure get measure => $_getN(6);
  @$pb.TagNumber(10)
  set measure(Measure value) => $_setField(10, value);
  @$pb.TagNumber(10)
  $core.bool hasMeasure() => $_has(6);
  @$pb.TagNumber(10)
  void clearMeasure() => $_clearField(10);

  @$pb.TagNumber(11)
  $core.bool get perSide => $_getBF(7);
  @$pb.TagNumber(11)
  set perSide($core.bool value) => $_setBool(7, value);
  @$pb.TagNumber(11)
  $core.bool hasPerSide() => $_has(7);
  @$pb.TagNumber(11)
  void clearPerSide() => $_clearField(11);

  /// One of the built-in program's: it can be changed, not removed.
  @$pb.TagNumber(12)
  $core.bool get builtin => $_getBF(8);
  @$pb.TagNumber(12)
  set builtin($core.bool value) => $_setBool(8, value);
  @$pb.TagNumber(12)
  $core.bool hasBuiltin() => $_has(8);
  @$pb.TagNumber(12)
  void clearBuiltin() => $_clearField(12);

  /// A dumbbell lift done with one dumbbell, not a pair.
  @$pb.TagNumber(14)
  $core.bool get oneDumbbell => $_getBF(9);
  @$pb.TagNumber(14)
  set oneDumbbell($core.bool value) => $_setBool(9, value);
  @$pb.TagNumber(14)
  $core.bool hasOneDumbbell() => $_has(9);
  @$pb.TagNumber(14)
  void clearOneDumbbell() => $_clearField(14);

  /// Made by an import for an exercise none of the lifts was, and not yet
  /// sorted out (SortExerciseRequest).
  @$pb.TagNumber(15)
  $core.bool get unsorted => $_getBF(10);
  @$pb.TagNumber(15)
  set unsorted($core.bool value) => $_setBool(10, value);
  @$pb.TagNumber(15)
  $core.bool hasUnsorted() => $_has(10);
  @$pb.TagNumber(15)
  void clearUnsorted() => $_clearField(15);

  /// How to do it well, in a few short cues: its own, or the app's for a
  /// built-in lift.
  @$pb.TagNumber(16)
  $core.String get form => $_getSZ(11);
  @$pb.TagNumber(16)
  set form($core.String value) => $_setString(11, value);
  @$pb.TagNumber(16)
  $core.bool hasForm() => $_has(11);
  @$pb.TagNumber(16)
  void clearForm() => $_clearField(16);

  /// The same movement made easier, and harder: the keys of the lifts to
  /// offer first in its place. "" for none.
  @$pb.TagNumber(17)
  $core.String get easier => $_getSZ(12);
  @$pb.TagNumber(17)
  set easier($core.String value) => $_setString(12, value);
  @$pb.TagNumber(17)
  $core.bool hasEasier() => $_has(12);
  @$pb.TagNumber(17)
  void clearEasier() => $_clearField(17);

  @$pb.TagNumber(18)
  $core.String get harder => $_getSZ(13);
  @$pb.TagNumber(18)
  set harder($core.String value) => $_setString(13, value);
  @$pb.TagNumber(18)
  $core.bool hasHarder() => $_has(13);
  @$pb.TagNumber(18)
  void clearHarder() => $_clearField(18);

  /// The small muscles it works, by id, most first. With these, `weights` is
  /// what that counts for each of the app's own muscle groups
  /// (ListMusclesResponse.standard_groups), whatever the person made of theirs.
  @$pb.TagNumber(19)
  $pb.PbList<MuscleWeight> get trains => $_getList(14);

  /// The key of the exercise it is a variation of; "" for none.
  @$pb.TagNumber(20)
  $core.String get variationOf => $_getSZ(15);
  @$pb.TagNumber(20)
  set variationOf($core.String value) => $_setString(15, value);
  @$pb.TagNumber(20)
  $core.bool hasVariationOf() => $_has(15);
  @$pb.TagNumber(20)
  void clearVariationOf() => $_clearField(20);

  /// How many are variations of it.
  @$pb.TagNumber(21)
  $core.int get variations => $_getIZ(16);
  @$pb.TagNumber(21)
  set variations($core.int value) => $_setSignedInt32(16, value);
  @$pb.TagNumber(21)
  $core.bool hasVariations() => $_has(16);
  @$pb.TagNumber(21)
  void clearVariations() => $_clearField(21);

  /// The fields of a built-in one the person has changed.
  @$pb.TagNumber(22)
  $pb.PbList<$core.String> get changed => $_getList(17);

  /// When it was last done (unix ms); 0: never.
  @$pb.TagNumber(23)
  $fixnum.Int64 get lastDoneMs => $_getI64(18);
  @$pb.TagNumber(23)
  set lastDoneMs($fixnum.Int64 value) => $_setInt64(18, value);
  @$pb.TagNumber(23)
  $core.bool hasLastDoneMs() => $_has(18);
  @$pb.TagNumber(23)
  void clearLastDoneMs() => $_clearField(23);

  /// One of the person's own that can be taken away: in no workout of the
  /// programme and nothing of it recorded. Only said by GetExercise.
  @$pb.TagNumber(24)
  $core.bool get removable => $_getBF(19);
  @$pb.TagNumber(24)
  set removable($core.bool value) => $_setBool(19, value);
  @$pb.TagNumber(24)
  $core.bool hasRemovable() => $_has(19);
  @$pb.TagNumber(24)
  void clearRemovable() => $_clearField(24);

  /// Of one of the person's own, the app's exercise called the same; of the
  /// app's, theirs called so. The picker says which is which.
  @$pb.TagNumber(25)
  $core.String get twin => $_getSZ(20);
  @$pb.TagNumber(25)
  set twin($core.String value) => $_setString(20, value);
  @$pb.TagNumber(25)
  $core.bool hasTwin() => $_has(20);
  @$pb.TagNumber(25)
  void clearTwin() => $_clearField(25);

  /// Of an `unsorted` one, the exercises it may be (keys), likeliest first.
  @$pb.TagNumber(26)
  $pb.PbList<$core.String> get mayBe => $_getList(21);

  /// What it is done with, to say and to filter by: `equipment`, which says
  /// how it loads, but for a kettlebell and for something else held.
  @$pb.TagNumber(27)
  EquipmentKind get shownAs => $_getN(22);
  @$pb.TagNumber(27)
  set shownAs(EquipmentKind value) => $_setField(27, value);
  @$pb.TagNumber(27)
  $core.bool hasShownAs() => $_has(22);
  @$pb.TagNumber(27)
  void clearShownAs() => $_clearField(27);
}

class MuscleWeight extends $pb.GeneratedMessage {
  factory MuscleWeight({
    $core.String? muscle,
    $core.double? sets,
  }) {
    final result = create();
    if (muscle != null) result.muscle = muscle;
    if (sets != null) result.sets = sets;
    return result;
  }

  MuscleWeight._();

  factory MuscleWeight.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory MuscleWeight.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MuscleWeight',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'muscle')
    ..aD(2, _omitFieldNames ? '' : 'sets', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MuscleWeight clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MuscleWeight copyWith(void Function(MuscleWeight) updates) =>
      super.copyWith((message) => updates(message as MuscleWeight))
          as MuscleWeight;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static MuscleWeight create() => MuscleWeight._();
  @$core.override
  MuscleWeight createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static MuscleWeight getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MuscleWeight>(create);
  static MuscleWeight? _defaultInstance;

  /// The muscle's key.
  @$pb.TagNumber(1)
  $core.String get muscle => $_getSZ(0);
  @$pb.TagNumber(1)
  set muscle($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMuscle() => $_has(0);
  @$pb.TagNumber(1)
  void clearMuscle() => $_clearField(1);

  /// Of a set: 1 a whole one.
  @$pb.TagNumber(2)
  $core.double get sets => $_getN(1);
  @$pb.TagNumber(2)
  set sets($core.double value) => $_setFloat(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSets() => $_has(1);
  @$pb.TagNumber(2)
  void clearSets() => $_clearField(2);
}

/// One muscle the program counts.
class MuscleInfo extends $pb.GeneratedMessage {
  factory MuscleInfo({
    $core.String? key,
    $core.String? name,
    $core.String? shortName,
    $core.String? region,
    $core.bool? tracked,
    $core.int? targetLow,
    $core.int? targetHigh,
    $core.bool? ownTarget,
    $fixnum.Int64? recoveryHours,
    $core.bool? ownRecovery,
    $core.Iterable<$core.String>? shownOn,
  }) {
    final result = create();
    if (key != null) result.key = key;
    if (name != null) result.name = name;
    if (shortName != null) result.shortName = shortName;
    if (region != null) result.region = region;
    if (tracked != null) result.tracked = tracked;
    if (targetLow != null) result.targetLow = targetLow;
    if (targetHigh != null) result.targetHigh = targetHigh;
    if (ownTarget != null) result.ownTarget = ownTarget;
    if (recoveryHours != null) result.recoveryHours = recoveryHours;
    if (ownRecovery != null) result.ownRecovery = ownRecovery;
    if (shownOn != null) result.shownOn.addAll(shownOn);
    return result;
  }

  MuscleInfo._();

  factory MuscleInfo.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory MuscleInfo.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MuscleInfo',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'key')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aOS(3, _omitFieldNames ? '' : 'shortName')
    ..aOS(4, _omitFieldNames ? '' : 'region')
    ..aOB(5, _omitFieldNames ? '' : 'tracked')
    ..aI(6, _omitFieldNames ? '' : 'targetLow')
    ..aI(7, _omitFieldNames ? '' : 'targetHigh')
    ..aOB(8, _omitFieldNames ? '' : 'ownTarget')
    ..aInt64(9, _omitFieldNames ? '' : 'recoveryHours')
    ..aOB(10, _omitFieldNames ? '' : 'ownRecovery')
    ..pPS(11, _omitFieldNames ? '' : 'shownOn')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MuscleInfo clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MuscleInfo copyWith(void Function(MuscleInfo) updates) =>
      super.copyWith((message) => updates(message as MuscleInfo)) as MuscleInfo;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static MuscleInfo create() => MuscleInfo._();
  @$core.override
  MuscleInfo createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static MuscleInfo getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MuscleInfo>(create);
  static MuscleInfo? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get key => $_getSZ(0);
  @$pb.TagNumber(1)
  set key($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasKey() => $_has(0);
  @$pb.TagNumber(1)
  void clearKey() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get shortName => $_getSZ(2);
  @$pb.TagNumber(3)
  set shortName($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasShortName() => $_has(2);
  @$pb.TagNumber(3)
  void clearShortName() => $_clearField(3);

  /// chest, back, shoulders, arms, legs, glutes or core: where the picker
  /// groups its lifts.
  @$pb.TagNumber(4)
  $core.String get region => $_getSZ(3);
  @$pb.TagNumber(4)
  set region($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasRegion() => $_has(3);
  @$pb.TagNumber(4)
  void clearRegion() => $_clearField(4);

  /// Counted on Home and by the suggestion.
  @$pb.TagNumber(5)
  $core.bool get tracked => $_getBF(4);
  @$pb.TagNumber(5)
  set tracked($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasTracked() => $_has(4);
  @$pb.TagNumber(5)
  void clearTracked() => $_clearField(5);

  /// Its weekly band in sets, and whether it is its own (not the
  /// program's).
  @$pb.TagNumber(6)
  $core.int get targetLow => $_getIZ(5);
  @$pb.TagNumber(6)
  set targetLow($core.int value) => $_setSignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasTargetLow() => $_has(5);
  @$pb.TagNumber(6)
  void clearTargetLow() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.int get targetHigh => $_getIZ(6);
  @$pb.TagNumber(7)
  set targetHigh($core.int value) => $_setSignedInt32(6, value);
  @$pb.TagNumber(7)
  $core.bool hasTargetHigh() => $_has(6);
  @$pb.TagNumber(7)
  void clearTargetHigh() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.bool get ownTarget => $_getBF(7);
  @$pb.TagNumber(8)
  set ownTarget($core.bool value) => $_setBool(7, value);
  @$pb.TagNumber(8)
  $core.bool hasOwnTarget() => $_has(7);
  @$pb.TagNumber(8)
  void clearOwnTarget() => $_clearField(8);

  @$pb.TagNumber(9)
  $fixnum.Int64 get recoveryHours => $_getI64(8);
  @$pb.TagNumber(9)
  set recoveryHours($fixnum.Int64 value) => $_setInt64(8, value);
  @$pb.TagNumber(9)
  $core.bool hasRecoveryHours() => $_has(8);
  @$pb.TagNumber(9)
  void clearRecoveryHours() => $_clearField(9);

  @$pb.TagNumber(10)
  $core.bool get ownRecovery => $_getBF(9);
  @$pb.TagNumber(10)
  set ownRecovery($core.bool value) => $_setBool(9, value);
  @$pb.TagNumber(10)
  $core.bool hasOwnRecovery() => $_has(9);
  @$pb.TagNumber(10)
  void clearOwnRecovery() => $_clearField(10);

  /// The small muscles the figure shows it on.
  @$pb.TagNumber(11)
  $pb.PbList<$core.String> get shownOn => $_getList(10);
}

class Muscle extends $pb.GeneratedMessage {
  factory Muscle({
    $core.String? id,
    $core.String? name,
    $core.String? anatomicalName,
    $core.String? region,
    $core.bool? deep,
    $core.int? size,
    $fixnum.Int64? recoveryHours,
    $core.bool? ownRecovery,
    $core.Iterable<$core.String>? groups,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (name != null) result.name = name;
    if (anatomicalName != null) result.anatomicalName = anatomicalName;
    if (region != null) result.region = region;
    if (deep != null) result.deep = deep;
    if (size != null) result.size = size;
    if (recoveryHours != null) result.recoveryHours = recoveryHours;
    if (ownRecovery != null) result.ownRecovery = ownRecovery;
    if (groups != null) result.groups.addAll(groups);
    return result;
  }

  Muscle._();

  factory Muscle.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory Muscle.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Muscle',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aOS(3, _omitFieldNames ? '' : 'anatomicalName')
    ..aOS(4, _omitFieldNames ? '' : 'region')
    ..aOB(5, _omitFieldNames ? '' : 'deep')
    ..aI(6, _omitFieldNames ? '' : 'size')
    ..aInt64(7, _omitFieldNames ? '' : 'recoveryHours')
    ..aOB(8, _omitFieldNames ? '' : 'ownRecovery')
    ..pPS(9, _omitFieldNames ? '' : 'groups')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Muscle clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Muscle copyWith(void Function(Muscle) updates) =>
      super.copyWith((message) => updates(message as Muscle)) as Muscle;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static Muscle create() => Muscle._();
  @$core.override
  Muscle createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static Muscle getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<Muscle>(create);
  static Muscle? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get anatomicalName => $_getSZ(2);
  @$pb.TagNumber(3)
  set anatomicalName($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasAnatomicalName() => $_has(2);
  @$pb.TagNumber(3)
  void clearAnatomicalName() => $_clearField(3);

  /// chest, back, shoulders, arms, legs, glutes or core.
  @$pb.TagNumber(4)
  $core.String get region => $_getSZ(3);
  @$pb.TagNumber(4)
  set region($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasRegion() => $_has(3);
  @$pb.TagNumber(4)
  void clearRegion() => $_clearField(4);

  /// Under others: not seen on the figure.
  @$pb.TagNumber(5)
  $core.bool get deep => $_getBF(4);
  @$pb.TagNumber(5)
  set deep($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasDeep() => $_has(4);
  @$pb.TagNumber(5)
  void clearDeep() => $_clearField(5);

  /// Its size against the others: what it weighs in a group's completion.
  @$pb.TagNumber(6)
  $core.int get size => $_getIZ(5);
  @$pb.TagNumber(6)
  set size($core.int value) => $_setSignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasSize() => $_has(5);
  @$pb.TagNumber(6)
  void clearSize() => $_clearField(6);

  @$pb.TagNumber(7)
  $fixnum.Int64 get recoveryHours => $_getI64(6);
  @$pb.TagNumber(7)
  set recoveryHours($fixnum.Int64 value) => $_setInt64(6, value);
  @$pb.TagNumber(7)
  $core.bool hasRecoveryHours() => $_has(6);
  @$pb.TagNumber(7)
  void clearRecoveryHours() => $_clearField(7);

  /// Those hours are the person's own.
  @$pb.TagNumber(8)
  $core.bool get ownRecovery => $_getBF(7);
  @$pb.TagNumber(8)
  set ownRecovery($core.bool value) => $_setBool(7, value);
  @$pb.TagNumber(8)
  $core.bool hasOwnRecovery() => $_has(7);
  @$pb.TagNumber(8)
  void clearOwnRecovery() => $_clearField(8);

  /// The person's groups it is in, by id.
  @$pb.TagNumber(9)
  $pb.PbList<$core.String> get groups => $_getList(8);
}

class MuscleGroup extends $pb.GeneratedMessage {
  factory MuscleGroup({
    $core.String? id,
    $core.String? name,
    $core.String? shortName,
    $core.Iterable<$core.String>? muscles,
    $core.bool? onHome,
    $core.int? targetLow,
    $core.int? targetHigh,
    $core.bool? ownTarget,
    $core.bool? standard,
    $core.bool? changed,
    $core.String? region,
    $core.Iterable<$core.String>? main,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (name != null) result.name = name;
    if (shortName != null) result.shortName = shortName;
    if (muscles != null) result.muscles.addAll(muscles);
    if (onHome != null) result.onHome = onHome;
    if (targetLow != null) result.targetLow = targetLow;
    if (targetHigh != null) result.targetHigh = targetHigh;
    if (ownTarget != null) result.ownTarget = ownTarget;
    if (standard != null) result.standard = standard;
    if (changed != null) result.changed = changed;
    if (region != null) result.region = region;
    if (main != null) result.main.addAll(main);
    return result;
  }

  MuscleGroup._();

  factory MuscleGroup.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory MuscleGroup.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MuscleGroup',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aOS(3, _omitFieldNames ? '' : 'shortName')
    ..pPS(4, _omitFieldNames ? '' : 'muscles')
    ..aOB(5, _omitFieldNames ? '' : 'onHome')
    ..aI(6, _omitFieldNames ? '' : 'targetLow')
    ..aI(7, _omitFieldNames ? '' : 'targetHigh')
    ..aOB(8, _omitFieldNames ? '' : 'ownTarget')
    ..aOB(9, _omitFieldNames ? '' : 'standard')
    ..aOB(10, _omitFieldNames ? '' : 'changed')
    ..aOS(11, _omitFieldNames ? '' : 'region')
    ..pPS(12, _omitFieldNames ? '' : 'main')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MuscleGroup clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MuscleGroup copyWith(void Function(MuscleGroup) updates) =>
      super.copyWith((message) => updates(message as MuscleGroup))
          as MuscleGroup;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static MuscleGroup create() => MuscleGroup._();
  @$core.override
  MuscleGroup createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static MuscleGroup getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MuscleGroup>(create);
  static MuscleGroup? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get shortName => $_getSZ(2);
  @$pb.TagNumber(3)
  set shortName($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasShortName() => $_has(2);
  @$pb.TagNumber(3)
  void clearShortName() => $_clearField(3);

  @$pb.TagNumber(4)
  $pb.PbList<$core.String> get muscles => $_getList(3);

  /// Shown on Home, with a target the suggestion aims at.
  @$pb.TagNumber(5)
  $core.bool get onHome => $_getBF(4);
  @$pb.TagNumber(5)
  set onHome($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasOnHome() => $_has(4);
  @$pb.TagNumber(5)
  void clearOnHome() => $_clearField(5);

  /// Sets a week, and whether they are its own (not the programme's).
  @$pb.TagNumber(6)
  $core.int get targetLow => $_getIZ(5);
  @$pb.TagNumber(6)
  set targetLow($core.int value) => $_setSignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasTargetLow() => $_has(5);
  @$pb.TagNumber(6)
  void clearTargetLow() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.int get targetHigh => $_getIZ(6);
  @$pb.TagNumber(7)
  set targetHigh($core.int value) => $_setSignedInt32(6, value);
  @$pb.TagNumber(7)
  $core.bool hasTargetHigh() => $_has(6);
  @$pb.TagNumber(7)
  void clearTargetHigh() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.bool get ownTarget => $_getBF(7);
  @$pb.TagNumber(8)
  set ownTarget($core.bool value) => $_setBool(7, value);
  @$pb.TagNumber(8)
  $core.bool hasOwnTarget() => $_has(7);
  @$pb.TagNumber(8)
  void clearOwnTarget() => $_clearField(8);

  /// One the app came with: it can be changed and hidden, not removed.
  @$pb.TagNumber(9)
  $core.bool get standard => $_getBF(8);
  @$pb.TagNumber(9)
  set standard($core.bool value) => $_setBool(8, value);
  @$pb.TagNumber(9)
  $core.bool hasStandard() => $_has(8);
  @$pb.TagNumber(9)
  void clearStandard() => $_clearField(9);

  /// A standard one that isn't as the app has it.
  @$pb.TagNumber(10)
  $core.bool get changed => $_getBF(9);
  @$pb.TagNumber(10)
  set changed($core.bool value) => $_setBool(9, value);
  @$pb.TagNumber(10)
  $core.bool hasChanged() => $_has(9);
  @$pb.TagNumber(10)
  void clearChanged() => $_clearField(10);

  @$pb.TagNumber(11)
  $core.String get region => $_getSZ(10);
  @$pb.TagNumber(11)
  set region($core.String value) => $_setString(10, value);
  @$pb.TagNumber(11)
  $core.bool hasRegion() => $_has(10);
  @$pb.TagNumber(11)
  void clearRegion() => $_clearField(11);

  /// The muscles an exercise works that is said to work the group: what
  /// ticking it adds. All of `muscles` but a standard one's small helpers.
  @$pb.TagNumber(12)
  $pb.PbList<$core.String> get main => $_getList(11);
}

class ListMusclesRequest extends $pb.GeneratedMessage {
  factory ListMusclesRequest() => create();

  ListMusclesRequest._();

  factory ListMusclesRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListMusclesRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListMusclesRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListMusclesRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListMusclesRequest copyWith(void Function(ListMusclesRequest) updates) =>
      super.copyWith((message) => updates(message as ListMusclesRequest))
          as ListMusclesRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListMusclesRequest create() => ListMusclesRequest._();
  @$core.override
  ListMusclesRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListMusclesRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListMusclesRequest>(create);
  static ListMusclesRequest? _defaultInstance;
}

class ListMusclesResponse extends $pb.GeneratedMessage {
  factory ListMusclesResponse({
    $core.Iterable<Muscle>? muscles,
    $core.Iterable<MuscleGroup>? groups,
    $core.Iterable<MuscleGroup>? standardGroups,
  }) {
    final result = create();
    if (muscles != null) result.muscles.addAll(muscles);
    if (groups != null) result.groups.addAll(groups);
    if (standardGroups != null) result.standardGroups.addAll(standardGroups);
    return result;
  }

  ListMusclesResponse._();

  factory ListMusclesResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListMusclesResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListMusclesResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<Muscle>(1, _omitFieldNames ? '' : 'muscles',
        subBuilder: Muscle.create)
    ..pPM<MuscleGroup>(2, _omitFieldNames ? '' : 'groups',
        subBuilder: MuscleGroup.create)
    ..pPM<MuscleGroup>(3, _omitFieldNames ? '' : 'standardGroups',
        subBuilder: MuscleGroup.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListMusclesResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListMusclesResponse copyWith(void Function(ListMusclesResponse) updates) =>
      super.copyWith((message) => updates(message as ListMusclesResponse))
          as ListMusclesResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListMusclesResponse create() => ListMusclesResponse._();
  @$core.override
  ListMusclesResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListMusclesResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListMusclesResponse>(create);
  static ListMusclesResponse? _defaultInstance;

  /// Every one, in order.
  @$pb.TagNumber(1)
  $pb.PbList<Muscle> get muscles => $_getList(0);

  /// The person's, in their order.
  @$pb.TagNumber(2)
  $pb.PbList<MuscleGroup> get groups => $_getList(1);

  /// The app's, as they came.
  @$pb.TagNumber(3)
  $pb.PbList<MuscleGroup> get standardGroups => $_getList(2);
}

/// How one small muscle stands: its week and its recovery.
class MuscleStanding extends $pb.GeneratedMessage {
  factory MuscleStanding({
    $core.String? id,
    $core.double? sets,
    $core.double? level,
    $core.int? hoursLeft,
    $core.double? recoveryLeft,
    $core.double? completion,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (sets != null) result.sets = sets;
    if (level != null) result.level = level;
    if (hoursLeft != null) result.hoursLeft = hoursLeft;
    if (recoveryLeft != null) result.recoveryLeft = recoveryLeft;
    if (completion != null) result.completion = completion;
    return result;
  }

  MuscleStanding._();

  factory MuscleStanding.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory MuscleStanding.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MuscleStanding',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aD(2, _omitFieldNames ? '' : 'sets', fieldType: $pb.PbFieldType.OF)
    ..aD(3, _omitFieldNames ? '' : 'level', fieldType: $pb.PbFieldType.OF)
    ..aI(4, _omitFieldNames ? '' : 'hoursLeft')
    ..aD(5, _omitFieldNames ? '' : 'recoveryLeft',
        fieldType: $pb.PbFieldType.OF)
    ..aD(6, _omitFieldNames ? '' : 'completion', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MuscleStanding clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MuscleStanding copyWith(void Function(MuscleStanding) updates) =>
      super.copyWith((message) => updates(message as MuscleStanding))
          as MuscleStanding;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static MuscleStanding create() => MuscleStanding._();
  @$core.override
  MuscleStanding createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static MuscleStanding getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MuscleStanding>(create);
  static MuscleStanding? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.double get sets => $_getN(1);
  @$pb.TagNumber(2)
  set sets($core.double value) => $_setFloat(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSets() => $_has(1);
  @$pb.TagNumber(2)
  void clearSets() => $_clearField(2);

  /// 0 to 1: how strongly the figure shows it, full at the top of the
  /// programme's weekly target. The same for every muscle.
  @$pb.TagNumber(3)
  $core.double get level => $_getN(2);
  @$pb.TagNumber(3)
  set level($core.double value) => $_setFloat(2, value);
  @$pb.TagNumber(3)
  $core.bool hasLevel() => $_has(2);
  @$pb.TagNumber(3)
  void clearLevel() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get hoursLeft => $_getIZ(3);
  @$pb.TagNumber(4)
  set hoursLeft($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasHoursLeft() => $_has(3);
  @$pb.TagNumber(4)
  void clearHoursLeft() => $_clearField(4);

  /// Of its recovery, 1 just trained to 0 recovered.
  @$pb.TagNumber(5)
  $core.double get recoveryLeft => $_getN(4);
  @$pb.TagNumber(5)
  set recoveryLeft($core.double value) => $_setFloat(4, value);
  @$pb.TagNumber(5)
  $core.bool hasRecoveryLeft() => $_has(4);
  @$pb.TagNumber(5)
  void clearRecoveryLeft() => $_clearField(5);

  /// In a group: how much of the group's target, 0 to 1.
  @$pb.TagNumber(6)
  $core.double get completion => $_getN(5);
  @$pb.TagNumber(6)
  set completion($core.double value) => $_setFloat(5, value);
  @$pb.TagNumber(6)
  $core.bool hasCompletion() => $_has(5);
  @$pb.TagNumber(6)
  void clearCompletion() => $_clearField(6);
}

class GroupStanding extends $pb.GeneratedMessage {
  factory GroupStanding({
    $core.String? id,
    $core.double? completion,
    $core.int? target,
    $core.int? hoursLeft,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (completion != null) result.completion = completion;
    if (target != null) result.target = target;
    if (hoursLeft != null) result.hoursLeft = hoursLeft;
    return result;
  }

  GroupStanding._();

  factory GroupStanding.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GroupStanding.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GroupStanding',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aD(2, _omitFieldNames ? '' : 'completion', fieldType: $pb.PbFieldType.OF)
    ..aI(3, _omitFieldNames ? '' : 'target')
    ..aI(4, _omitFieldNames ? '' : 'hoursLeft')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GroupStanding clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GroupStanding copyWith(void Function(GroupStanding) updates) =>
      super.copyWith((message) => updates(message as GroupStanding))
          as GroupStanding;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GroupStanding create() => GroupStanding._();
  @$core.override
  GroupStanding createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GroupStanding getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GroupStanding>(create);
  static GroupStanding? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  /// The size-weighted average of its muscles' completion, 0 to 1.
  @$pb.TagNumber(2)
  $core.double get completion => $_getN(1);
  @$pb.TagNumber(2)
  set completion($core.double value) => $_setFloat(1, value);
  @$pb.TagNumber(2)
  $core.bool hasCompletion() => $_has(1);
  @$pb.TagNumber(2)
  void clearCompletion() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get target => $_getIZ(2);
  @$pb.TagNumber(3)
  set target($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasTarget() => $_has(2);
  @$pb.TagNumber(3)
  void clearTarget() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get hoursLeft => $_getIZ(3);
  @$pb.TagNumber(4)
  set hoursLeft($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasHoursLeft() => $_has(3);
  @$pb.TagNumber(4)
  void clearHoursLeft() => $_clearField(4);
}

class GetMuscleGroupRequest extends $pb.GeneratedMessage {
  factory GetMuscleGroupRequest({
    $core.String? id,
  }) {
    final result = create();
    if (id != null) result.id = id;
    return result;
  }

  GetMuscleGroupRequest._();

  factory GetMuscleGroupRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetMuscleGroupRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetMuscleGroupRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetMuscleGroupRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetMuscleGroupRequest copyWith(
          void Function(GetMuscleGroupRequest) updates) =>
      super.copyWith((message) => updates(message as GetMuscleGroupRequest))
          as GetMuscleGroupRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetMuscleGroupRequest create() => GetMuscleGroupRequest._();
  @$core.override
  GetMuscleGroupRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetMuscleGroupRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetMuscleGroupRequest>(create);
  static GetMuscleGroupRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);
}

class GetMuscleGroupResponse extends $pb.GeneratedMessage {
  factory GetMuscleGroupResponse({
    MuscleGroup? group,
    GroupStanding? standing,
    $core.Iterable<MuscleStanding>? muscles,
    $core.Iterable<GroupSource>? from,
    $core.Iterable<MuscleWeight>? shortOf,
  }) {
    final result = create();
    if (group != null) result.group = group;
    if (standing != null) result.standing = standing;
    if (muscles != null) result.muscles.addAll(muscles);
    if (from != null) result.from.addAll(from);
    if (shortOf != null) result.shortOf.addAll(shortOf);
    return result;
  }

  GetMuscleGroupResponse._();

  factory GetMuscleGroupResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetMuscleGroupResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetMuscleGroupResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<MuscleGroup>(1, _omitFieldNames ? '' : 'group',
        subBuilder: MuscleGroup.create)
    ..aOM<GroupStanding>(2, _omitFieldNames ? '' : 'standing',
        subBuilder: GroupStanding.create)
    ..pPM<MuscleStanding>(3, _omitFieldNames ? '' : 'muscles',
        subBuilder: MuscleStanding.create)
    ..pPM<GroupSource>(4, _omitFieldNames ? '' : 'from',
        subBuilder: GroupSource.create)
    ..pPM<MuscleWeight>(5, _omitFieldNames ? '' : 'shortOf',
        subBuilder: MuscleWeight.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetMuscleGroupResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetMuscleGroupResponse copyWith(
          void Function(GetMuscleGroupResponse) updates) =>
      super.copyWith((message) => updates(message as GetMuscleGroupResponse))
          as GetMuscleGroupResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetMuscleGroupResponse create() => GetMuscleGroupResponse._();
  @$core.override
  GetMuscleGroupResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetMuscleGroupResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetMuscleGroupResponse>(create);
  static GetMuscleGroupResponse? _defaultInstance;

  @$pb.TagNumber(1)
  MuscleGroup get group => $_getN(0);
  @$pb.TagNumber(1)
  set group(MuscleGroup value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasGroup() => $_has(0);
  @$pb.TagNumber(1)
  void clearGroup() => $_clearField(1);
  @$pb.TagNumber(1)
  MuscleGroup ensureGroup() => $_ensure(0);

  @$pb.TagNumber(2)
  GroupStanding get standing => $_getN(1);
  @$pb.TagNumber(2)
  set standing(GroupStanding value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasStanding() => $_has(1);
  @$pb.TagNumber(2)
  void clearStanding() => $_clearField(2);
  @$pb.TagNumber(2)
  GroupStanding ensureStanding() => $_ensure(1);

  /// In the group's order.
  @$pb.TagNumber(3)
  $pb.PbList<MuscleStanding> get muscles => $_getList(2);

  /// What this week's sets came from, most first.
  @$pb.TagNumber(4)
  $pb.PbList<GroupSource> get from => $_getList(3);

  /// The muscles that keep it from being full, and how many sets each is
  /// missing: those that would fill it most first, by size and sets missing.
  @$pb.TagNumber(5)
  $pb.PbList<MuscleWeight> get shortOf => $_getList(4);
}

class GroupSource extends $pb.GeneratedMessage {
  factory GroupSource({
    $core.String? exercise,
    $core.int? setsDone,
    $core.Iterable<MuscleWeight>? counted,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    if (setsDone != null) result.setsDone = setsDone;
    if (counted != null) result.counted.addAll(counted);
    return result;
  }

  GroupSource._();

  factory GroupSource.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GroupSource.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GroupSource',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'exercise')
    ..aI(2, _omitFieldNames ? '' : 'setsDone')
    ..pPM<MuscleWeight>(3, _omitFieldNames ? '' : 'counted',
        subBuilder: MuscleWeight.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GroupSource clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GroupSource copyWith(void Function(GroupSource) updates) =>
      super.copyWith((message) => updates(message as GroupSource))
          as GroupSource;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GroupSource create() => GroupSource._();
  @$core.override
  GroupSource createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GroupSource getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GroupSource>(create);
  static GroupSource? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get exercise => $_getSZ(0);
  @$pb.TagNumber(1)
  set exercise($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasExercise() => $_has(0);
  @$pb.TagNumber(1)
  void clearExercise() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get setsDone => $_getIZ(1);
  @$pb.TagNumber(2)
  set setsDone($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSetsDone() => $_has(1);
  @$pb.TagNumber(2)
  void clearSetsDone() => $_clearField(2);

  /// What they counted for each of the group's muscles.
  @$pb.TagNumber(3)
  $pb.PbList<MuscleWeight> get counted => $_getList(2);
}

class SearchExercisesRequest extends $pb.GeneratedMessage {
  factory SearchExercisesRequest({
    $core.String? query,
    $core.String? muscle,
    $core.Iterable<EquipmentKind>? equipment,
    $core.String? family,
    $core.String? region,
    $core.Iterable<MuscleWeight>? shortOf,
  }) {
    final result = create();
    if (query != null) result.query = query;
    if (muscle != null) result.muscle = muscle;
    if (equipment != null) result.equipment.addAll(equipment);
    if (family != null) result.family = family;
    if (region != null) result.region = region;
    if (shortOf != null) result.shortOf.addAll(shortOf);
    return result;
  }

  SearchExercisesRequest._();

  factory SearchExercisesRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SearchExercisesRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SearchExercisesRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'query')
    ..aOS(2, _omitFieldNames ? '' : 'muscle')
    ..pc<EquipmentKind>(
        3, _omitFieldNames ? '' : 'equipment', $pb.PbFieldType.KE,
        valueOf: EquipmentKind.valueOf,
        enumValues: EquipmentKind.values,
        defaultEnumValue: EquipmentKind.EQUIPMENT_KIND_UNSPECIFIED)
    ..aOS(4, _omitFieldNames ? '' : 'family')
    ..aOS(5, _omitFieldNames ? '' : 'region')
    ..pPM<MuscleWeight>(6, _omitFieldNames ? '' : 'shortOf',
        subBuilder: MuscleWeight.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SearchExercisesRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SearchExercisesRequest copyWith(
          void Function(SearchExercisesRequest) updates) =>
      super.copyWith((message) => updates(message as SearchExercisesRequest))
          as SearchExercisesRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SearchExercisesRequest create() => SearchExercisesRequest._();
  @$core.override
  SearchExercisesRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SearchExercisesRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SearchExercisesRequest>(create);
  static SearchExercisesRequest? _defaultInstance;

  /// Any words, in any order.
  @$pb.TagNumber(1)
  $core.String get query => $_getSZ(0);
  @$pb.TagNumber(1)
  set query($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasQuery() => $_has(0);
  @$pb.TagNumber(1)
  void clearQuery() => $_clearField(1);

  /// Works this for half a set or more: a muscle's id or a group's.
  @$pb.TagNumber(2)
  $core.String get muscle => $_getSZ(1);
  @$pb.TagNumber(2)
  set muscle($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasMuscle() => $_has(1);
  @$pb.TagNumber(2)
  void clearMuscle() => $_clearField(2);

  /// Done with one of these (ExerciseInfo.shown_as); none: with anything.
  @$pb.TagNumber(3)
  $pb.PbList<EquipmentKind> get equipment => $_getList(2);

  /// This exercise and its variations.
  @$pb.TagNumber(4)
  $core.String get family => $_getSZ(3);
  @$pb.TagNumber(4)
  set family($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasFamily() => $_has(3);
  @$pb.TagNumber(4)
  void clearFamily() => $_clearField(4);

  /// Works a muscle of this part of the body for half a set or more
  /// (Muscle.region).
  @$pb.TagNumber(5)
  $core.String get region => $_getSZ(4);
  @$pb.TagNumber(5)
  set region($core.String value) => $_setString(4, value);
  @$pb.TagNumber(5)
  $core.bool hasRegion() => $_has(4);
  @$pb.TagNumber(5)
  void clearRegion() => $_clearField(5);

  /// Works one of these for half a set or more, and best first is what gives
  /// the most of these missing sets (GetMuscleGroupResponse.short_of), a
  /// bigger muscle's worth more.
  @$pb.TagNumber(6)
  $pb.PbList<MuscleWeight> get shortOf => $_getList(5);
}

class SearchExercisesResponse extends $pb.GeneratedMessage {
  factory SearchExercisesResponse({
    $core.Iterable<$core.String>? keys,
    $core.bool? near,
  }) {
    final result = create();
    if (keys != null) result.keys.addAll(keys);
    if (near != null) result.near = near;
    return result;
  }

  SearchExercisesResponse._();

  factory SearchExercisesResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SearchExercisesResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SearchExercisesResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPS(1, _omitFieldNames ? '' : 'keys')
    ..aOB(2, _omitFieldNames ? '' : 'near')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SearchExercisesResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SearchExercisesResponse copyWith(
          void Function(SearchExercisesResponse) updates) =>
      super.copyWith((message) => updates(message as SearchExercisesResponse))
          as SearchExercisesResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SearchExercisesResponse create() => SearchExercisesResponse._();
  @$core.override
  SearchExercisesResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SearchExercisesResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SearchExercisesResponse>(create);
  static SearchExercisesResponse? _defaultInstance;

  /// Best first.
  @$pb.TagNumber(1)
  $pb.PbList<$core.String> get keys => $_getList(0);

  /// Nothing has every word asked for: these have the most of them.
  @$pb.TagNumber(2)
  $core.bool get near => $_getBF(1);
  @$pb.TagNumber(2)
  set near($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasNear() => $_has(1);
  @$pb.TagNumber(2)
  void clearNear() => $_clearField(2);
}

class GetExerciseRequest extends $pb.GeneratedMessage {
  factory GetExerciseRequest({
    $core.String? key,
  }) {
    final result = create();
    if (key != null) result.key = key;
    return result;
  }

  GetExerciseRequest._();

  factory GetExerciseRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetExerciseRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetExerciseRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'key')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetExerciseRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetExerciseRequest copyWith(void Function(GetExerciseRequest) updates) =>
      super.copyWith((message) => updates(message as GetExerciseRequest))
          as GetExerciseRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetExerciseRequest create() => GetExerciseRequest._();
  @$core.override
  GetExerciseRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetExerciseRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetExerciseRequest>(create);
  static GetExerciseRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get key => $_getSZ(0);
  @$pb.TagNumber(1)
  set key($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasKey() => $_has(0);
  @$pb.TagNumber(1)
  void clearKey() => $_clearField(1);
}

class GetExerciseResponse extends $pb.GeneratedMessage {
  factory GetExerciseResponse({
    ExerciseInfo? exercise,
    ExerciseInfo? app,
    $core.Iterable<$core.String>? family,
    $core.Iterable<$core.String>? otherWays,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    if (app != null) result.app = app;
    if (family != null) result.family.addAll(family);
    if (otherWays != null) result.otherWays.addAll(otherWays);
    return result;
  }

  GetExerciseResponse._();

  factory GetExerciseResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetExerciseResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetExerciseResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<ExerciseInfo>(1, _omitFieldNames ? '' : 'exercise',
        subBuilder: ExerciseInfo.create)
    ..aOM<ExerciseInfo>(2, _omitFieldNames ? '' : 'app',
        subBuilder: ExerciseInfo.create)
    ..pPS(3, _omitFieldNames ? '' : 'family')
    ..pPS(4, _omitFieldNames ? '' : 'otherWays')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetExerciseResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetExerciseResponse copyWith(void Function(GetExerciseResponse) updates) =>
      super.copyWith((message) => updates(message as GetExerciseResponse))
          as GetExerciseResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetExerciseResponse create() => GetExerciseResponse._();
  @$core.override
  GetExerciseResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetExerciseResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetExerciseResponse>(create);
  static GetExerciseResponse? _defaultInstance;

  /// Whole, its text too.
  @$pb.TagNumber(1)
  ExerciseInfo get exercise => $_getN(0);
  @$pb.TagNumber(1)
  set exercise(ExerciseInfo value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasExercise() => $_has(0);
  @$pb.TagNumber(1)
  void clearExercise() => $_clearField(1);
  @$pb.TagNumber(1)
  ExerciseInfo ensureExercise() => $_ensure(0);

  /// As the app has it, when the person changed it.
  @$pb.TagNumber(2)
  ExerciseInfo get app => $_getN(1);
  @$pb.TagNumber(2)
  set app(ExerciseInfo value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasApp() => $_has(1);
  @$pb.TagNumber(2)
  void clearApp() => $_clearField(2);
  @$pb.TagNumber(2)
  ExerciseInfo ensureApp() => $_ensure(1);

  /// The others of its family, by key: its base first.
  @$pb.TagNumber(3)
  $pb.PbList<$core.String> get family => $_getList(2);

  /// What to do in its place, by key: the plainest with each other kind of
  /// equipment, then the rest of its family. Some may be of another family.
  @$pb.TagNumber(4)
  $pb.PbList<$core.String> get otherWays => $_getList(3);
}

/// Changes to exercises, muscle groups and the programme, as the edits an
/// assistant sends (core/programs/GUIDE.md, "Editing"), made at once.
class EditProgramRequest extends $pb.GeneratedMessage {
  factory EditProgramRequest({
    $core.Iterable<$core.String>? editsJson,
    $core.bool? check_2,
  }) {
    final result = create();
    if (editsJson != null) result.editsJson.addAll(editsJson);
    if (check_2 != null) result.check_2 = check_2;
    return result;
  }

  EditProgramRequest._();

  factory EditProgramRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory EditProgramRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'EditProgramRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPS(1, _omitFieldNames ? '' : 'editsJson')
    ..aOB(2, _omitFieldNames ? '' : 'check')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EditProgramRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EditProgramRequest copyWith(void Function(EditProgramRequest) updates) =>
      super.copyWith((message) => updates(message as EditProgramRequest))
          as EditProgramRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static EditProgramRequest create() => EditProgramRequest._();
  @$core.override
  EditProgramRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static EditProgramRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<EditProgramRequest>(create);
  static EditProgramRequest? _defaultInstance;

  /// Each as JSON: {"set": "exercises[squat].trains.quads", "value": 0.5}.
  @$pb.TagNumber(1)
  $pb.PbList<$core.String> get editsJson => $_getList(0);

  /// Look only: record nothing, and say what it would do.
  @$pb.TagNumber(2)
  $core.bool get check_2 => $_getBF(1);
  @$pb.TagNumber(2)
  set check_2($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasCheck_2() => $_has(1);
  @$pb.TagNumber(2)
  void clearCheck_2() => $_clearField(2);
}

class EditProgramResponse extends $pb.GeneratedMessage {
  factory EditProgramResponse({
    $core.Iterable<EditProblem>? problems,
    $core.bool? saved,
    $core.Iterable<ExerciseEffect>? exercises,
    $core.Iterable<MuscleGroup>? groups,
  }) {
    final result = create();
    if (problems != null) result.problems.addAll(problems);
    if (saved != null) result.saved = saved;
    if (exercises != null) result.exercises.addAll(exercises);
    if (groups != null) result.groups.addAll(groups);
    return result;
  }

  EditProgramResponse._();

  factory EditProgramResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory EditProgramResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'EditProgramResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<EditProblem>(1, _omitFieldNames ? '' : 'problems',
        subBuilder: EditProblem.create)
    ..aOB(2, _omitFieldNames ? '' : 'saved')
    ..pPM<ExerciseEffect>(3, _omitFieldNames ? '' : 'exercises',
        subBuilder: ExerciseEffect.create)
    ..pPM<MuscleGroup>(4, _omitFieldNames ? '' : 'groups',
        subBuilder: MuscleGroup.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EditProgramResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EditProgramResponse copyWith(void Function(EditProgramResponse) updates) =>
      super.copyWith((message) => updates(message as EditProgramResponse))
          as EditProgramResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static EditProgramResponse create() => EditProgramResponse._();
  @$core.override
  EditProgramResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static EditProgramResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<EditProgramResponse>(create);
  static EditProgramResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<EditProblem> get problems => $_getList(0);

  /// Recorded (never when `check`, or with an error among the problems).
  @$pb.TagNumber(2)
  $core.bool get saved => $_getBF(1);
  @$pb.TagNumber(2)
  set saved($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSaved() => $_has(1);
  @$pb.TagNumber(2)
  void clearSaved() => $_clearField(2);

  /// Each exercise it makes or changes, as it is after.
  @$pb.TagNumber(3)
  $pb.PbList<ExerciseEffect> get exercises => $_getList(2);

  /// The groups after, when it changes them.
  @$pb.TagNumber(4)
  $pb.PbList<MuscleGroup> get groups => $_getList(3);
}

class EditProblem extends $pb.GeneratedMessage {
  factory EditProblem({
    $core.String? path,
    $core.String? message,
    $core.bool? error,
    $core.String? code,
    $core.String? other,
  }) {
    final result = create();
    if (path != null) result.path = path;
    if (message != null) result.message = message;
    if (error != null) result.error = error;
    if (code != null) result.code = code;
    if (other != null) result.other = other;
    return result;
  }

  EditProblem._();

  factory EditProblem.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory EditProblem.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'EditProblem',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'path')
    ..aOS(2, _omitFieldNames ? '' : 'message')
    ..aOB(3, _omitFieldNames ? '' : 'error')
    ..aOS(4, _omitFieldNames ? '' : 'code')
    ..aOS(5, _omitFieldNames ? '' : 'other')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EditProblem clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EditProblem copyWith(void Function(EditProblem) updates) =>
      super.copyWith((message) => updates(message as EditProblem))
          as EditProblem;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static EditProblem create() => EditProblem._();
  @$core.override
  EditProblem createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static EditProblem getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<EditProblem>(create);
  static EditProblem? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get path => $_getSZ(0);
  @$pb.TagNumber(1)
  set path($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasPath() => $_has(0);
  @$pb.TagNumber(1)
  void clearPath() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get message => $_getSZ(1);
  @$pb.TagNumber(2)
  set message($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasMessage() => $_has(1);
  @$pb.TagNumber(2)
  void clearMessage() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.bool get error => $_getBF(2);
  @$pb.TagNumber(3)
  set error($core.bool value) => $_setBool(2, value);
  @$pb.TagNumber(3)
  $core.bool hasError() => $_has(2);
  @$pb.TagNumber(3)
  void clearError() => $_clearField(3);

  /// What it is, for the app to say in its own words: "name_taken", "name",
  /// "no_muscles", "not_a_muscle", "group_empty", "has_history", or "" for
  /// any other.
  @$pb.TagNumber(4)
  $core.String get code => $_getSZ(3);
  @$pb.TagNumber(4)
  set code($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasCode() => $_has(3);
  @$pb.TagNumber(4)
  void clearCode() => $_clearField(4);

  /// The one it clashes with, by key or id.
  @$pb.TagNumber(5)
  $core.String get other => $_getSZ(4);
  @$pb.TagNumber(5)
  set other($core.String value) => $_setString(4, value);
  @$pb.TagNumber(5)
  $core.bool hasOther() => $_has(4);
  @$pb.TagNumber(5)
  void clearOther() => $_clearField(5);
}

class ExerciseEffect extends $pb.GeneratedMessage {
  factory ExerciseEffect({
    ExerciseInfo? before,
    ExerciseInfo? after,
    $core.Iterable<$core.String>? similar,
    $core.bool? changesPast,
  }) {
    final result = create();
    if (before != null) result.before = before;
    if (after != null) result.after = after;
    if (similar != null) result.similar.addAll(similar);
    if (changesPast != null) result.changesPast = changesPast;
    return result;
  }

  ExerciseEffect._();

  factory ExerciseEffect.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ExerciseEffect.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ExerciseEffect',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<ExerciseInfo>(1, _omitFieldNames ? '' : 'before',
        subBuilder: ExerciseInfo.create)
    ..aOM<ExerciseInfo>(2, _omitFieldNames ? '' : 'after',
        subBuilder: ExerciseInfo.create)
    ..pPS(3, _omitFieldNames ? '' : 'similar')
    ..aOB(4, _omitFieldNames ? '' : 'changesPast')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseEffect clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseEffect copyWith(void Function(ExerciseEffect) updates) =>
      super.copyWith((message) => updates(message as ExerciseEffect))
          as ExerciseEffect;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ExerciseEffect create() => ExerciseEffect._();
  @$core.override
  ExerciseEffect createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ExerciseEffect getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ExerciseEffect>(create);
  static ExerciseEffect? _defaultInstance;

  @$pb.TagNumber(1)
  ExerciseInfo get before => $_getN(0);
  @$pb.TagNumber(1)
  set before(ExerciseInfo value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasBefore() => $_has(0);
  @$pb.TagNumber(1)
  void clearBefore() => $_clearField(1);
  @$pb.TagNumber(1)
  ExerciseInfo ensureBefore() => $_ensure(0);

  @$pb.TagNumber(2)
  ExerciseInfo get after => $_getN(1);
  @$pb.TagNumber(2)
  set after(ExerciseInfo value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasAfter() => $_has(1);
  @$pb.TagNumber(2)
  void clearAfter() => $_clearField(2);
  @$pb.TagNumber(2)
  ExerciseInfo ensureAfter() => $_ensure(1);

  /// Exercises there are already that are much like it, by key.
  @$pb.TagNumber(3)
  $pb.PbList<$core.String> get similar => $_getList(2);

  /// It counts differently for its muscles, and has been done: past weeks'
  /// numbers change with it.
  @$pb.TagNumber(4)
  $core.bool get changesPast => $_getBF(3);
  @$pb.TagNumber(4)
  set changesPast($core.bool value) => $_setBool(3, value);
  @$pb.TagNumber(4)
  $core.bool hasChangesPast() => $_has(3);
  @$pb.TagNumber(4)
  void clearChangesPast() => $_clearField(4);
}

/// Bar and plates in one unit's own scale, heaviest plate first.
class PlateProfile extends $pb.GeneratedMessage {
  factory PlateProfile({
    $core.double? bar,
    $core.Iterable<$core.double>? plates,
  }) {
    final result = create();
    if (bar != null) result.bar = bar;
    if (plates != null) result.plates.addAll(plates);
    return result;
  }

  PlateProfile._();

  factory PlateProfile.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory PlateProfile.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PlateProfile',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aD(1, _omitFieldNames ? '' : 'bar', fieldType: $pb.PbFieldType.OF)
    ..p<$core.double>(2, _omitFieldNames ? '' : 'plates', $pb.PbFieldType.KF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlateProfile clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlateProfile copyWith(void Function(PlateProfile) updates) =>
      super.copyWith((message) => updates(message as PlateProfile))
          as PlateProfile;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static PlateProfile create() => PlateProfile._();
  @$core.override
  PlateProfile createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static PlateProfile getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PlateProfile>(create);
  static PlateProfile? _defaultInstance;

  @$pb.TagNumber(1)
  $core.double get bar => $_getN(0);
  @$pb.TagNumber(1)
  set bar($core.double value) => $_setFloat(0, value);
  @$pb.TagNumber(1)
  $core.bool hasBar() => $_has(0);
  @$pb.TagNumber(1)
  void clearBar() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<$core.double> get plates => $_getList(1);
}

class ListExercisesRequest extends $pb.GeneratedMessage {
  factory ListExercisesRequest({
    $core.bool? light,
  }) {
    final result = create();
    if (light != null) result.light = light;
    return result;
  }

  ListExercisesRequest._();

  factory ListExercisesRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListExercisesRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListExercisesRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOB(1, _omitFieldNames ? '' : 'light')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListExercisesRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListExercisesRequest copyWith(void Function(ListExercisesRequest) updates) =>
      super.copyWith((message) => updates(message as ListExercisesRequest))
          as ListExercisesRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListExercisesRequest create() => ListExercisesRequest._();
  @$core.override
  ListExercisesRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListExercisesRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListExercisesRequest>(create);
  static ListExercisesRequest? _defaultInstance;

  /// Without each one's description and cues: with a thousand to list, a
  /// screen reads those of the one opened (GetExercise).
  @$pb.TagNumber(1)
  $core.bool get light => $_getBF(0);
  @$pb.TagNumber(1)
  set light($core.bool value) => $_setBool(0, value);
  @$pb.TagNumber(1)
  $core.bool hasLight() => $_has(0);
  @$pb.TagNumber(1)
  void clearLight() => $_clearField(1);
}

class ListExercisesResponse extends $pb.GeneratedMessage {
  factory ListExercisesResponse({
    $core.Iterable<ExerciseInfo>? exercises,
    PlateProfile? lb,
    PlateProfile? kg,
    $core.Iterable<MuscleInfo>? muscles,
    $core.bool? smallMuscles,
  }) {
    final result = create();
    if (exercises != null) result.exercises.addAll(exercises);
    if (lb != null) result.lb = lb;
    if (kg != null) result.kg = kg;
    if (muscles != null) result.muscles.addAll(muscles);
    if (smallMuscles != null) result.smallMuscles = smallMuscles;
    return result;
  }

  ListExercisesResponse._();

  factory ListExercisesResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListExercisesResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListExercisesResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<ExerciseInfo>(1, _omitFieldNames ? '' : 'exercises',
        subBuilder: ExerciseInfo.create)
    ..aOM<PlateProfile>(2, _omitFieldNames ? '' : 'lb',
        subBuilder: PlateProfile.create)
    ..aOM<PlateProfile>(3, _omitFieldNames ? '' : 'kg',
        subBuilder: PlateProfile.create)
    ..pPM<MuscleInfo>(4, _omitFieldNames ? '' : 'muscles',
        subBuilder: MuscleInfo.create)
    ..aOB(6, _omitFieldNames ? '' : 'smallMuscles')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListExercisesResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListExercisesResponse copyWith(
          void Function(ListExercisesResponse) updates) =>
      super.copyWith((message) => updates(message as ListExercisesResponse))
          as ListExercisesResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListExercisesResponse create() => ListExercisesResponse._();
  @$core.override
  ListExercisesResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListExercisesResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListExercisesResponse>(create);
  static ListExercisesResponse? _defaultInstance;

  /// In the program's order (the picker's).
  @$pb.TagNumber(1)
  $pb.PbList<ExerciseInfo> get exercises => $_getList(0);

  @$pb.TagNumber(2)
  PlateProfile get lb => $_getN(1);
  @$pb.TagNumber(2)
  set lb(PlateProfile value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasLb() => $_has(1);
  @$pb.TagNumber(2)
  void clearLb() => $_clearField(2);
  @$pb.TagNumber(2)
  PlateProfile ensureLb() => $_ensure(1);

  @$pb.TagNumber(3)
  PlateProfile get kg => $_getN(2);
  @$pb.TagNumber(3)
  set kg(PlateProfile value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasKg() => $_has(2);
  @$pb.TagNumber(3)
  void clearKg() => $_clearField(3);
  @$pb.TagNumber(3)
  PlateProfile ensureKg() => $_ensure(2);

  /// In Home's order.
  @$pb.TagNumber(4)
  $pb.PbList<MuscleInfo> get muscles => $_getList(3);

  /// The account counts its sets for small muscles: each exercise's `trains`
  /// is said, and EditProgram works.
  @$pb.TagNumber(6)
  $core.bool get smallMuscles => $_getBF(4);
  @$pb.TagNumber(6)
  set smallMuscles($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(6)
  $core.bool hasSmallMuscles() => $_has(4);
  @$pb.TagNumber(6)
  void clearSmallMuscles() => $_clearField(6);
}

class GetUserRequest extends $pb.GeneratedMessage {
  factory GetUserRequest() => create();

  GetUserRequest._();

  factory GetUserRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetUserRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetUserRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetUserRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetUserRequest copyWith(void Function(GetUserRequest) updates) =>
      super.copyWith((message) => updates(message as GetUserRequest))
          as GetUserRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetUserRequest create() => GetUserRequest._();
  @$core.override
  GetUserRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetUserRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetUserRequest>(create);
  static GetUserRequest? _defaultInstance;
}

class GetUserResponse extends $pb.GeneratedMessage {
  factory GetUserResponse({
    User? user,
    $core.bool? foodUnits,
    $core.bool? needsNewPasskey,
    $core.bool? bodyFigure,
    $core.bool? setOptions,
    $core.bool? revertChanges,
  }) {
    final result = create();
    if (user != null) result.user = user;
    if (foodUnits != null) result.foodUnits = foodUnits;
    if (needsNewPasskey != null) result.needsNewPasskey = needsNewPasskey;
    if (bodyFigure != null) result.bodyFigure = bodyFigure;
    if (setOptions != null) result.setOptions = setOptions;
    if (revertChanges != null) result.revertChanges = revertChanges;
    return result;
  }

  GetUserResponse._();

  factory GetUserResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetUserResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetUserResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<User>(1, _omitFieldNames ? '' : 'user', subBuilder: User.create)
    ..aOB(2, _omitFieldNames ? '' : 'foodUnits')
    ..aOB(3, _omitFieldNames ? '' : 'needsNewPasskey')
    ..aOB(4, _omitFieldNames ? '' : 'bodyFigure')
    ..aOB(5, _omitFieldNames ? '' : 'setOptions')
    ..aOB(6, _omitFieldNames ? '' : 'revertChanges')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetUserResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetUserResponse copyWith(void Function(GetUserResponse) updates) =>
      super.copyWith((message) => updates(message as GetUserResponse))
          as GetUserResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetUserResponse create() => GetUserResponse._();
  @$core.override
  GetUserResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetUserResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetUserResponse>(create);
  static GetUserResponse? _defaultInstance;

  @$pb.TagNumber(1)
  User get user => $_getN(0);
  @$pb.TagNumber(1)
  set user(User value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasUser() => $_has(0);
  @$pb.TagNumber(1)
  void clearUser() => $_clearField(1);
  @$pb.TagNumber(1)
  User ensureUser() => $_ensure(0);

  /// Always true, for apps up to 26.51.2, which offer the choice of food
  /// (FoodUnitConfig, settings.proto) only when told so. Reserve 2 once
  /// MIN_APP_VERSION is past that.
  @$pb.TagNumber(2)
  $core.bool get foodUnits => $_getBF(1);
  @$pb.TagNumber(2)
  set foodUnits($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasFoodUnits() => $_has(1);
  @$pb.TagNumber(2)
  void clearFoodUnits() => $_clearField(2);

  /// Stuck passkeys: remove once none is left (docs/architecture/auth.md);
  /// reserve 3.
  /// Every passkey the user has was made before passkeys were asked to be
  /// discoverable, and isn't synced: a sign-in may never find it, so the
  /// app asks them to add a new one.
  @$pb.TagNumber(3)
  $core.bool get needsNewPasskey => $_getBF(2);
  @$pb.TagNumber(3)
  set needsNewPasskey($core.bool value) => $_setBool(2, value);
  @$pb.TagNumber(3)
  $core.bool hasNeedsNewPasskey() => $_has(2);
  @$pb.TagNumber(3)
  void clearNeedsNewPasskey() => $_clearField(3);

  /// Always true: the apps that first had the body figure (BodyFigureConfig,
  /// settings.proto) offer it only when this is. No app reads it since; it
  /// is reserved once MIN_APP_VERSION passes those apps.
  @$pb.TagNumber(4)
  $core.bool get bodyFigure => $_getBF(3);
  @$pb.TagNumber(4)
  set bodyFigure($core.bool value) => $_setBool(3, value);
  @$pb.TagNumber(4)
  $core.bool hasBodyFigure() => $_has(3);
  @$pb.TagNumber(4)
  void clearBodyFigure() => $_clearField(4);

  /// Every app this server lets in reads a set's pace, interval and style,
  /// sets counted another way than their lift, bands, and a change kept from
  /// now on: the app may write them (MIN_APP_VERSION from 26.52.4).
  @$pb.TagNumber(5)
  $core.bool get setOptions => $_getBF(4);
  @$pb.TagNumber(5)
  set setOptions($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasSetOptions() => $_has(4);
  @$pb.TagNumber(5)
  void clearSetOptions() => $_clearField(5);

  /// Every app this server lets in reads a change taken back (ChangeReverted):
  /// the app may write one (MIN_APP_VERSION from 26.52.5).
  @$pb.TagNumber(6)
  $core.bool get revertChanges => $_getBF(5);
  @$pb.TagNumber(6)
  set revertChanges($core.bool value) => $_setBool(5, value);
  @$pb.TagNumber(6)
  $core.bool hasRevertChanges() => $_has(5);
  @$pb.TagNumber(6)
  void clearRevertChanges() => $_clearField(6);
}

class UpdateMyProfileRequest extends $pb.GeneratedMessage {
  factory UpdateMyProfileRequest({
    $core.String? profileEmoji,
    $core.String? profileColorHex,
    $core.double? bodyWeightKg,
    $fixnum.Int64? bodyWeightMeasuredAtMs,
  }) {
    final result = create();
    if (profileEmoji != null) result.profileEmoji = profileEmoji;
    if (profileColorHex != null) result.profileColorHex = profileColorHex;
    if (bodyWeightKg != null) result.bodyWeightKg = bodyWeightKg;
    if (bodyWeightMeasuredAtMs != null)
      result.bodyWeightMeasuredAtMs = bodyWeightMeasuredAtMs;
    return result;
  }

  UpdateMyProfileRequest._();

  factory UpdateMyProfileRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory UpdateMyProfileRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'UpdateMyProfileRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'profileEmoji')
    ..aOS(2, _omitFieldNames ? '' : 'profileColorHex')
    ..aD(3, _omitFieldNames ? '' : 'bodyWeightKg',
        fieldType: $pb.PbFieldType.OF)
    ..aInt64(4, _omitFieldNames ? '' : 'bodyWeightMeasuredAtMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UpdateMyProfileRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UpdateMyProfileRequest copyWith(
          void Function(UpdateMyProfileRequest) updates) =>
      super.copyWith((message) => updates(message as UpdateMyProfileRequest))
          as UpdateMyProfileRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static UpdateMyProfileRequest create() => UpdateMyProfileRequest._();
  @$core.override
  UpdateMyProfileRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static UpdateMyProfileRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<UpdateMyProfileRequest>(create);
  static UpdateMyProfileRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get profileEmoji => $_getSZ(0);
  @$pb.TagNumber(1)
  set profileEmoji($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasProfileEmoji() => $_has(0);
  @$pb.TagNumber(1)
  void clearProfileEmoji() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get profileColorHex => $_getSZ(1);
  @$pb.TagNumber(2)
  set profileColorHex($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasProfileColorHex() => $_has(1);
  @$pb.TagNumber(2)
  void clearProfileColorHex() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.double get bodyWeightKg => $_getN(2);
  @$pb.TagNumber(3)
  set bodyWeightKg($core.double value) => $_setFloat(2, value);
  @$pb.TagNumber(3)
  $core.bool hasBodyWeightKg() => $_has(2);
  @$pb.TagNumber(3)
  void clearBodyWeightKg() => $_clearField(3);

  /// When Health measured body_weight_kg, unix ms: then it is taken only if
  /// newer than the weight the user has. 0 = the user entered it now, which
  /// always counts.
  @$pb.TagNumber(4)
  $fixnum.Int64 get bodyWeightMeasuredAtMs => $_getI64(3);
  @$pb.TagNumber(4)
  set bodyWeightMeasuredAtMs($fixnum.Int64 value) => $_setInt64(3, value);
  @$pb.TagNumber(4)
  $core.bool hasBodyWeightMeasuredAtMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearBodyWeightMeasuredAtMs() => $_clearField(4);
}

class UpdateMyProfileResponse extends $pb.GeneratedMessage {
  factory UpdateMyProfileResponse({
    User? user,
  }) {
    final result = create();
    if (user != null) result.user = user;
    return result;
  }

  UpdateMyProfileResponse._();

  factory UpdateMyProfileResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory UpdateMyProfileResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'UpdateMyProfileResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<User>(1, _omitFieldNames ? '' : 'user', subBuilder: User.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UpdateMyProfileResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UpdateMyProfileResponse copyWith(
          void Function(UpdateMyProfileResponse) updates) =>
      super.copyWith((message) => updates(message as UpdateMyProfileResponse))
          as UpdateMyProfileResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static UpdateMyProfileResponse create() => UpdateMyProfileResponse._();
  @$core.override
  UpdateMyProfileResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static UpdateMyProfileResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<UpdateMyProfileResponse>(create);
  static UpdateMyProfileResponse? _defaultInstance;

  @$pb.TagNumber(1)
  User get user => $_getN(0);
  @$pb.TagNumber(1)
  set user(User value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasUser() => $_has(0);
  @$pb.TagNumber(1)
  void clearUser() => $_clearField(1);
  @$pb.TagNumber(1)
  User ensureUser() => $_ensure(0);
}

/// A bug or a feature request from the app's Bug/feature page. The app's version and
/// platform come from its headers.
class ReportBugRequest extends $pb.GeneratedMessage {
  factory ReportBugRequest({
    $core.String? title,
    $core.String? body,
    $core.String? logs,
    $core.List<$core.int>? photo,
  }) {
    final result = create();
    if (title != null) result.title = title;
    if (body != null) result.body = body;
    if (logs != null) result.logs = logs;
    if (photo != null) result.photo = photo;
    return result;
  }

  ReportBugRequest._();

  factory ReportBugRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ReportBugRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ReportBugRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'title')
    ..aOS(2, _omitFieldNames ? '' : 'body')
    ..aOS(3, _omitFieldNames ? '' : 'logs')
    ..a<$core.List<$core.int>>(
        4, _omitFieldNames ? '' : 'photo', $pb.PbFieldType.OY)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ReportBugRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ReportBugRequest copyWith(void Function(ReportBugRequest) updates) =>
      super.copyWith((message) => updates(message as ReportBugRequest))
          as ReportBugRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ReportBugRequest create() => ReportBugRequest._();
  @$core.override
  ReportBugRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ReportBugRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ReportBugRequest>(create);
  static ReportBugRequest? _defaultInstance;

  /// What is broken or wanted, in a line: at most 50 characters.
  @$pb.TagNumber(1)
  $core.String get title => $_getSZ(0);
  @$pb.TagNumber(1)
  set title($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasTitle() => $_has(0);
  @$pb.TagNumber(1)
  void clearTitle() => $_clearField(1);

  /// More about it: at most 250 characters.
  @$pb.TagNumber(2)
  $core.String get body => $_getSZ(1);
  @$pb.TagNumber(2)
  set body($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasBody() => $_has(1);
  @$pb.TagNumber(2)
  void clearBody() => $_clearField(2);

  /// The app's log of the last five minutes, one entry a line.
  @$pb.TagNumber(3)
  $core.String get logs => $_getSZ(2);
  @$pb.TagNumber(3)
  set logs($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasLogs() => $_has(2);
  @$pb.TagNumber(3)
  void clearLogs() => $_clearField(3);

  /// A photo of it, if one was added: a JPEG the app made small, at most 1 MB.
  @$pb.TagNumber(4)
  $core.List<$core.int> get photo => $_getN(3);
  @$pb.TagNumber(4)
  set photo($core.List<$core.int> value) => $_setBytes(3, value);
  @$pb.TagNumber(4)
  $core.bool hasPhoto() => $_has(3);
  @$pb.TagNumber(4)
  void clearPhoto() => $_clearField(4);
}

class ReportBugResponse extends $pb.GeneratedMessage {
  factory ReportBugResponse({
    $fixnum.Int64? ticketId,
  }) {
    final result = create();
    if (ticketId != null) result.ticketId = ticketId;
    return result;
  }

  ReportBugResponse._();

  factory ReportBugResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ReportBugResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ReportBugResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aInt64(1, _omitFieldNames ? '' : 'ticketId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ReportBugResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ReportBugResponse copyWith(void Function(ReportBugResponse) updates) =>
      super.copyWith((message) => updates(message as ReportBugResponse))
          as ReportBugResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ReportBugResponse create() => ReportBugResponse._();
  @$core.override
  ReportBugResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ReportBugResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ReportBugResponse>(create);
  static ReportBugResponse? _defaultInstance;

  /// The ticket it became.
  @$pb.TagNumber(1)
  $fixnum.Int64 get ticketId => $_getI64(0);
  @$pb.TagNumber(1)
  set ticketId($fixnum.Int64 value) => $_setInt64(0, value);
  @$pb.TagNumber(1)
  $core.bool hasTicketId() => $_has(0);
  @$pb.TagNumber(1)
  void clearTicketId() => $_clearField(1);
}

/// A bug or a feature request someone sent, and what the owner said back.
class Ticket extends $pb.GeneratedMessage {
  factory Ticket({
    $fixnum.Int64? id,
    $core.String? title,
    $core.String? body,
    $fixnum.Int64? createdAtMs,
    $core.bool? hasPhoto,
    $fixnum.Int64? closedAtMs,
    $core.Iterable<TicketReply>? replies,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (title != null) result.title = title;
    if (body != null) result.body = body;
    if (createdAtMs != null) result.createdAtMs = createdAtMs;
    if (hasPhoto != null) result.hasPhoto = hasPhoto;
    if (closedAtMs != null) result.closedAtMs = closedAtMs;
    if (replies != null) result.replies.addAll(replies);
    return result;
  }

  Ticket._();

  factory Ticket.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory Ticket.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Ticket',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aInt64(1, _omitFieldNames ? '' : 'id')
    ..aOS(2, _omitFieldNames ? '' : 'title')
    ..aOS(3, _omitFieldNames ? '' : 'body')
    ..aInt64(4, _omitFieldNames ? '' : 'createdAtMs')
    ..aOB(5, _omitFieldNames ? '' : 'hasPhoto')
    ..aInt64(6, _omitFieldNames ? '' : 'closedAtMs')
    ..pPM<TicketReply>(7, _omitFieldNames ? '' : 'replies',
        subBuilder: TicketReply.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Ticket clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Ticket copyWith(void Function(Ticket) updates) =>
      super.copyWith((message) => updates(message as Ticket)) as Ticket;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static Ticket create() => Ticket._();
  @$core.override
  Ticket createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static Ticket getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<Ticket>(create);
  static Ticket? _defaultInstance;

  @$pb.TagNumber(1)
  $fixnum.Int64 get id => $_getI64(0);
  @$pb.TagNumber(1)
  set id($fixnum.Int64 value) => $_setInt64(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get title => $_getSZ(1);
  @$pb.TagNumber(2)
  set title($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasTitle() => $_has(1);
  @$pb.TagNumber(2)
  void clearTitle() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get body => $_getSZ(2);
  @$pb.TagNumber(3)
  set body($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasBody() => $_has(2);
  @$pb.TagNumber(3)
  void clearBody() => $_clearField(3);

  @$pb.TagNumber(4)
  $fixnum.Int64 get createdAtMs => $_getI64(3);
  @$pb.TagNumber(4)
  set createdAtMs($fixnum.Int64 value) => $_setInt64(3, value);
  @$pb.TagNumber(4)
  $core.bool hasCreatedAtMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearCreatedAtMs() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.bool get hasPhoto => $_getBF(4);
  @$pb.TagNumber(5)
  set hasPhoto($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasHasPhoto() => $_has(4);
  @$pb.TagNumber(5)
  void clearHasPhoto() => $_clearField(5);

  /// When the owner closed it; 0 while it is open.
  @$pb.TagNumber(6)
  $fixnum.Int64 get closedAtMs => $_getI64(5);
  @$pb.TagNumber(6)
  set closedAtMs($fixnum.Int64 value) => $_setInt64(5, value);
  @$pb.TagNumber(6)
  $core.bool hasClosedAtMs() => $_has(5);
  @$pb.TagNumber(6)
  void clearClosedAtMs() => $_clearField(6);

  /// Oldest first.
  @$pb.TagNumber(7)
  $pb.PbList<TicketReply> get replies => $_getList(6);
}

/// Something the owner said on a ticket.
class TicketReply extends $pb.GeneratedMessage {
  factory TicketReply({
    $core.String? body,
    $fixnum.Int64? atMs,
  }) {
    final result = create();
    if (body != null) result.body = body;
    if (atMs != null) result.atMs = atMs;
    return result;
  }

  TicketReply._();

  factory TicketReply.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory TicketReply.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'TicketReply',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'body')
    ..aInt64(2, _omitFieldNames ? '' : 'atMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TicketReply clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TicketReply copyWith(void Function(TicketReply) updates) =>
      super.copyWith((message) => updates(message as TicketReply))
          as TicketReply;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static TicketReply create() => TicketReply._();
  @$core.override
  TicketReply createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static TicketReply getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<TicketReply>(create);
  static TicketReply? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get body => $_getSZ(0);
  @$pb.TagNumber(1)
  set body($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasBody() => $_has(0);
  @$pb.TagNumber(1)
  void clearBody() => $_clearField(1);

  @$pb.TagNumber(2)
  $fixnum.Int64 get atMs => $_getI64(1);
  @$pb.TagNumber(2)
  set atMs($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasAtMs() => $_has(1);
  @$pb.TagNumber(2)
  void clearAtMs() => $_clearField(2);
}

/// A motivational quote someone suggested.
class Quote extends $pb.GeneratedMessage {
  factory Quote({
    $fixnum.Int64? id,
    $core.String? text,
    $core.String? username,
    QuoteStatus? status,
    $fixnum.Int64? createdAtMs,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (text != null) result.text = text;
    if (username != null) result.username = username;
    if (status != null) result.status = status;
    if (createdAtMs != null) result.createdAtMs = createdAtMs;
    return result;
  }

  Quote._();

  factory Quote.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory Quote.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Quote',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aInt64(1, _omitFieldNames ? '' : 'id')
    ..aOS(2, _omitFieldNames ? '' : 'text')
    ..aOS(3, _omitFieldNames ? '' : 'username')
    ..aE<QuoteStatus>(4, _omitFieldNames ? '' : 'status',
        enumValues: QuoteStatus.values)
    ..aInt64(5, _omitFieldNames ? '' : 'createdAtMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Quote clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Quote copyWith(void Function(Quote) updates) =>
      super.copyWith((message) => updates(message as Quote)) as Quote;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static Quote create() => Quote._();
  @$core.override
  Quote createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static Quote getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<Quote>(create);
  static Quote? _defaultInstance;

  @$pb.TagNumber(1)
  $fixnum.Int64 get id => $_getI64(0);
  @$pb.TagNumber(1)
  set id($fixnum.Int64 value) => $_setInt64(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get text => $_getSZ(1);
  @$pb.TagNumber(2)
  set text($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasText() => $_has(1);
  @$pb.TagNumber(2)
  void clearText() => $_clearField(2);

  /// Who suggested it.
  @$pb.TagNumber(3)
  $core.String get username => $_getSZ(2);
  @$pb.TagNumber(3)
  set username($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasUsername() => $_has(2);
  @$pb.TagNumber(3)
  void clearUsername() => $_clearField(3);

  /// These two only to whoever suggested it, and an admin.
  @$pb.TagNumber(4)
  QuoteStatus get status => $_getN(3);
  @$pb.TagNumber(4)
  set status(QuoteStatus value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasStatus() => $_has(3);
  @$pb.TagNumber(4)
  void clearStatus() => $_clearField(4);

  @$pb.TagNumber(5)
  $fixnum.Int64 get createdAtMs => $_getI64(4);
  @$pb.TagNumber(5)
  set createdAtMs($fixnum.Int64 value) => $_setInt64(4, value);
  @$pb.TagNumber(5)
  $core.bool hasCreatedAtMs() => $_has(4);
  @$pb.TagNumber(5)
  void clearCreatedAtMs() => $_clearField(5);
}

class SuggestQuoteRequest extends $pb.GeneratedMessage {
  factory SuggestQuoteRequest({
    $core.String? text,
  }) {
    final result = create();
    if (text != null) result.text = text;
    return result;
  }

  SuggestQuoteRequest._();

  factory SuggestQuoteRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SuggestQuoteRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SuggestQuoteRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'text')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SuggestQuoteRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SuggestQuoteRequest copyWith(void Function(SuggestQuoteRequest) updates) =>
      super.copyWith((message) => updates(message as SuggestQuoteRequest))
          as SuggestQuoteRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SuggestQuoteRequest create() => SuggestQuoteRequest._();
  @$core.override
  SuggestQuoteRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SuggestQuoteRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SuggestQuoteRequest>(create);
  static SuggestQuoteRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get text => $_getSZ(0);
  @$pb.TagNumber(1)
  set text($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasText() => $_has(0);
  @$pb.TagNumber(1)
  void clearText() => $_clearField(1);
}

class SuggestQuoteResponse extends $pb.GeneratedMessage {
  factory SuggestQuoteResponse({
    Quote? quote,
  }) {
    final result = create();
    if (quote != null) result.quote = quote;
    return result;
  }

  SuggestQuoteResponse._();

  factory SuggestQuoteResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SuggestQuoteResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SuggestQuoteResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<Quote>(1, _omitFieldNames ? '' : 'quote', subBuilder: Quote.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SuggestQuoteResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SuggestQuoteResponse copyWith(void Function(SuggestQuoteResponse) updates) =>
      super.copyWith((message) => updates(message as SuggestQuoteResponse))
          as SuggestQuoteResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SuggestQuoteResponse create() => SuggestQuoteResponse._();
  @$core.override
  SuggestQuoteResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SuggestQuoteResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SuggestQuoteResponse>(create);
  static SuggestQuoteResponse? _defaultInstance;

  @$pb.TagNumber(1)
  Quote get quote => $_getN(0);
  @$pb.TagNumber(1)
  set quote(Quote value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasQuote() => $_has(0);
  @$pb.TagNumber(1)
  void clearQuote() => $_clearField(1);
  @$pb.TagNumber(1)
  Quote ensureQuote() => $_ensure(0);
}

class ListMyQuotesRequest extends $pb.GeneratedMessage {
  factory ListMyQuotesRequest() => create();

  ListMyQuotesRequest._();

  factory ListMyQuotesRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListMyQuotesRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListMyQuotesRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListMyQuotesRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListMyQuotesRequest copyWith(void Function(ListMyQuotesRequest) updates) =>
      super.copyWith((message) => updates(message as ListMyQuotesRequest))
          as ListMyQuotesRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListMyQuotesRequest create() => ListMyQuotesRequest._();
  @$core.override
  ListMyQuotesRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListMyQuotesRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListMyQuotesRequest>(create);
  static ListMyQuotesRequest? _defaultInstance;
}

class ListMyQuotesResponse extends $pb.GeneratedMessage {
  factory ListMyQuotesResponse({
    $core.Iterable<Quote>? quotes,
  }) {
    final result = create();
    if (quotes != null) result.quotes.addAll(quotes);
    return result;
  }

  ListMyQuotesResponse._();

  factory ListMyQuotesResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListMyQuotesResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListMyQuotesResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<Quote>(1, _omitFieldNames ? '' : 'quotes', subBuilder: Quote.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListMyQuotesResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListMyQuotesResponse copyWith(void Function(ListMyQuotesResponse) updates) =>
      super.copyWith((message) => updates(message as ListMyQuotesResponse))
          as ListMyQuotesResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListMyQuotesResponse create() => ListMyQuotesResponse._();
  @$core.override
  ListMyQuotesResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListMyQuotesResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListMyQuotesResponse>(create);
  static ListMyQuotesResponse? _defaultInstance;

  /// Newest first, at most 100.
  @$pb.TagNumber(1)
  $pb.PbList<Quote> get quotes => $_getList(0);
}

class ListQuotesRequest extends $pb.GeneratedMessage {
  factory ListQuotesRequest() => create();

  ListQuotesRequest._();

  factory ListQuotesRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListQuotesRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListQuotesRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListQuotesRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListQuotesRequest copyWith(void Function(ListQuotesRequest) updates) =>
      super.copyWith((message) => updates(message as ListQuotesRequest))
          as ListQuotesRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListQuotesRequest create() => ListQuotesRequest._();
  @$core.override
  ListQuotesRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListQuotesRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListQuotesRequest>(create);
  static ListQuotesRequest? _defaultInstance;
}

class ListQuotesResponse extends $pb.GeneratedMessage {
  factory ListQuotesResponse({
    $core.Iterable<Quote>? quotes,
  }) {
    final result = create();
    if (quotes != null) result.quotes.addAll(quotes);
    return result;
  }

  ListQuotesResponse._();

  factory ListQuotesResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListQuotesResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListQuotesResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<Quote>(1, _omitFieldNames ? '' : 'quotes', subBuilder: Quote.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListQuotesResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListQuotesResponse copyWith(void Function(ListQuotesResponse) updates) =>
      super.copyWith((message) => updates(message as ListQuotesResponse))
          as ListQuotesResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListQuotesResponse create() => ListQuotesResponse._();
  @$core.override
  ListQuotesResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListQuotesResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListQuotesResponse>(create);
  static ListQuotesResponse? _defaultInstance;

  /// The accepted ones, at most 500, picked at random when there are more.
  @$pb.TagNumber(1)
  $pb.PbList<Quote> get quotes => $_getList(0);
}

class GetMyTicketPhotoRequest extends $pb.GeneratedMessage {
  factory GetMyTicketPhotoRequest({
    $fixnum.Int64? ticketId,
  }) {
    final result = create();
    if (ticketId != null) result.ticketId = ticketId;
    return result;
  }

  GetMyTicketPhotoRequest._();

  factory GetMyTicketPhotoRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetMyTicketPhotoRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetMyTicketPhotoRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aInt64(1, _omitFieldNames ? '' : 'ticketId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetMyTicketPhotoRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetMyTicketPhotoRequest copyWith(
          void Function(GetMyTicketPhotoRequest) updates) =>
      super.copyWith((message) => updates(message as GetMyTicketPhotoRequest))
          as GetMyTicketPhotoRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetMyTicketPhotoRequest create() => GetMyTicketPhotoRequest._();
  @$core.override
  GetMyTicketPhotoRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetMyTicketPhotoRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetMyTicketPhotoRequest>(create);
  static GetMyTicketPhotoRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $fixnum.Int64 get ticketId => $_getI64(0);
  @$pb.TagNumber(1)
  set ticketId($fixnum.Int64 value) => $_setInt64(0, value);
  @$pb.TagNumber(1)
  $core.bool hasTicketId() => $_has(0);
  @$pb.TagNumber(1)
  void clearTicketId() => $_clearField(1);
}

class GetMyTicketPhotoResponse extends $pb.GeneratedMessage {
  factory GetMyTicketPhotoResponse({
    $core.List<$core.int>? photo,
  }) {
    final result = create();
    if (photo != null) result.photo = photo;
    return result;
  }

  GetMyTicketPhotoResponse._();

  factory GetMyTicketPhotoResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetMyTicketPhotoResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetMyTicketPhotoResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..a<$core.List<$core.int>>(
        1, _omitFieldNames ? '' : 'photo', $pb.PbFieldType.OY)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetMyTicketPhotoResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetMyTicketPhotoResponse copyWith(
          void Function(GetMyTicketPhotoResponse) updates) =>
      super.copyWith((message) => updates(message as GetMyTicketPhotoResponse))
          as GetMyTicketPhotoResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetMyTicketPhotoResponse create() => GetMyTicketPhotoResponse._();
  @$core.override
  GetMyTicketPhotoResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetMyTicketPhotoResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetMyTicketPhotoResponse>(create);
  static GetMyTicketPhotoResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $core.List<$core.int> get photo => $_getN(0);
  @$pb.TagNumber(1)
  set photo($core.List<$core.int> value) => $_setBytes(0, value);
  @$pb.TagNumber(1)
  $core.bool hasPhoto() => $_has(0);
  @$pb.TagNumber(1)
  void clearPhoto() => $_clearField(1);
}

class ListMyTicketsRequest extends $pb.GeneratedMessage {
  factory ListMyTicketsRequest() => create();

  ListMyTicketsRequest._();

  factory ListMyTicketsRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListMyTicketsRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListMyTicketsRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListMyTicketsRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListMyTicketsRequest copyWith(void Function(ListMyTicketsRequest) updates) =>
      super.copyWith((message) => updates(message as ListMyTicketsRequest))
          as ListMyTicketsRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListMyTicketsRequest create() => ListMyTicketsRequest._();
  @$core.override
  ListMyTicketsRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListMyTicketsRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListMyTicketsRequest>(create);
  static ListMyTicketsRequest? _defaultInstance;
}

class ListMyTicketsResponse extends $pb.GeneratedMessage {
  factory ListMyTicketsResponse({
    $core.Iterable<Ticket>? tickets,
  }) {
    final result = create();
    if (tickets != null) result.tickets.addAll(tickets);
    return result;
  }

  ListMyTicketsResponse._();

  factory ListMyTicketsResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListMyTicketsResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListMyTicketsResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<Ticket>(1, _omitFieldNames ? '' : 'tickets',
        subBuilder: Ticket.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListMyTicketsResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListMyTicketsResponse copyWith(
          void Function(ListMyTicketsResponse) updates) =>
      super.copyWith((message) => updates(message as ListMyTicketsResponse))
          as ListMyTicketsResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListMyTicketsResponse create() => ListMyTicketsResponse._();
  @$core.override
  ListMyTicketsResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListMyTicketsResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListMyTicketsResponse>(create);
  static ListMyTicketsResponse? _defaultInstance;

  /// Newest first, at most 100.
  @$pb.TagNumber(1)
  $pb.PbList<Ticket> get tickets => $_getList(0);
}

class RegisterPushTokenRequest extends $pb.GeneratedMessage {
  factory RegisterPushTokenRequest({
    PushPlatform? platform,
    $core.String? token,
  }) {
    final result = create();
    if (platform != null) result.platform = platform;
    if (token != null) result.token = token;
    return result;
  }

  RegisterPushTokenRequest._();

  factory RegisterPushTokenRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RegisterPushTokenRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RegisterPushTokenRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aE<PushPlatform>(1, _omitFieldNames ? '' : 'platform',
        enumValues: PushPlatform.values)
    ..aOS(2, _omitFieldNames ? '' : 'token')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RegisterPushTokenRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RegisterPushTokenRequest copyWith(
          void Function(RegisterPushTokenRequest) updates) =>
      super.copyWith((message) => updates(message as RegisterPushTokenRequest))
          as RegisterPushTokenRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RegisterPushTokenRequest create() => RegisterPushTokenRequest._();
  @$core.override
  RegisterPushTokenRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RegisterPushTokenRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RegisterPushTokenRequest>(create);
  static RegisterPushTokenRequest? _defaultInstance;

  @$pb.TagNumber(1)
  PushPlatform get platform => $_getN(0);
  @$pb.TagNumber(1)
  set platform(PushPlatform value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasPlatform() => $_has(0);
  @$pb.TagNumber(1)
  void clearPlatform() => $_clearField(1);

  /// The phone's token from that service.
  @$pb.TagNumber(2)
  $core.String get token => $_getSZ(1);
  @$pb.TagNumber(2)
  set token($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasToken() => $_has(1);
  @$pb.TagNumber(2)
  void clearToken() => $_clearField(2);
}

class RegisterPushTokenResponse extends $pb.GeneratedMessage {
  factory RegisterPushTokenResponse() => create();

  RegisterPushTokenResponse._();

  factory RegisterPushTokenResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RegisterPushTokenResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RegisterPushTokenResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RegisterPushTokenResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RegisterPushTokenResponse copyWith(
          void Function(RegisterPushTokenResponse) updates) =>
      super.copyWith((message) => updates(message as RegisterPushTokenResponse))
          as RegisterPushTokenResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RegisterPushTokenResponse create() => RegisterPushTokenResponse._();
  @$core.override
  RegisterPushTokenResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RegisterPushTokenResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RegisterPushTokenResponse>(create);
  static RegisterPushTokenResponse? _defaultInstance;
}

class UnregisterPushTokenRequest extends $pb.GeneratedMessage {
  factory UnregisterPushTokenRequest({
    $core.String? token,
  }) {
    final result = create();
    if (token != null) result.token = token;
    return result;
  }

  UnregisterPushTokenRequest._();

  factory UnregisterPushTokenRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory UnregisterPushTokenRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'UnregisterPushTokenRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'token')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UnregisterPushTokenRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UnregisterPushTokenRequest copyWith(
          void Function(UnregisterPushTokenRequest) updates) =>
      super.copyWith(
              (message) => updates(message as UnregisterPushTokenRequest))
          as UnregisterPushTokenRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static UnregisterPushTokenRequest create() => UnregisterPushTokenRequest._();
  @$core.override
  UnregisterPushTokenRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static UnregisterPushTokenRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<UnregisterPushTokenRequest>(create);
  static UnregisterPushTokenRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get token => $_getSZ(0);
  @$pb.TagNumber(1)
  set token($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasToken() => $_has(0);
  @$pb.TagNumber(1)
  void clearToken() => $_clearField(1);
}

class UnregisterPushTokenResponse extends $pb.GeneratedMessage {
  factory UnregisterPushTokenResponse() => create();

  UnregisterPushTokenResponse._();

  factory UnregisterPushTokenResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory UnregisterPushTokenResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'UnregisterPushTokenResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UnregisterPushTokenResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UnregisterPushTokenResponse copyWith(
          void Function(UnregisterPushTokenResponse) updates) =>
      super.copyWith(
              (message) => updates(message as UnregisterPushTokenResponse))
          as UnregisterPushTokenResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static UnregisterPushTokenResponse create() =>
      UnregisterPushTokenResponse._();
  @$core.override
  UnregisterPushTokenResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static UnregisterPushTokenResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<UnregisterPushTokenResponse>(create);
  static UnregisterPushTokenResponse? _defaultInstance;
}

const $core.bool _omitFieldNames =
    $core.bool.fromEnvironment('protobuf.omit_field_names');
const $core.bool _omitMessageNames =
    $core.bool.fromEnvironment('protobuf.omit_message_names');
