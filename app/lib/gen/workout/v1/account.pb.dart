// This is a generated file - do not edit.
//
// Generated from workout/v1/account.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports

import 'dart:core' as $core;

import 'package:fixnum/fixnum.dart' as $fixnum;
import 'package:protobuf/protobuf.dart' as $pb;

import 'group.pb.dart' as $2;
import 'settings.pbenum.dart' as $3;
import 'workout.pb.dart' as $1;

export 'package:protobuf/protobuf.dart' show GeneratedMessageGenericExtensions;

/// History brought in from elsewhere, as it was: finished workouts, and the
/// starting weights of lifts never done. Plans read the workouts like any
/// others; nothing else is recomputed from it.
class ImportHistory extends $pb.GeneratedMessage {
  factory ImportHistory({
    $core.Iterable<ImportedWorkout>? workouts,
    $core.Iterable<$1.ExerciseWeight>? startingWeights,
  }) {
    final result = create();
    if (workouts != null) result.workouts.addAll(workouts);
    if (startingWeights != null) result.startingWeights.addAll(startingWeights);
    return result;
  }

  ImportHistory._();

  factory ImportHistory.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ImportHistory.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ImportHistory',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<ImportedWorkout>(1, _omitFieldNames ? '' : 'workouts',
        subBuilder: ImportedWorkout.create)
    ..pPM<$1.ExerciseWeight>(3, _omitFieldNames ? '' : 'startingWeights',
        subBuilder: $1.ExerciseWeight.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ImportHistory clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ImportHistory copyWith(void Function(ImportHistory) updates) =>
      super.copyWith((message) => updates(message as ImportHistory))
          as ImportHistory;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ImportHistory create() => ImportHistory._();
  @$core.override
  ImportHistory createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ImportHistory getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ImportHistory>(create);
  static ImportHistory? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<ImportedWorkout> get workouts => $_getList(0);

  @$pb.TagNumber(3)
  $pb.PbList<$1.ExerciseWeight> get startingWeights => $_getList(1);
}

class ImportHistoryResponse extends $pb.GeneratedMessage {
  factory ImportHistoryResponse() => create();

  ImportHistoryResponse._();

  factory ImportHistoryResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ImportHistoryResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ImportHistoryResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ImportHistoryResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ImportHistoryResponse copyWith(
          void Function(ImportHistoryResponse) updates) =>
      super.copyWith((message) => updates(message as ImportHistoryResponse))
          as ImportHistoryResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ImportHistoryResponse create() => ImportHistoryResponse._();
  @$core.override
  ImportHistoryResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ImportHistoryResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ImportHistoryResponse>(create);
  static ImportHistoryResponse? _defaultInstance;
}

class PreviewImportRequest extends $pb.GeneratedMessage {
  factory PreviewImportRequest({
    $core.String? csv,
    $3.WeightUnit? unit,
    $core.int? utcOffsetSeconds,
    $core.bool? unitChosen,
  }) {
    final result = create();
    if (csv != null) result.csv = csv;
    if (unit != null) result.unit = unit;
    if (utcOffsetSeconds != null) result.utcOffsetSeconds = utcOffsetSeconds;
    if (unitChosen != null) result.unitChosen = unitChosen;
    return result;
  }

  PreviewImportRequest._();

  factory PreviewImportRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory PreviewImportRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PreviewImportRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'csv')
    ..aE<$3.WeightUnit>(2, _omitFieldNames ? '' : 'unit',
        enumValues: $3.WeightUnit.values)
    ..aI(3, _omitFieldNames ? '' : 'utcOffsetSeconds')
    ..aOB(4, _omitFieldNames ? '' : 'unitChosen')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PreviewImportRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PreviewImportRequest copyWith(void Function(PreviewImportRequest) updates) =>
      super.copyWith((message) => updates(message as PreviewImportRequest))
          as PreviewImportRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static PreviewImportRequest create() => PreviewImportRequest._();
  @$core.override
  PreviewImportRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static PreviewImportRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PreviewImportRequest>(create);
  static PreviewImportRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get csv => $_getSZ(0);
  @$pb.TagNumber(1)
  set csv($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasCsv() => $_has(0);
  @$pb.TagNumber(1)
  void clearCsv() => $_clearField(1);

  /// What an export that doesn't say records its weights in.
  @$pb.TagNumber(2)
  $3.WeightUnit get unit => $_getN(1);
  @$pb.TagNumber(2)
  set unit($3.WeightUnit value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasUnit() => $_has(1);
  @$pb.TagNumber(2)
  void clearUnit() => $_clearField(2);

  /// The phone's offset from UTC, in seconds east: exports write local
  /// times.
  @$pb.TagNumber(3)
  $core.int get utcOffsetSeconds => $_getIZ(2);
  @$pb.TagNumber(3)
  set utcOffsetSeconds($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasUtcOffsetSeconds() => $_has(2);
  @$pb.TagNumber(3)
  void clearUtcOffsetSeconds() => $_clearField(3);

  /// The person picked `unit`: the weights are in it, whatever the file
  /// says.
  @$pb.TagNumber(4)
  $core.bool get unitChosen => $_getBF(3);
  @$pb.TagNumber(4)
  set unitChosen($core.bool value) => $_setBool(3, value);
  @$pb.TagNumber(4)
  $core.bool hasUnitChosen() => $_has(3);
  @$pb.TagNumber(4)
  void clearUnitChosen() => $_clearField(4);
}

class PreviewImportResponse extends $pb.GeneratedMessage {
  factory PreviewImportResponse({
    $core.String? source,
    $core.int? workouts,
    $core.int? sets,
    $fixnum.Int64? firstAtMs,
    $fixnum.Int64? lastAtMs,
    $core.int? alreadyHere,
    $core.Iterable<ImportedExercise>? exercises,
    $core.Iterable<$core.String>? problems,
    $core.bool? unitGiven,
    $core.String? heaviestExercise,
    $core.double? heaviestWeight,
    $core.int? heaviestReps,
    $3.WeightUnit? unit,
  }) {
    final result = create();
    if (source != null) result.source = source;
    if (workouts != null) result.workouts = workouts;
    if (sets != null) result.sets = sets;
    if (firstAtMs != null) result.firstAtMs = firstAtMs;
    if (lastAtMs != null) result.lastAtMs = lastAtMs;
    if (alreadyHere != null) result.alreadyHere = alreadyHere;
    if (exercises != null) result.exercises.addAll(exercises);
    if (problems != null) result.problems.addAll(problems);
    if (unitGiven != null) result.unitGiven = unitGiven;
    if (heaviestExercise != null) result.heaviestExercise = heaviestExercise;
    if (heaviestWeight != null) result.heaviestWeight = heaviestWeight;
    if (heaviestReps != null) result.heaviestReps = heaviestReps;
    if (unit != null) result.unit = unit;
    return result;
  }

  PreviewImportResponse._();

  factory PreviewImportResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory PreviewImportResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PreviewImportResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'source')
    ..aI(2, _omitFieldNames ? '' : 'workouts')
    ..aI(3, _omitFieldNames ? '' : 'sets')
    ..aInt64(4, _omitFieldNames ? '' : 'firstAtMs')
    ..aInt64(5, _omitFieldNames ? '' : 'lastAtMs')
    ..aI(6, _omitFieldNames ? '' : 'alreadyHere')
    ..pPM<ImportedExercise>(7, _omitFieldNames ? '' : 'exercises',
        subBuilder: ImportedExercise.create)
    ..pPS(8, _omitFieldNames ? '' : 'problems')
    ..aOB(9, _omitFieldNames ? '' : 'unitGiven')
    ..aOS(10, _omitFieldNames ? '' : 'heaviestExercise')
    ..aD(11, _omitFieldNames ? '' : 'heaviestWeight',
        fieldType: $pb.PbFieldType.OF)
    ..aI(12, _omitFieldNames ? '' : 'heaviestReps')
    ..aE<$3.WeightUnit>(13, _omitFieldNames ? '' : 'unit',
        enumValues: $3.WeightUnit.values)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PreviewImportResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PreviewImportResponse copyWith(
          void Function(PreviewImportResponse) updates) =>
      super.copyWith((message) => updates(message as PreviewImportResponse))
          as PreviewImportResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static PreviewImportResponse create() => PreviewImportResponse._();
  @$core.override
  PreviewImportResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static PreviewImportResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PreviewImportResponse>(create);
  static PreviewImportResponse? _defaultInstance;

  /// "strong", "hevy" or "stronglifts".
  @$pb.TagNumber(1)
  $core.String get source => $_getSZ(0);
  @$pb.TagNumber(1)
  set source($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSource() => $_has(0);
  @$pb.TagNumber(1)
  void clearSource() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get workouts => $_getIZ(1);
  @$pb.TagNumber(2)
  set workouts($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasWorkouts() => $_has(1);
  @$pb.TagNumber(2)
  void clearWorkouts() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get sets => $_getIZ(2);
  @$pb.TagNumber(3)
  set sets($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasSets() => $_has(2);
  @$pb.TagNumber(3)
  void clearSets() => $_clearField(3);

  /// The first and last workout's start (Unix seconds).
  @$pb.TagNumber(4)
  $fixnum.Int64 get firstAtMs => $_getI64(3);
  @$pb.TagNumber(4)
  set firstAtMs($fixnum.Int64 value) => $_setInt64(3, value);
  @$pb.TagNumber(4)
  $core.bool hasFirstAtMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearFirstAtMs() => $_clearField(4);

  @$pb.TagNumber(5)
  $fixnum.Int64 get lastAtMs => $_getI64(4);
  @$pb.TagNumber(5)
  set lastAtMs($fixnum.Int64 value) => $_setInt64(4, value);
  @$pb.TagNumber(5)
  $core.bool hasLastAtMs() => $_has(4);
  @$pb.TagNumber(5)
  void clearLastAtMs() => $_clearField(5);

  /// Workouts the account has already (by when they started): left out.
  @$pb.TagNumber(6)
  $core.int get alreadyHere => $_getIZ(5);
  @$pb.TagNumber(6)
  set alreadyHere($core.int value) => $_setSignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasAlreadyHere() => $_has(5);
  @$pb.TagNumber(6)
  void clearAlreadyHere() => $_clearField(6);

  /// In the order the export first does them.
  @$pb.TagNumber(7)
  $pb.PbList<ImportedExercise> get exercises => $_getList(6);

  /// Rows that couldn't be read, and why: the first few.
  @$pb.TagNumber(8)
  $pb.PbList<$core.String> get problems => $_getList(7);

  /// The export says its unit; otherwise its weights are read as `unit`.
  @$pb.TagNumber(9)
  $core.bool get unitGiven => $_getBF(8);
  @$pb.TagNumber(9)
  set unitGiven($core.bool value) => $_setBool(8, value);
  @$pb.TagNumber(9)
  $core.bool hasUnitGiven() => $_has(8);
  @$pb.TagNumber(9)
  void clearUnitGiven() => $_clearField(9);

  /// Its heaviest set, its weight as the file writes it (in no unit): so
  /// whoever picks the unit sees what each would make of it.
  @$pb.TagNumber(10)
  $core.String get heaviestExercise => $_getSZ(9);
  @$pb.TagNumber(10)
  set heaviestExercise($core.String value) => $_setString(9, value);
  @$pb.TagNumber(10)
  $core.bool hasHeaviestExercise() => $_has(9);
  @$pb.TagNumber(10)
  void clearHeaviestExercise() => $_clearField(10);

  @$pb.TagNumber(11)
  $core.double get heaviestWeight => $_getN(10);
  @$pb.TagNumber(11)
  set heaviestWeight($core.double value) => $_setFloat(10, value);
  @$pb.TagNumber(11)
  $core.bool hasHeaviestWeight() => $_has(10);
  @$pb.TagNumber(11)
  void clearHeaviestWeight() => $_clearField(11);

  @$pb.TagNumber(12)
  $core.int get heaviestReps => $_getIZ(11);
  @$pb.TagNumber(12)
  set heaviestReps($core.int value) => $_setSignedInt32(11, value);
  @$pb.TagNumber(12)
  $core.bool hasHeaviestReps() => $_has(11);
  @$pb.TagNumber(12)
  void clearHeaviestReps() => $_clearField(12);

  /// The unit its weights were read in: the one picked, or the one the
  /// file says, or `unit`.
  @$pb.TagNumber(13)
  $3.WeightUnit get unit => $_getN(12);
  @$pb.TagNumber(13)
  set unit($3.WeightUnit value) => $_setField(13, value);
  @$pb.TagNumber(13)
  $core.bool hasUnit() => $_has(12);
  @$pb.TagNumber(13)
  void clearUnit() => $_clearField(13);
}

class ImportedExercise extends $pb.GeneratedMessage {
  factory ImportedExercise({
    $core.String? name,
    $core.int? sessions,
    $core.int? sets,
    $core.String? exercise,
    ExerciseDraft? draft,
  }) {
    final result = create();
    if (name != null) result.name = name;
    if (sessions != null) result.sessions = sessions;
    if (sets != null) result.sets = sets;
    if (exercise != null) result.exercise = exercise;
    if (draft != null) result.draft = draft;
    return result;
  }

  ImportedExercise._();

  factory ImportedExercise.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ImportedExercise.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ImportedExercise',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'name')
    ..aI(2, _omitFieldNames ? '' : 'sessions')
    ..aI(3, _omitFieldNames ? '' : 'sets')
    ..aOS(4, _omitFieldNames ? '' : 'exercise')
    ..aOM<ExerciseDraft>(5, _omitFieldNames ? '' : 'draft',
        subBuilder: ExerciseDraft.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ImportedExercise clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ImportedExercise copyWith(void Function(ImportedExercise) updates) =>
      super.copyWith((message) => updates(message as ImportedExercise))
          as ImportedExercise;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ImportedExercise create() => ImportedExercise._();
  @$core.override
  ImportedExercise createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ImportedExercise getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ImportedExercise>(create);
  static ImportedExercise? _defaultInstance;

  /// As the other app calls it.
  @$pb.TagNumber(1)
  $core.String get name => $_getSZ(0);
  @$pb.TagNumber(1)
  set name($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasName() => $_has(0);
  @$pb.TagNumber(1)
  void clearName() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get sessions => $_getIZ(1);
  @$pb.TagNumber(2)
  set sessions($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSessions() => $_has(1);
  @$pb.TagNumber(2)
  void clearSessions() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get sets => $_getIZ(2);
  @$pb.TagNumber(3)
  set sets($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasSets() => $_has(2);
  @$pb.TagNumber(3)
  void clearSets() => $_clearField(3);

  /// The account's lift it is, or empty: none is, and `draft` is the lift
  /// of its own it would be.
  @$pb.TagNumber(4)
  $core.String get exercise => $_getSZ(3);
  @$pb.TagNumber(4)
  set exercise($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasExercise() => $_has(3);
  @$pb.TagNumber(4)
  void clearExercise() => $_clearField(4);

  @$pb.TagNumber(5)
  ExerciseDraft get draft => $_getN(4);
  @$pb.TagNumber(5)
  set draft(ExerciseDraft value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasDraft() => $_has(4);
  @$pb.TagNumber(5)
  void clearDraft() => $_clearField(5);
  @$pb.TagNumber(5)
  ExerciseDraft ensureDraft() => $_ensure(4);
}

/// A lift of the account's own, as the person makes it: the app's new
/// exercise screen, and the importer's guess for an exercise it doesn't
/// know.
class ExerciseDraft extends $pb.GeneratedMessage {
  factory ExerciseDraft({
    $core.String? key,
    $core.String? name,
    $core.String? shortName,
    $1.EquipmentKind? equipment,
    $1.Measure? measure,
    $core.Iterable<$1.MuscleWeight>? weights,
    $core.bool? perSide,
    $core.String? description,
    $core.String? like,
  }) {
    final result = create();
    if (key != null) result.key = key;
    if (name != null) result.name = name;
    if (shortName != null) result.shortName = shortName;
    if (equipment != null) result.equipment = equipment;
    if (measure != null) result.measure = measure;
    if (weights != null) result.weights.addAll(weights);
    if (perSide != null) result.perSide = perSide;
    if (description != null) result.description = description;
    if (like != null) result.like = like;
    return result;
  }

  ExerciseDraft._();

  factory ExerciseDraft.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ExerciseDraft.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ExerciseDraft',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'key')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aOS(3, _omitFieldNames ? '' : 'shortName')
    ..aE<$1.EquipmentKind>(4, _omitFieldNames ? '' : 'equipment',
        enumValues: $1.EquipmentKind.values)
    ..aE<$1.Measure>(5, _omitFieldNames ? '' : 'measure',
        enumValues: $1.Measure.values)
    ..pPM<$1.MuscleWeight>(7, _omitFieldNames ? '' : 'weights',
        subBuilder: $1.MuscleWeight.create)
    ..aOB(8, _omitFieldNames ? '' : 'perSide')
    ..aOS(9, _omitFieldNames ? '' : 'description')
    ..aOS(10, _omitFieldNames ? '' : 'like')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseDraft clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExerciseDraft copyWith(void Function(ExerciseDraft) updates) =>
      super.copyWith((message) => updates(message as ExerciseDraft))
          as ExerciseDraft;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ExerciseDraft create() => ExerciseDraft._();
  @$core.override
  ExerciseDraft createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ExerciseDraft getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ExerciseDraft>(create);
  static ExerciseDraft? _defaultInstance;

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
  $1.EquipmentKind get equipment => $_getN(3);
  @$pb.TagNumber(4)
  set equipment($1.EquipmentKind value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasEquipment() => $_has(3);
  @$pb.TagNumber(4)
  void clearEquipment() => $_clearField(4);

  @$pb.TagNumber(5)
  $1.Measure get measure => $_getN(4);
  @$pb.TagNumber(5)
  set measure($1.Measure value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasMeasure() => $_has(4);
  @$pb.TagNumber(5)
  void clearMeasure() => $_clearField(5);

  @$pb.TagNumber(7)
  $pb.PbList<$1.MuscleWeight> get weights => $_getList(5);

  @$pb.TagNumber(8)
  $core.bool get perSide => $_getBF(6);
  @$pb.TagNumber(8)
  set perSide($core.bool value) => $_setBool(6, value);
  @$pb.TagNumber(8)
  $core.bool hasPerSide() => $_has(6);
  @$pb.TagNumber(8)
  void clearPerSide() => $_clearField(8);

  @$pb.TagNumber(9)
  $core.String get description => $_getSZ(7);
  @$pb.TagNumber(9)
  set description($core.String value) => $_setString(7, value);
  @$pb.TagNumber(9)
  $core.bool hasDescription() => $_has(7);
  @$pb.TagNumber(9)
  void clearDescription() => $_clearField(9);

  /// A lift of the program's whose usual settings it starts with ("" for
  /// the programme's defaults).
  @$pb.TagNumber(10)
  $core.String get like => $_getSZ(8);
  @$pb.TagNumber(10)
  set like($core.String value) => $_setString(8, value);
  @$pb.TagNumber(10)
  $core.bool hasLike() => $_has(8);
  @$pb.TagNumber(10)
  void clearLike() => $_clearField(10);
}

class ImportFileRequest extends $pb.GeneratedMessage {
  factory ImportFileRequest({
    $core.String? csv,
    $3.WeightUnit? unit,
    $core.int? utcOffsetSeconds,
    $core.Iterable<$core.MapEntry<$core.String, $core.String>>? exercises,
    $core.Iterable<ExerciseDraft>? newExercises,
    $core.bool? unitChosen,
  }) {
    final result = create();
    if (csv != null) result.csv = csv;
    if (unit != null) result.unit = unit;
    if (utcOffsetSeconds != null) result.utcOffsetSeconds = utcOffsetSeconds;
    if (exercises != null) result.exercises.addEntries(exercises);
    if (newExercises != null) result.newExercises.addAll(newExercises);
    if (unitChosen != null) result.unitChosen = unitChosen;
    return result;
  }

  ImportFileRequest._();

  factory ImportFileRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ImportFileRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ImportFileRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'csv')
    ..aE<$3.WeightUnit>(2, _omitFieldNames ? '' : 'unit',
        enumValues: $3.WeightUnit.values)
    ..aI(3, _omitFieldNames ? '' : 'utcOffsetSeconds')
    ..m<$core.String, $core.String>(4, _omitFieldNames ? '' : 'exercises',
        entryClassName: 'ImportFileRequest.ExercisesEntry',
        keyFieldType: $pb.PbFieldType.OS,
        valueFieldType: $pb.PbFieldType.OS,
        packageName: const $pb.PackageName('workout.v1'))
    ..pPM<ExerciseDraft>(5, _omitFieldNames ? '' : 'newExercises',
        subBuilder: ExerciseDraft.create)
    ..aOB(6, _omitFieldNames ? '' : 'unitChosen')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ImportFileRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ImportFileRequest copyWith(void Function(ImportFileRequest) updates) =>
      super.copyWith((message) => updates(message as ImportFileRequest))
          as ImportFileRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ImportFileRequest create() => ImportFileRequest._();
  @$core.override
  ImportFileRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ImportFileRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ImportFileRequest>(create);
  static ImportFileRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get csv => $_getSZ(0);
  @$pb.TagNumber(1)
  set csv($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasCsv() => $_has(0);
  @$pb.TagNumber(1)
  void clearCsv() => $_clearField(1);

  @$pb.TagNumber(2)
  $3.WeightUnit get unit => $_getN(1);
  @$pb.TagNumber(2)
  set unit($3.WeightUnit value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasUnit() => $_has(1);
  @$pb.TagNumber(2)
  void clearUnit() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get utcOffsetSeconds => $_getIZ(2);
  @$pb.TagNumber(3)
  set utcOffsetSeconds($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasUtcOffsetSeconds() => $_has(2);
  @$pb.TagNumber(3)
  void clearUtcOffsetSeconds() => $_clearField(3);

  /// Each of the export's exercises (by its name) as the account's lift (a
  /// key it has, or one of `new_exercises`); one not named, or named "", is
  /// left out.
  @$pb.TagNumber(4)
  $pb.PbMap<$core.String, $core.String> get exercises => $_getMap(3);

  /// Lifts of the account's own to add first.
  @$pb.TagNumber(5)
  $pb.PbList<ExerciseDraft> get newExercises => $_getList(4);

  /// As in PreviewImportRequest: `unit` holds whatever the file says.
  @$pb.TagNumber(6)
  $core.bool get unitChosen => $_getBF(5);
  @$pb.TagNumber(6)
  set unitChosen($core.bool value) => $_setBool(5, value);
  @$pb.TagNumber(6)
  $core.bool hasUnitChosen() => $_has(5);
  @$pb.TagNumber(6)
  void clearUnitChosen() => $_clearField(6);
}

class ImportFileResponse extends $pb.GeneratedMessage {
  factory ImportFileResponse({
    $core.int? workouts,
    $core.int? sets,
    $core.int? alreadyHere,
  }) {
    final result = create();
    if (workouts != null) result.workouts = workouts;
    if (sets != null) result.sets = sets;
    if (alreadyHere != null) result.alreadyHere = alreadyHere;
    return result;
  }

  ImportFileResponse._();

  factory ImportFileResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ImportFileResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ImportFileResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aI(1, _omitFieldNames ? '' : 'workouts')
    ..aI(2, _omitFieldNames ? '' : 'sets')
    ..aI(3, _omitFieldNames ? '' : 'alreadyHere')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ImportFileResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ImportFileResponse copyWith(void Function(ImportFileResponse) updates) =>
      super.copyWith((message) => updates(message as ImportFileResponse))
          as ImportFileResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ImportFileResponse create() => ImportFileResponse._();
  @$core.override
  ImportFileResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ImportFileResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ImportFileResponse>(create);
  static ImportFileResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get workouts => $_getIZ(0);
  @$pb.TagNumber(1)
  set workouts($core.int value) => $_setSignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkouts() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkouts() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get sets => $_getIZ(1);
  @$pb.TagNumber(2)
  set sets($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSets() => $_has(1);
  @$pb.TagNumber(2)
  void clearSets() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get alreadyHere => $_getIZ(2);
  @$pb.TagNumber(3)
  set alreadyHere($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasAlreadyHere() => $_has(2);
  @$pb.TagNumber(3)
  void clearAlreadyHere() => $_clearField(3);
}

/// A lift an import made of its own, sorted out: still a lift of its own
/// (`into` ""), or one of the account's other lifts, its workouts with it.
class SortExerciseRequest extends $pb.GeneratedMessage {
  factory SortExerciseRequest({
    $core.String? exercise,
    $core.String? into,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    if (into != null) result.into = into;
    return result;
  }

  SortExerciseRequest._();

  factory SortExerciseRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SortExerciseRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SortExerciseRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'exercise')
    ..aOS(2, _omitFieldNames ? '' : 'into')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SortExerciseRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SortExerciseRequest copyWith(void Function(SortExerciseRequest) updates) =>
      super.copyWith((message) => updates(message as SortExerciseRequest))
          as SortExerciseRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SortExerciseRequest create() => SortExerciseRequest._();
  @$core.override
  SortExerciseRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SortExerciseRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SortExerciseRequest>(create);
  static SortExerciseRequest? _defaultInstance;

  /// The lift's key.
  @$pb.TagNumber(1)
  $core.String get exercise => $_getSZ(0);
  @$pb.TagNumber(1)
  set exercise($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasExercise() => $_has(0);
  @$pb.TagNumber(1)
  void clearExercise() => $_clearField(1);

  /// The lift it is, by key; "" to keep it as it is.
  @$pb.TagNumber(2)
  $core.String get into => $_getSZ(1);
  @$pb.TagNumber(2)
  set into($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasInto() => $_has(1);
  @$pb.TagNumber(2)
  void clearInto() => $_clearField(2);
}

class SortExerciseResponse extends $pb.GeneratedMessage {
  factory SortExerciseResponse({
    $core.int? workouts,
  }) {
    final result = create();
    if (workouts != null) result.workouts = workouts;
    return result;
  }

  SortExerciseResponse._();

  factory SortExerciseResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SortExerciseResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SortExerciseResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aI(1, _omitFieldNames ? '' : 'workouts')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SortExerciseResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SortExerciseResponse copyWith(void Function(SortExerciseResponse) updates) =>
      super.copyWith((message) => updates(message as SortExerciseResponse))
          as SortExerciseResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SortExerciseResponse create() => SortExerciseResponse._();
  @$core.override
  SortExerciseResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SortExerciseResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SortExerciseResponse>(create);
  static SortExerciseResponse? _defaultInstance;

  /// Workouts that now count for `into`.
  @$pb.TagNumber(1)
  $core.int get workouts => $_getIZ(0);
  @$pb.TagNumber(1)
  set workouts($core.int value) => $_setSignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkouts() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkouts() => $_clearField(1);
}

/// A finished workout with everything recorded in it.
class ImportedWorkout extends $pb.GeneratedMessage {
  factory ImportedWorkout({
    $1.Workout? workout,
    $core.Iterable<$1.ProposedSet>? proposedSets,
    $core.Iterable<$1.CompletedSet>? completedSets,
    $core.Iterable<$1.WorkoutHeartRatePoint>? heartRate,
    $core.Iterable<$1.ExerciseLog>? exerciseLogs,
  }) {
    final result = create();
    if (workout != null) result.workout = workout;
    if (proposedSets != null) result.proposedSets.addAll(proposedSets);
    if (completedSets != null) result.completedSets.addAll(completedSets);
    if (heartRate != null) result.heartRate.addAll(heartRate);
    if (exerciseLogs != null) result.exerciseLogs.addAll(exerciseLogs);
    return result;
  }

  ImportedWorkout._();

  factory ImportedWorkout.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ImportedWorkout.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ImportedWorkout',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<$1.Workout>(1, _omitFieldNames ? '' : 'workout',
        subBuilder: $1.Workout.create)
    ..pPM<$1.ProposedSet>(2, _omitFieldNames ? '' : 'proposedSets',
        subBuilder: $1.ProposedSet.create)
    ..pPM<$1.CompletedSet>(3, _omitFieldNames ? '' : 'completedSets',
        subBuilder: $1.CompletedSet.create)
    ..pPM<$1.WorkoutHeartRatePoint>(4, _omitFieldNames ? '' : 'heartRate',
        subBuilder: $1.WorkoutHeartRatePoint.create)
    ..pPM<$1.ExerciseLog>(5, _omitFieldNames ? '' : 'exerciseLogs',
        subBuilder: $1.ExerciseLog.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ImportedWorkout clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ImportedWorkout copyWith(void Function(ImportedWorkout) updates) =>
      super.copyWith((message) => updates(message as ImportedWorkout))
          as ImportedWorkout;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ImportedWorkout create() => ImportedWorkout._();
  @$core.override
  ImportedWorkout createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ImportedWorkout getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ImportedWorkout>(create);
  static ImportedWorkout? _defaultInstance;

  @$pb.TagNumber(1)
  $1.Workout get workout => $_getN(0);
  @$pb.TagNumber(1)
  set workout($1.Workout value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkout() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkout() => $_clearField(1);
  @$pb.TagNumber(1)
  $1.Workout ensureWorkout() => $_ensure(0);

  @$pb.TagNumber(2)
  $pb.PbList<$1.ProposedSet> get proposedSets => $_getList(1);

  @$pb.TagNumber(3)
  $pb.PbList<$1.CompletedSet> get completedSets => $_getList(2);

  @$pb.TagNumber(4)
  $pb.PbList<$1.WorkoutHeartRatePoint> get heartRate => $_getList(3);

  @$pb.TagNumber(5)
  $pb.PbList<$1.ExerciseLog> get exerciseLogs => $_getList(4);
}

enum SyncRequest_Kind { heartbeat, open, events, notSet }

class SyncRequest extends $pb.GeneratedMessage {
  factory SyncRequest({
    Heartbeat? heartbeat,
    SyncOpen? open,
    $core.List<$core.int>? events,
  }) {
    final result = create();
    if (heartbeat != null) result.heartbeat = heartbeat;
    if (open != null) result.open = open;
    if (events != null) result.events = events;
    return result;
  }

  SyncRequest._();

  factory SyncRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SyncRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static const $core.Map<$core.int, SyncRequest_Kind> _SyncRequest_KindByTag = {
    2: SyncRequest_Kind.heartbeat,
    5: SyncRequest_Kind.open,
    6: SyncRequest_Kind.events,
    0: SyncRequest_Kind.notSet
  };
  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SyncRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..oo(0, [2, 5, 6])
    ..aOM<Heartbeat>(2, _omitFieldNames ? '' : 'heartbeat',
        subBuilder: Heartbeat.create)
    ..aOM<SyncOpen>(5, _omitFieldNames ? '' : 'open',
        subBuilder: SyncOpen.create)
    ..a<$core.List<$core.int>>(
        6, _omitFieldNames ? '' : 'events', $pb.PbFieldType.OY)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SyncRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SyncRequest copyWith(void Function(SyncRequest) updates) =>
      super.copyWith((message) => updates(message as SyncRequest))
          as SyncRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SyncRequest create() => SyncRequest._();
  @$core.override
  SyncRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SyncRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SyncRequest>(create);
  static SyncRequest? _defaultInstance;

  @$pb.TagNumber(2)
  @$pb.TagNumber(5)
  @$pb.TagNumber(6)
  SyncRequest_Kind whichKind() => _SyncRequest_KindByTag[$_whichOneof(0)]!;
  @$pb.TagNumber(2)
  @$pb.TagNumber(5)
  @$pb.TagNumber(6)
  void clearKind() => $_clearField($_whichOneof(0));

  /// Keeps the stream (and the proxies on the way) awake; answered with the
  /// head, so a dead link shows within a heartbeat.
  @$pb.TagNumber(2)
  Heartbeat get heartbeat => $_getN(0);
  @$pb.TagNumber(2)
  set heartbeat(Heartbeat value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasHeartbeat() => $_has(0);
  @$pb.TagNumber(2)
  void clearHeartbeat() => $_clearField(2);
  @$pb.TagNumber(2)
  Heartbeat ensureHeartbeat() => $_ensure(0);

  /// First, and only first: where the device is (see SyncOpen).
  @$pb.TagNumber(5)
  SyncOpen get open => $_getN(1);
  @$pb.TagNumber(5)
  set open(SyncOpen value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasOpen() => $_has(1);
  @$pb.TagNumber(5)
  void clearOpen() => $_clearField(5);
  @$pb.TagNumber(5)
  SyncOpen ensureOpen() => $_ensure(1);

  /// The device's own events not yet given a place, oldest first: a
  /// zstd-compressed EventBatch. (4 was the same as a JSON array.)
  @$pb.TagNumber(6)
  $core.List<$core.int> get events => $_getN(2);
  @$pb.TagNumber(6)
  set events($core.List<$core.int> value) => $_setBytes(2, value);
  @$pb.TagNumber(6)
  $core.bool hasEvents() => $_has(2);
  @$pb.TagNumber(6)
  void clearEvents() => $_clearField(6);
}

class Heartbeat extends $pb.GeneratedMessage {
  factory Heartbeat() => create();

  Heartbeat._();

  factory Heartbeat.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory Heartbeat.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Heartbeat',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Heartbeat clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Heartbeat copyWith(void Function(Heartbeat) updates) =>
      super.copyWith((message) => updates(message as Heartbeat)) as Heartbeat;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static Heartbeat create() => Heartbeat._();
  @$core.override
  Heartbeat createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static Heartbeat getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<Heartbeat>(create);
  static Heartbeat? _defaultInstance;
}

/// How a device opens its stream: the last seq it holds, the rules it folds
/// by, and the events it has waiting to be placed. The server sends what
/// costs least to make it current: nothing, the events it lacks, or (far
/// behind, new, or on rules the server's snapshot is by) the account whole
/// (`AccountState`), then events from there.
class SyncOpen extends $pb.GeneratedMessage {
  factory SyncOpen({
    $fixnum.Int64? afterSeq,
    $core.String? fold,
    $core.Iterable<$core.String>? pendingIds,
    $core.String? lastId,
  }) {
    final result = create();
    if (afterSeq != null) result.afterSeq = afterSeq;
    if (fold != null) result.fold = fold;
    if (pendingIds != null) result.pendingIds.addAll(pendingIds);
    if (lastId != null) result.lastId = lastId;
    return result;
  }

  SyncOpen._();

  factory SyncOpen.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SyncOpen.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SyncOpen',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aInt64(1, _omitFieldNames ? '' : 'afterSeq')
    ..aOS(2, _omitFieldNames ? '' : 'fold')
    ..pPS(3, _omitFieldNames ? '' : 'pendingIds')
    ..aOS(4, _omitFieldNames ? '' : 'lastId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SyncOpen clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SyncOpen copyWith(void Function(SyncOpen) updates) =>
      super.copyWith((message) => updates(message as SyncOpen)) as SyncOpen;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SyncOpen create() => SyncOpen._();
  @$core.override
  SyncOpen createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SyncOpen getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<SyncOpen>(create);
  static SyncOpen? _defaultInstance;

  @$pb.TagNumber(1)
  $fixnum.Int64 get afterSeq => $_getI64(0);
  @$pb.TagNumber(1)
  set afterSeq($fixnum.Int64 value) => $_setInt64(0, value);
  @$pb.TagNumber(1)
  $core.bool hasAfterSeq() => $_has(0);
  @$pb.TagNumber(1)
  void clearAfterSeq() => $_clearField(1);

  /// schlift_core::FOLD: a snapshot is only sent to a device folding by the
  /// same rules; one on others is sent events and folds them itself.
  @$pb.TagNumber(2)
  $core.String get fold => $_getSZ(1);
  @$pb.TagNumber(2)
  set fold($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasFold() => $_has(1);
  @$pb.TagNumber(2)
  void clearFold() => $_clearField(2);

  /// The device's events not yet heard back placed, by id: of these, the
  /// ones the server holds by the snapshot it sends are named in it, so the
  /// device lets them go instead of folding them again on top.
  @$pb.TagNumber(3)
  $pb.PbList<$core.String> get pendingIds => $_getList(2);

  /// The id of the event at after_seq: a server that holds another there
  /// (restored from an older backup, and placed others since) sends the
  /// account whole, so the device doesn't fold the server's events onto a
  /// history that parted from it.
  @$pb.TagNumber(4)
  $core.String get lastId => $_getSZ(3);
  @$pb.TagNumber(4)
  set lastId($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasLastId() => $_has(3);
  @$pb.TagNumber(4)
  void clearLastId() => $_clearField(4);
}

enum SyncResponse_Kind {
  head,
  joinRequests,
  events,
  session,
  partnerEvents,
  account,
  motivation,
  notSet
}

class SyncResponse extends $pb.GeneratedMessage {
  factory SyncResponse({
    $fixnum.Int64? head,
    $2.GetJoinRequestsResponse? joinRequests,
    Events? events,
    $2.Session? session,
    PartnerEvents? partnerEvents,
    AccountState? account,
    $2.Motivation? motivation,
  }) {
    final result = create();
    if (head != null) result.head = head;
    if (joinRequests != null) result.joinRequests = joinRequests;
    if (events != null) result.events = events;
    if (session != null) result.session = session;
    if (partnerEvents != null) result.partnerEvents = partnerEvents;
    if (account != null) result.account = account;
    if (motivation != null) result.motivation = motivation;
    return result;
  }

  SyncResponse._();

  factory SyncResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SyncResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static const $core.Map<$core.int, SyncResponse_Kind> _SyncResponse_KindByTag =
      {
    1: SyncResponse_Kind.head,
    3: SyncResponse_Kind.joinRequests,
    5: SyncResponse_Kind.events,
    6: SyncResponse_Kind.session,
    7: SyncResponse_Kind.partnerEvents,
    8: SyncResponse_Kind.account,
    9: SyncResponse_Kind.motivation,
    0: SyncResponse_Kind.notSet
  };
  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SyncResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..oo(0, [1, 3, 5, 6, 7, 8, 9])
    ..aInt64(1, _omitFieldNames ? '' : 'head')
    ..aOM<$2.GetJoinRequestsResponse>(3, _omitFieldNames ? '' : 'joinRequests',
        subBuilder: $2.GetJoinRequestsResponse.create)
    ..aOM<Events>(5, _omitFieldNames ? '' : 'events', subBuilder: Events.create)
    ..aOM<$2.Session>(6, _omitFieldNames ? '' : 'session',
        subBuilder: $2.Session.create)
    ..aOM<PartnerEvents>(7, _omitFieldNames ? '' : 'partnerEvents',
        subBuilder: PartnerEvents.create)
    ..aOM<AccountState>(8, _omitFieldNames ? '' : 'account',
        subBuilder: AccountState.create)
    ..aOM<$2.Motivation>(9, _omitFieldNames ? '' : 'motivation',
        subBuilder: $2.Motivation.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SyncResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SyncResponse copyWith(void Function(SyncResponse) updates) =>
      super.copyWith((message) => updates(message as SyncResponse))
          as SyncResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SyncResponse create() => SyncResponse._();
  @$core.override
  SyncResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SyncResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SyncResponse>(create);
  static SyncResponse? _defaultInstance;

  @$pb.TagNumber(1)
  @$pb.TagNumber(3)
  @$pb.TagNumber(5)
  @$pb.TagNumber(6)
  @$pb.TagNumber(7)
  @$pb.TagNumber(8)
  @$pb.TagNumber(9)
  SyncResponse_Kind whichKind() => _SyncResponse_KindByTag[$_whichOneof(0)]!;
  @$pb.TagNumber(1)
  @$pb.TagNumber(3)
  @$pb.TagNumber(5)
  @$pb.TagNumber(6)
  @$pb.TagNumber(7)
  @$pb.TagNumber(8)
  @$pb.TagNumber(9)
  void clearKind() => $_clearField($_whichOneof(0));

  /// The last seq the server holds: the answer to a heartbeat.
  @$pb.TagNumber(1)
  $fixnum.Int64 get head => $_getI64(0);
  @$pb.TagNumber(1)
  set head($fixnum.Int64 value) => $_setInt64(0, value);
  @$pb.TagNumber(1)
  $core.bool hasHead() => $_has(0);
  @$pb.TagNumber(1)
  void clearHead() => $_clearField(1);

  /// Requests to join the caller, whole.
  @$pb.TagNumber(3)
  $2.GetJoinRequestsResponse get joinRequests => $_getN(1);
  @$pb.TagNumber(3)
  set joinRequests($2.GetJoinRequestsResponse value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasJoinRequests() => $_has(1);
  @$pb.TagNumber(3)
  void clearJoinRequests() => $_clearField(3);
  @$pb.TagNumber(3)
  $2.GetJoinRequestsResponse ensureJoinRequests() => $_ensure(1);

  /// Events in the server's order, each with its seq.
  @$pb.TagNumber(5)
  Events get events => $_getN(2);
  @$pb.TagNumber(5)
  set events(Events value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasEvents() => $_has(2);
  @$pb.TagNumber(5)
  void clearEvents() => $_clearField(5);
  @$pb.TagNumber(5)
  Events ensureEvents() => $_ensure(2);

  /// The caller's session, whole: who else is in it. Empty session_id
  /// when not in one.
  @$pb.TagNumber(6)
  $2.Session get session => $_getN(3);
  @$pb.TagNumber(6)
  set session($2.Session value) => $_setField(6, value);
  @$pb.TagNumber(6)
  $core.bool hasSession() => $_has(3);
  @$pb.TagNumber(6)
  void clearSession() => $_clearField(6);
  @$pb.TagNumber(6)
  $2.Session ensureSession() => $_ensure(3);

  /// A session partner's workout, as events.
  @$pb.TagNumber(7)
  PartnerEvents get partnerEvents => $_getN(4);
  @$pb.TagNumber(7)
  set partnerEvents(PartnerEvents value) => $_setField(7, value);
  @$pb.TagNumber(7)
  $core.bool hasPartnerEvents() => $_has(4);
  @$pb.TagNumber(7)
  void clearPartnerEvents() => $_clearField(7);
  @$pb.TagNumber(7)
  PartnerEvents ensurePartnerEvents() => $_ensure(4);

  /// The account whole, folded by the server as of a seq: sent on opening
  /// to a device far behind or new (see SyncOpen), before any events.
  @$pb.TagNumber(8)
  AccountState get account => $_getN(5);
  @$pb.TagNumber(8)
  set account(AccountState value) => $_setField(8, value);
  @$pb.TagNumber(8)
  $core.bool hasAccount() => $_has(5);
  @$pb.TagNumber(8)
  void clearAccount() => $_clearField(8);
  @$pb.TagNumber(8)
  AccountState ensureAccount() => $_ensure(5);

  /// Words a gym bro sent the caller just now (group.proto Motivate).
  @$pb.TagNumber(9)
  $2.Motivation get motivation => $_getN(6);
  @$pb.TagNumber(9)
  set motivation($2.Motivation value) => $_setField(9, value);
  @$pb.TagNumber(9)
  $core.bool hasMotivation() => $_has(6);
  @$pb.TagNumber(9)
  void clearMotivation() => $_clearField(9);
  @$pb.TagNumber(9)
  $2.Motivation ensureMotivation() => $_ensure(6);
}

class PartnerEvents extends $pb.GeneratedMessage {
  factory PartnerEvents({
    $core.String? userId,
    $core.bool? whole,
    $core.List<$core.int>? packed,
  }) {
    final result = create();
    if (userId != null) result.userId = userId;
    if (whole != null) result.whole = whole;
    if (packed != null) result.packed = packed;
    return result;
  }

  PartnerEvents._();

  factory PartnerEvents.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory PartnerEvents.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PartnerEvents',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'userId')
    ..aOB(3, _omitFieldNames ? '' : 'whole')
    ..a<$core.List<$core.int>>(
        4, _omitFieldNames ? '' : 'packed', $pb.PbFieldType.OY)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PartnerEvents clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PartnerEvents copyWith(void Function(PartnerEvents) updates) =>
      super.copyWith((message) => updates(message as PartnerEvents))
          as PartnerEvents;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static PartnerEvents create() => PartnerEvents._();
  @$core.override
  PartnerEvents createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static PartnerEvents getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PartnerEvents>(create);
  static PartnerEvents? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get userId => $_getSZ(0);
  @$pb.TagNumber(1)
  set userId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasUserId() => $_has(0);
  @$pb.TagNumber(1)
  void clearUserId() => $_clearField(1);

  /// Their workout so far, replacing whatever came before; otherwise more of
  /// it, as they record it.
  @$pb.TagNumber(3)
  $core.bool get whole => $_getBF(1);
  @$pb.TagNumber(3)
  set whole($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(3)
  $core.bool hasWhole() => $_has(1);
  @$pb.TagNumber(3)
  void clearWhole() => $_clearField(3);

  /// A zstd-compressed EventBatch of the events of their workout: its start,
  /// its sets, its end. Never their heart rate, templates or anything else.
  /// (2 was the same as a JSON array.)
  @$pb.TagNumber(4)
  $core.List<$core.int> get packed => $_getN(2);
  @$pb.TagNumber(4)
  set packed($core.List<$core.int> value) => $_setBytes(2, value);
  @$pb.TagNumber(4)
  $core.bool hasPacked() => $_has(2);
  @$pb.TagNumber(4)
  void clearPacked() => $_clearField(4);
}

class AccountState extends $pb.GeneratedMessage {
  factory AccountState({
    $core.List<$core.int>? snapshot,
    $fixnum.Int64? seq,
    $core.Iterable<$core.String>? placedIds,
    $core.String? lastId,
  }) {
    final result = create();
    if (snapshot != null) result.snapshot = snapshot;
    if (seq != null) result.seq = seq;
    if (placedIds != null) result.placedIds.addAll(placedIds);
    if (lastId != null) result.lastId = lastId;
    return result;
  }

  AccountState._();

  factory AccountState.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory AccountState.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'AccountState',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..a<$core.List<$core.int>>(
        1, _omitFieldNames ? '' : 'snapshot', $pb.PbFieldType.OY)
    ..aInt64(2, _omitFieldNames ? '' : 'seq')
    ..pPS(3, _omitFieldNames ? '' : 'placedIds')
    ..aOS(4, _omitFieldNames ? '' : 'lastId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AccountState clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AccountState copyWith(void Function(AccountState) updates) =>
      super.copyWith((message) => updates(message as AccountState))
          as AccountState;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static AccountState create() => AccountState._();
  @$core.override
  AccountState createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static AccountState getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<AccountState>(create);
  static AccountState? _defaultInstance;

  /// schlift_core::snapshot: an AccountSnapshot, zstd compressed, without
  /// heart rate.
  @$pb.TagNumber(1)
  $core.List<$core.int> get snapshot => $_getN(0);
  @$pb.TagNumber(1)
  set snapshot($core.List<$core.int> value) => $_setBytes(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSnapshot() => $_has(0);
  @$pb.TagNumber(1)
  void clearSnapshot() => $_clearField(1);

  /// The last event folded into it: events after it follow.
  @$pb.TagNumber(2)
  $fixnum.Int64 get seq => $_getI64(1);
  @$pb.TagNumber(2)
  set seq($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSeq() => $_has(1);
  @$pb.TagNumber(2)
  void clearSeq() => $_clearField(2);

  /// Of the device's pending ids (SyncOpen), those in it already: placed
  /// before it was folded.
  @$pb.TagNumber(3)
  $pb.PbList<$core.String> get placedIds => $_getList(2);

  /// The id of the event at seq: what the device opens with next time.
  @$pb.TagNumber(4)
  $core.String get lastId => $_getSZ(3);
  @$pb.TagNumber(4)
  set lastId($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasLastId() => $_has(3);
  @$pb.TagNumber(4)
  void clearLastId() => $_clearField(4);
}

class Events extends $pb.GeneratedMessage {
  factory Events({
    $fixnum.Int64? head,
    $core.List<$core.int>? packed,
  }) {
    final result = create();
    if (head != null) result.head = head;
    if (packed != null) result.packed = packed;
    return result;
  }

  Events._();

  factory Events.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory Events.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Events',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aInt64(2, _omitFieldNames ? '' : 'head')
    ..a<$core.List<$core.int>>(
        3, _omitFieldNames ? '' : 'packed', $pb.PbFieldType.OY)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Events clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Events copyWith(void Function(Events) updates) =>
      super.copyWith((message) => updates(message as Events)) as Events;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static Events create() => Events._();
  @$core.override
  Events createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static Events getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<Events>(create);
  static Events? _defaultInstance;

  /// The last seq the server holds: a device that has it has caught up.
  @$pb.TagNumber(2)
  $fixnum.Int64 get head => $_getI64(0);
  @$pb.TagNumber(2)
  set head($fixnum.Int64 value) => $_setInt64(0, value);
  @$pb.TagNumber(2)
  $core.bool hasHead() => $_has(0);
  @$pb.TagNumber(2)
  void clearHead() => $_clearField(2);

  /// A zstd-compressed EventBatch. (1 was the same as a JSON array.)
  @$pb.TagNumber(3)
  $core.List<$core.int> get packed => $_getN(1);
  @$pb.TagNumber(3)
  set packed($core.List<$core.int> value) => $_setBytes(1, value);
  @$pb.TagNumber(3)
  $core.bool hasPacked() => $_has(1);
  @$pb.TagNumber(3)
  void clearPacked() => $_clearField(3);
}

const $core.bool _omitFieldNames =
    $core.bool.fromEnvironment('protobuf.omit_field_names');
const $core.bool _omitMessageNames =
    $core.bool.fromEnvironment('protobuf.omit_message_names');
