// This is a generated file - do not edit.
//
// Generated from workout/v1/wearable.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports

import 'dart:core' as $core;

import 'package:fixnum/fixnum.dart' as $fixnum;
import 'package:protobuf/protobuf.dart' as $pb;

import 'wearable.pbenum.dart';
import 'workout.pb.dart' as $0;

export 'package:protobuf/protobuf.dart' show GeneratedMessageGenericExtensions;

export 'wearable.pbenum.dart';

/// Everything the watch prints is a string the phone rendered, but for the
/// clocks: those it counts itself, from the snapshot's times (unix ms on the
/// phone's clock) and its estimate of that clock (see emitted_at_ms). The
/// watch lays the strings out; it never derives text from the workout.
class WearStatusCard extends $pb.GeneratedMessage {
  factory WearStatusCard({
    $core.String? stateLabel,
    $core.String? exerciseName,
    $core.String? setLine,
    $core.String? setText,
    $core.String? yappingLabel,
    $core.String? weightText,
    $core.String? unitText,
    $core.String? repsText,
    $core.bool? firstTime,
    $core.Iterable<WearPlate>? plates,
    $core.String? platesText,
    $core.String? firstTimeText,
  }) {
    final result = create();
    if (stateLabel != null) result.stateLabel = stateLabel;
    if (exerciseName != null) result.exerciseName = exerciseName;
    if (setLine != null) result.setLine = setLine;
    if (setText != null) result.setText = setText;
    if (yappingLabel != null) result.yappingLabel = yappingLabel;
    if (weightText != null) result.weightText = weightText;
    if (unitText != null) result.unitText = unitText;
    if (repsText != null) result.repsText = repsText;
    if (firstTime != null) result.firstTime = firstTime;
    if (plates != null) result.plates.addAll(plates);
    if (platesText != null) result.platesText = platesText;
    if (firstTimeText != null) result.firstTimeText = firstTimeText;
    return result;
  }

  WearStatusCard._();

  factory WearStatusCard.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WearStatusCard.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WearStatusCard',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(3, _omitFieldNames ? '' : 'stateLabel')
    ..aOS(9, _omitFieldNames ? '' : 'exerciseName')
    ..aOS(10, _omitFieldNames ? '' : 'setLine')
    ..aOS(11, _omitFieldNames ? '' : 'setText')
    ..aOS(12, _omitFieldNames ? '' : 'yappingLabel')
    ..aOS(14, _omitFieldNames ? '' : 'weightText')
    ..aOS(15, _omitFieldNames ? '' : 'unitText')
    ..aOS(16, _omitFieldNames ? '' : 'repsText')
    ..aOB(18, _omitFieldNames ? '' : 'firstTime')
    ..pPM<WearPlate>(19, _omitFieldNames ? '' : 'plates',
        subBuilder: WearPlate.create)
    ..aOS(20, _omitFieldNames ? '' : 'platesText')
    ..aOS(22, _omitFieldNames ? '' : 'firstTimeText')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearStatusCard clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearStatusCard copyWith(void Function(WearStatusCard) updates) =>
      super.copyWith((message) => updates(message as WearStatusCard))
          as WearStatusCard;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WearStatusCard create() => WearStatusCard._();
  @$core.override
  WearStatusCard createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WearStatusCard getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WearStatusCard>(create);
  static WearStatusCard? _defaultInstance;

  @$pb.TagNumber(3)
  $core.String get stateLabel => $_getSZ(0);
  @$pb.TagNumber(3)
  set stateLabel($core.String value) => $_setString(0, value);
  @$pb.TagNumber(3)
  $core.bool hasStateLabel() => $_has(0);
  @$pb.TagNumber(3)
  void clearStateLabel() => $_clearField(3);

  @$pb.TagNumber(9)
  $core.String get exerciseName => $_getSZ(1);
  @$pb.TagNumber(9)
  set exerciseName($core.String value) => $_setString(1, value);
  @$pb.TagNumber(9)
  $core.bool hasExerciseName() => $_has(1);
  @$pb.TagNumber(9)
  void clearExerciseName() => $_clearField(9);

  @$pb.TagNumber(10)
  $core.String get setLine => $_getSZ(2);
  @$pb.TagNumber(10)
  set setLine($core.String value) => $_setString(2, value);
  @$pb.TagNumber(10)
  $core.bool hasSetLine() => $_has(2);
  @$pb.TagNumber(10)
  void clearSetLine() => $_clearField(10);

  @$pb.TagNumber(11)
  $core.String get setText => $_getSZ(3);
  @$pb.TagNumber(11)
  set setText($core.String value) => $_setString(3, value);
  @$pb.TagNumber(11)
  $core.bool hasSetText() => $_has(3);
  @$pb.TagNumber(11)
  void clearSetText() => $_clearField(11);

  /// What the watch switches to on its own when the countdown reaches zero
  /// (RESTING becoming YAPPING), before the next snapshot arrives.
  @$pb.TagNumber(12)
  $core.String get yappingLabel => $_getSZ(4);
  @$pb.TagNumber(12)
  set yappingLabel($core.String value) => $_setString(4, value);
  @$pb.TagNumber(12)
  $core.bool hasYappingLabel() => $_has(4);
  @$pb.TagNumber(12)
  void clearYappingLabel() => $_clearField(12);

  @$pb.TagNumber(14)
  $core.String get weightText => $_getSZ(5);
  @$pb.TagNumber(14)
  set weightText($core.String value) => $_setString(5, value);
  @$pb.TagNumber(14)
  $core.bool hasWeightText() => $_has(5);
  @$pb.TagNumber(14)
  void clearWeightText() => $_clearField(14);

  @$pb.TagNumber(15)
  $core.String get unitText => $_getSZ(6);
  @$pb.TagNumber(15)
  set unitText($core.String value) => $_setString(6, value);
  @$pb.TagNumber(15)
  $core.bool hasUnitText() => $_has(6);
  @$pb.TagNumber(15)
  void clearUnitText() => $_clearField(15);

  @$pb.TagNumber(16)
  $core.String get repsText => $_getSZ(7);
  @$pb.TagNumber(16)
  set repsText($core.String value) => $_setString(7, value);
  @$pb.TagNumber(16)
  $core.bool hasRepsText() => $_has(7);
  @$pb.TagNumber(16)
  void clearRepsText() => $_clearField(16);

  /// A question is waiting on the phone: the opening set of an exercise never
  /// done, not yet started (your weight, or test me), or a ramp set just done
  /// in full asking how many more you could have done
  /// (GetWorkoutResponse.rung_question_set_id). The band shows the state as
  /// usual; the weight row shows first_time_text in place of weight × reps,
  /// and no tap on the face does anything to the exercise's sets.
  @$pb.TagNumber(18)
  $core.bool get firstTime => $_getBF(8);
  @$pb.TagNumber(18)
  set firstTime($core.bool value) => $_setBool(8, value);
  @$pb.TagNumber(18)
  $core.bool hasFirstTime() => $_has(8);
  @$pb.TagNumber(18)
  void clearFirstTime() => $_clearField(18);

  /// The plates for the set, one side, heaviest (loaded first) first;
  /// empty off a barbell or on an empty bar. Shown when the weight is tapped.
  @$pb.TagNumber(19)
  $pb.PbList<WearPlate> get plates => $_getList(9);

  @$pb.TagNumber(20)
  $core.String get platesText => $_getSZ(10);
  @$pb.TagNumber(20)
  set platesText($core.String value) => $_setString(10, value);
  @$pb.TagNumber(20)
  $core.bool hasPlatesText() => $_has(10);
  @$pb.TagNumber(20)
  void clearPlatesText() => $_clearField(20);

  @$pb.TagNumber(22)
  $core.String get firstTimeText => $_getSZ(11);
  @$pb.TagNumber(22)
  set firstTimeText($core.String value) => $_setString(11, value);
  @$pb.TagNumber(22)
  $core.bool hasFirstTimeText() => $_has(11);
  @$pb.TagNumber(22)
  void clearFirstTimeText() => $_clearField(22);
}

/// The dimmed face counts rest in whole minutes: it is redrawn about once a
/// minute, so seconds would be wrong most of the time.
class WearAmbientCopy extends $pb.GeneratedMessage {
  factory WearAmbientCopy({
    $core.String? minLeft,
    $core.String? underAMin,
    $core.String? minOver,
    $core.String? restUntil,
  }) {
    final result = create();
    if (minLeft != null) result.minLeft = minLeft;
    if (underAMin != null) result.underAMin = underAMin;
    if (minOver != null) result.minOver = minOver;
    if (restUntil != null) result.restUntil = restUntil;
    return result;
  }

  WearAmbientCopy._();

  factory WearAmbientCopy.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WearAmbientCopy.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WearAmbientCopy',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'minLeft')
    ..aOS(2, _omitFieldNames ? '' : 'underAMin')
    ..aOS(3, _omitFieldNames ? '' : 'minOver')
    ..aOS(4, _omitFieldNames ? '' : 'restUntil')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearAmbientCopy clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearAmbientCopy copyWith(void Function(WearAmbientCopy) updates) =>
      super.copyWith((message) => updates(message as WearAmbientCopy))
          as WearAmbientCopy;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WearAmbientCopy create() => WearAmbientCopy._();
  @$core.override
  WearAmbientCopy createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WearAmbientCopy getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WearAmbientCopy>(create);
  static WearAmbientCopy? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get minLeft => $_getSZ(0);
  @$pb.TagNumber(1)
  set minLeft($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMinLeft() => $_has(0);
  @$pb.TagNumber(1)
  void clearMinLeft() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get underAMin => $_getSZ(1);
  @$pb.TagNumber(2)
  set underAMin($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasUnderAMin() => $_has(1);
  @$pb.TagNumber(2)
  void clearUnderAMin() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get minOver => $_getSZ(2);
  @$pb.TagNumber(3)
  set minOver($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasMinOver() => $_has(2);
  @$pb.TagNumber(3)
  void clearMinOver() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.String get restUntil => $_getSZ(3);
  @$pb.TagNumber(4)
  set restUntil($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasRestUntil() => $_has(3);
  @$pb.TagNumber(4)
  void clearRestUntil() => $_clearField(4);
}

/// One set of the exercise in hand, as a circle. A tap on it is a TapSetIntent:
/// the phone does what a tap on its own circle does.
/// The face after a tap on a set, counted from the tap's moment.
class WearAfterTap extends $pb.GeneratedMessage {
  factory WearAfterTap({
    $core.String? setId,
    $0.WorkoutState? state,
    $core.String? stateLabel,
    $fixnum.Int64? restMs,
    $core.int? liftingTargetSeconds,
    WearCircleState? circleState,
    $core.String? circleText,
    $core.int? liftingRepMs,
    $core.int? liftingLeadMs,
    $core.int? liftingTargetReps,
    $core.bool? liftingOpenEnded,
  }) {
    final result = create();
    if (setId != null) result.setId = setId;
    if (state != null) result.state = state;
    if (stateLabel != null) result.stateLabel = stateLabel;
    if (restMs != null) result.restMs = restMs;
    if (liftingTargetSeconds != null)
      result.liftingTargetSeconds = liftingTargetSeconds;
    if (circleState != null) result.circleState = circleState;
    if (circleText != null) result.circleText = circleText;
    if (liftingRepMs != null) result.liftingRepMs = liftingRepMs;
    if (liftingLeadMs != null) result.liftingLeadMs = liftingLeadMs;
    if (liftingTargetReps != null) result.liftingTargetReps = liftingTargetReps;
    if (liftingOpenEnded != null) result.liftingOpenEnded = liftingOpenEnded;
    return result;
  }

  WearAfterTap._();

  factory WearAfterTap.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WearAfterTap.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WearAfterTap',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'setId')
    ..aE<$0.WorkoutState>(2, _omitFieldNames ? '' : 'state',
        enumValues: $0.WorkoutState.values)
    ..aOS(3, _omitFieldNames ? '' : 'stateLabel')
    ..aInt64(4, _omitFieldNames ? '' : 'restMs')
    ..aI(5, _omitFieldNames ? '' : 'liftingTargetSeconds')
    ..aE<WearCircleState>(6, _omitFieldNames ? '' : 'circleState',
        enumValues: WearCircleState.values)
    ..aOS(7, _omitFieldNames ? '' : 'circleText')
    ..aI(8, _omitFieldNames ? '' : 'liftingRepMs')
    ..aI(9, _omitFieldNames ? '' : 'liftingLeadMs')
    ..aI(10, _omitFieldNames ? '' : 'liftingTargetReps')
    ..aOB(11, _omitFieldNames ? '' : 'liftingOpenEnded')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearAfterTap clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearAfterTap copyWith(void Function(WearAfterTap) updates) =>
      super.copyWith((message) => updates(message as WearAfterTap))
          as WearAfterTap;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WearAfterTap create() => WearAfterTap._();
  @$core.override
  WearAfterTap createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WearAfterTap getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WearAfterTap>(create);
  static WearAfterTap? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get setId => $_getSZ(0);
  @$pb.TagNumber(1)
  set setId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSetId() => $_has(0);
  @$pb.TagNumber(1)
  void clearSetId() => $_clearField(1);

  @$pb.TagNumber(2)
  $0.WorkoutState get state => $_getN(1);
  @$pb.TagNumber(2)
  set state($0.WorkoutState value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasState() => $_has(1);
  @$pb.TagNumber(2)
  void clearState() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get stateLabel => $_getSZ(2);
  @$pb.TagNumber(3)
  set stateLabel($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasStateLabel() => $_has(2);
  @$pb.TagNumber(3)
  void clearStateLabel() => $_clearField(3);

  @$pb.TagNumber(4)
  $fixnum.Int64 get restMs => $_getI64(3);
  @$pb.TagNumber(4)
  set restMs($fixnum.Int64 value) => $_setInt64(3, value);
  @$pb.TagNumber(4)
  $core.bool hasRestMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearRestMs() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get liftingTargetSeconds => $_getIZ(4);
  @$pb.TagNumber(5)
  set liftingTargetSeconds($core.int value) => $_setSignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasLiftingTargetSeconds() => $_has(4);
  @$pb.TagNumber(5)
  void clearLiftingTargetSeconds() => $_clearField(5);

  @$pb.TagNumber(6)
  WearCircleState get circleState => $_getN(5);
  @$pb.TagNumber(6)
  set circleState(WearCircleState value) => $_setField(6, value);
  @$pb.TagNumber(6)
  $core.bool hasCircleState() => $_has(5);
  @$pb.TagNumber(6)
  void clearCircleState() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.String get circleText => $_getSZ(6);
  @$pb.TagNumber(7)
  set circleText($core.String value) => $_setString(6, value);
  @$pb.TagNumber(7)
  $core.bool hasCircleText() => $_has(6);
  @$pb.TagNumber(7)
  void clearCircleText() => $_clearField(7);

  /// LIFTING a paced set: as in the snapshot.
  @$pb.TagNumber(8)
  $core.int get liftingRepMs => $_getIZ(7);
  @$pb.TagNumber(8)
  set liftingRepMs($core.int value) => $_setSignedInt32(7, value);
  @$pb.TagNumber(8)
  $core.bool hasLiftingRepMs() => $_has(7);
  @$pb.TagNumber(8)
  void clearLiftingRepMs() => $_clearField(8);

  @$pb.TagNumber(9)
  $core.int get liftingLeadMs => $_getIZ(8);
  @$pb.TagNumber(9)
  set liftingLeadMs($core.int value) => $_setSignedInt32(8, value);
  @$pb.TagNumber(9)
  $core.bool hasLiftingLeadMs() => $_has(8);
  @$pb.TagNumber(9)
  void clearLiftingLeadMs() => $_clearField(9);

  @$pb.TagNumber(10)
  $core.int get liftingTargetReps => $_getIZ(9);
  @$pb.TagNumber(10)
  set liftingTargetReps($core.int value) => $_setSignedInt32(9, value);
  @$pb.TagNumber(10)
  $core.bool hasLiftingTargetReps() => $_has(9);
  @$pb.TagNumber(10)
  void clearLiftingTargetReps() => $_clearField(10);

  @$pb.TagNumber(11)
  $core.bool get liftingOpenEnded => $_getBF(10);
  @$pb.TagNumber(11)
  set liftingOpenEnded($core.bool value) => $_setBool(10, value);
  @$pb.TagNumber(11)
  $core.bool hasLiftingOpenEnded() => $_has(10);
  @$pb.TagNumber(11)
  void clearLiftingOpenEnded() => $_clearField(11);
}

class WearSetCircle extends $pb.GeneratedMessage {
  factory WearSetCircle({
    $core.String? setId,
    $core.String? text,
    WearCircleState? state,
    $core.bool? warmup,
    $core.bool? countsUp,
  }) {
    final result = create();
    if (setId != null) result.setId = setId;
    if (text != null) result.text = text;
    if (state != null) result.state = state;
    if (warmup != null) result.warmup = warmup;
    if (countsUp != null) result.countsUp = countsUp;
    return result;
  }

  WearSetCircle._();

  factory WearSetCircle.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WearSetCircle.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WearSetCircle',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'setId')
    ..aOS(2, _omitFieldNames ? '' : 'text')
    ..aE<WearCircleState>(3, _omitFieldNames ? '' : 'state',
        enumValues: WearCircleState.values)
    ..aOB(4, _omitFieldNames ? '' : 'warmup')
    ..aOB(5, _omitFieldNames ? '' : 'countsUp')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearSetCircle clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearSetCircle copyWith(void Function(WearSetCircle) updates) =>
      super.copyWith((message) => updates(message as WearSetCircle))
          as WearSetCircle;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WearSetCircle create() => WearSetCircle._();
  @$core.override
  WearSetCircle createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WearSetCircle getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WearSetCircle>(create);
  static WearSetCircle? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get setId => $_getSZ(0);
  @$pb.TagNumber(1)
  set setId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSetId() => $_has(0);
  @$pb.TagNumber(1)
  void clearSetId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get text => $_getSZ(1);
  @$pb.TagNumber(2)
  set text($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasText() => $_has(1);
  @$pb.TagNumber(2)
  void clearText() => $_clearField(2);

  @$pb.TagNumber(3)
  WearCircleState get state => $_getN(2);
  @$pb.TagNumber(3)
  set state(WearCircleState value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasState() => $_has(2);
  @$pb.TagNumber(3)
  void clearState() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.bool get warmup => $_getBF(3);
  @$pb.TagNumber(4)
  set warmup($core.bool value) => $_setBool(3, value);
  @$pb.TagNumber(4)
  $core.bool hasWarmup() => $_has(3);
  @$pb.TagNumber(4)
  void clearWarmup() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.bool get countsUp => $_getBF(4);
  @$pb.TagNumber(5)
  set countsUp($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasCountsUp() => $_has(4);
  @$pb.TagNumber(5)
  void clearCountsUp() => $_clearField(5);
}

/// One plate on the bar, as the phone draws it.
class WearPlate extends $pb.GeneratedMessage {
  factory WearPlate({
    $core.String? label,
    $core.String? colorHex,
    $core.double? size,
  }) {
    final result = create();
    if (label != null) result.label = label;
    if (colorHex != null) result.colorHex = colorHex;
    if (size != null) result.size = size;
    return result;
  }

  WearPlate._();

  factory WearPlate.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WearPlate.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WearPlate',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'label')
    ..aOS(2, _omitFieldNames ? '' : 'colorHex')
    ..aD(3, _omitFieldNames ? '' : 'size', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearPlate clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearPlate copyWith(void Function(WearPlate) updates) =>
      super.copyWith((message) => updates(message as WearPlate)) as WearPlate;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WearPlate create() => WearPlate._();
  @$core.override
  WearPlate createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WearPlate getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<WearPlate>(create);
  static WearPlate? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get label => $_getSZ(0);
  @$pb.TagNumber(1)
  set label($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasLabel() => $_has(0);
  @$pb.TagNumber(1)
  void clearLabel() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get colorHex => $_getSZ(1);
  @$pb.TagNumber(2)
  set colorHex($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasColorHex() => $_has(1);
  @$pb.TagNumber(2)
  void clearColorHex() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.double get size => $_getN(2);
  @$pb.TagNumber(3)
  set size($core.double value) => $_setFloat(2, value);
  @$pb.TagNumber(3)
  $core.bool hasSize() => $_has(2);
  @$pb.TagNumber(3)
  void clearSize() => $_clearField(3);
}

class WearAction extends $pb.GeneratedMessage {
  factory WearAction({
    WearActionType? type,
    $core.String? label,
    $core.String? setId,
    $core.int? reps,
    $core.double? actualWeight,
  }) {
    final result = create();
    if (type != null) result.type = type;
    if (label != null) result.label = label;
    if (setId != null) result.setId = setId;
    if (reps != null) result.reps = reps;
    if (actualWeight != null) result.actualWeight = actualWeight;
    return result;
  }

  WearAction._();

  factory WearAction.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WearAction.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WearAction',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aE<WearActionType>(1, _omitFieldNames ? '' : 'type',
        enumValues: WearActionType.values)
    ..aOS(3, _omitFieldNames ? '' : 'label')
    ..aOS(4, _omitFieldNames ? '' : 'setId')
    ..aI(5, _omitFieldNames ? '' : 'reps')
    ..aD(6, _omitFieldNames ? '' : 'actualWeight',
        fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearAction clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearAction copyWith(void Function(WearAction) updates) =>
      super.copyWith((message) => updates(message as WearAction)) as WearAction;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WearAction create() => WearAction._();
  @$core.override
  WearAction createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WearAction getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WearAction>(create);
  static WearAction? _defaultInstance;

  @$pb.TagNumber(1)
  WearActionType get type => $_getN(0);
  @$pb.TagNumber(1)
  set type(WearActionType value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasType() => $_has(0);
  @$pb.TagNumber(1)
  void clearType() => $_clearField(1);

  @$pb.TagNumber(3)
  $core.String get label => $_getSZ(1);
  @$pb.TagNumber(3)
  set label($core.String value) => $_setString(1, value);
  @$pb.TagNumber(3)
  $core.bool hasLabel() => $_has(1);
  @$pb.TagNumber(3)
  void clearLabel() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.String get setId => $_getSZ(2);
  @$pb.TagNumber(4)
  set setId($core.String value) => $_setString(2, value);
  @$pb.TagNumber(4)
  $core.bool hasSetId() => $_has(2);
  @$pb.TagNumber(4)
  void clearSetId() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get reps => $_getIZ(3);
  @$pb.TagNumber(5)
  set reps($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(5)
  $core.bool hasReps() => $_has(3);
  @$pb.TagNumber(5)
  void clearReps() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.double get actualWeight => $_getN(4);
  @$pb.TagNumber(6)
  set actualWeight($core.double value) => $_setFloat(4, value);
  @$pb.TagNumber(6)
  $core.bool hasActualWeight() => $_has(4);
  @$pb.TagNumber(6)
  void clearActualWeight() => $_clearField(6);
}

class WearWorkoutSnapshot extends $pb.GeneratedMessage {
  factory WearWorkoutSnapshot({
    $core.String? workoutId,
    $fixnum.Int64? emittedAtMs,
    $0.WorkoutState? state,
    WearStatusCard? youCard,
    $core.Iterable<WearAction>? actions,
    WearCompletionSummary? completionSummary,
    $core.Iterable<WearSetCircle>? circles,
    $core.String? upNextText,
    WearAmbientCopy? ambientCopy,
    $core.String? upNextEmoji,
    WearQuestion? question,
    $core.int? liftingTargetSeconds,
    $fixnum.Int64? workoutStartedAtMs,
    $fixnum.Int64? restUntilMs,
    $fixnum.Int64? liftingStartedAtMs,
    $fixnum.Int64? lastSetEndedAtMs,
    $core.int? wireVersion,
    WearAfterTap? afterTap,
    $core.String? lastIntentId,
    $fixnum.Int64? sentAtMs,
    WearTold? told,
    $core.int? liftingRepMs,
    $core.int? liftingLeadMs,
    $core.int? liftingTargetReps,
    $core.bool? liftingOpenEnded,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (emittedAtMs != null) result.emittedAtMs = emittedAtMs;
    if (state != null) result.state = state;
    if (youCard != null) result.youCard = youCard;
    if (actions != null) result.actions.addAll(actions);
    if (completionSummary != null) result.completionSummary = completionSummary;
    if (circles != null) result.circles.addAll(circles);
    if (upNextText != null) result.upNextText = upNextText;
    if (ambientCopy != null) result.ambientCopy = ambientCopy;
    if (upNextEmoji != null) result.upNextEmoji = upNextEmoji;
    if (question != null) result.question = question;
    if (liftingTargetSeconds != null)
      result.liftingTargetSeconds = liftingTargetSeconds;
    if (workoutStartedAtMs != null)
      result.workoutStartedAtMs = workoutStartedAtMs;
    if (restUntilMs != null) result.restUntilMs = restUntilMs;
    if (liftingStartedAtMs != null)
      result.liftingStartedAtMs = liftingStartedAtMs;
    if (lastSetEndedAtMs != null) result.lastSetEndedAtMs = lastSetEndedAtMs;
    if (wireVersion != null) result.wireVersion = wireVersion;
    if (afterTap != null) result.afterTap = afterTap;
    if (lastIntentId != null) result.lastIntentId = lastIntentId;
    if (sentAtMs != null) result.sentAtMs = sentAtMs;
    if (told != null) result.told = told;
    if (liftingRepMs != null) result.liftingRepMs = liftingRepMs;
    if (liftingLeadMs != null) result.liftingLeadMs = liftingLeadMs;
    if (liftingTargetReps != null) result.liftingTargetReps = liftingTargetReps;
    if (liftingOpenEnded != null) result.liftingOpenEnded = liftingOpenEnded;
    return result;
  }

  WearWorkoutSnapshot._();

  factory WearWorkoutSnapshot.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WearWorkoutSnapshot.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WearWorkoutSnapshot',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aInt64(2, _omitFieldNames ? '' : 'emittedAtMs')
    ..aE<$0.WorkoutState>(3, _omitFieldNames ? '' : 'state',
        enumValues: $0.WorkoutState.values)
    ..aOM<WearStatusCard>(9, _omitFieldNames ? '' : 'youCard',
        subBuilder: WearStatusCard.create)
    ..pPM<WearAction>(11, _omitFieldNames ? '' : 'actions',
        subBuilder: WearAction.create)
    ..aOM<WearCompletionSummary>(12, _omitFieldNames ? '' : 'completionSummary',
        subBuilder: WearCompletionSummary.create)
    ..pPM<WearSetCircle>(17, _omitFieldNames ? '' : 'circles',
        subBuilder: WearSetCircle.create)
    ..aOS(20, _omitFieldNames ? '' : 'upNextText')
    ..aOM<WearAmbientCopy>(21, _omitFieldNames ? '' : 'ambientCopy',
        subBuilder: WearAmbientCopy.create)
    ..aOS(22, _omitFieldNames ? '' : 'upNextEmoji')
    ..aOM<WearQuestion>(23, _omitFieldNames ? '' : 'question',
        subBuilder: WearQuestion.create)
    ..aI(24, _omitFieldNames ? '' : 'liftingTargetSeconds')
    ..aInt64(25, _omitFieldNames ? '' : 'workoutStartedAtMs')
    ..aInt64(26, _omitFieldNames ? '' : 'restUntilMs')
    ..aInt64(27, _omitFieldNames ? '' : 'liftingStartedAtMs')
    ..aInt64(28, _omitFieldNames ? '' : 'lastSetEndedAtMs')
    ..aI(29, _omitFieldNames ? '' : 'wireVersion')
    ..aOM<WearAfterTap>(30, _omitFieldNames ? '' : 'afterTap',
        subBuilder: WearAfterTap.create)
    ..aOS(31, _omitFieldNames ? '' : 'lastIntentId')
    ..aInt64(32, _omitFieldNames ? '' : 'sentAtMs')
    ..aOM<WearTold>(33, _omitFieldNames ? '' : 'told',
        subBuilder: WearTold.create)
    ..aI(40, _omitFieldNames ? '' : 'liftingRepMs')
    ..aI(41, _omitFieldNames ? '' : 'liftingLeadMs')
    ..aI(42, _omitFieldNames ? '' : 'liftingTargetReps')
    ..aOB(43, _omitFieldNames ? '' : 'liftingOpenEnded')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearWorkoutSnapshot clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearWorkoutSnapshot copyWith(void Function(WearWorkoutSnapshot) updates) =>
      super.copyWith((message) => updates(message as WearWorkoutSnapshot))
          as WearWorkoutSnapshot;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WearWorkoutSnapshot create() => WearWorkoutSnapshot._();
  @$core.override
  WearWorkoutSnapshot createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WearWorkoutSnapshot getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WearWorkoutSnapshot>(create);
  static WearWorkoutSnapshot? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  /// When the phone sent it, on its clock. A watch takes the phone's clock
  /// to be its own plus the largest (emitted_at_ms − when it arrived) of
  /// the snapshots lately: never ahead of the phone's, behind it by the
  /// quickest delivery. Every time a watch shows or sends is on it.
  @$pb.TagNumber(2)
  $fixnum.Int64 get emittedAtMs => $_getI64(1);
  @$pb.TagNumber(2)
  set emittedAtMs($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasEmittedAtMs() => $_has(1);
  @$pb.TagNumber(2)
  void clearEmittedAtMs() => $_clearField(2);

  @$pb.TagNumber(3)
  $0.WorkoutState get state => $_getN(2);
  @$pb.TagNumber(3)
  set state($0.WorkoutState value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasState() => $_has(2);
  @$pb.TagNumber(3)
  void clearState() => $_clearField(3);

  @$pb.TagNumber(9)
  WearStatusCard get youCard => $_getN(3);
  @$pb.TagNumber(9)
  set youCard(WearStatusCard value) => $_setField(9, value);
  @$pb.TagNumber(9)
  $core.bool hasYouCard() => $_has(3);
  @$pb.TagNumber(9)
  void clearYouCard() => $_clearField(9);
  @$pb.TagNumber(9)
  WearStatusCard ensureYouCard() => $_ensure(3);

  @$pb.TagNumber(11)
  $pb.PbList<WearAction> get actions => $_getList(4);

  @$pb.TagNumber(12)
  WearCompletionSummary get completionSummary => $_getN(5);
  @$pb.TagNumber(12)
  set completionSummary(WearCompletionSummary value) => $_setField(12, value);
  @$pb.TagNumber(12)
  $core.bool hasCompletionSummary() => $_has(5);
  @$pb.TagNumber(12)
  void clearCompletionSummary() => $_clearField(12);
  @$pb.TagNumber(12)
  WearCompletionSummary ensureCompletionSummary() => $_ensure(5);

  /// The exercise in hand's sets, in order, warmups first.
  @$pb.TagNumber(17)
  $pb.PbList<WearSetCircle> get circles => $_getList(6);

  /// "Next", when someone in the session lifts next (the wearer or a
  /// partner); empty otherwise (solo, or nobody is). up_next_emoji is theirs.
  @$pb.TagNumber(20)
  $core.String get upNextText => $_getSZ(7);
  @$pb.TagNumber(20)
  set upNextText($core.String value) => $_setString(7, value);
  @$pb.TagNumber(20)
  $core.bool hasUpNextText() => $_has(7);
  @$pb.TagNumber(20)
  void clearUpNextText() => $_clearField(20);

  /// The words the dimmed (always-on) face prints around its minute count.
  @$pb.TagNumber(21)
  WearAmbientCopy get ambientCopy => $_getN(8);
  @$pb.TagNumber(21)
  set ambientCopy(WearAmbientCopy value) => $_setField(21, value);
  @$pb.TagNumber(21)
  $core.bool hasAmbientCopy() => $_has(8);
  @$pb.TagNumber(21)
  void clearAmbientCopy() => $_clearField(21);
  @$pb.TagNumber(21)
  WearAmbientCopy ensureAmbientCopy() => $_ensure(8);

  @$pb.TagNumber(22)
  $core.String get upNextEmoji => $_getSZ(9);
  @$pb.TagNumber(22)
  set upNextEmoji($core.String value) => $_setString(9, value);
  @$pb.TagNumber(22)
  $core.bool hasUpNextEmoji() => $_has(9);
  @$pb.TagNumber(22)
  void clearUpNextEmoji() => $_clearField(22);

  /// A ramp set, or a lift's last set, just done, which asks how it went: the three answers in the phone's words. The watch
  /// shows them as buttons and answers with AnswerQuestionIntent. Unset when
  /// nothing is asked.
  @$pb.TagNumber(23)
  WearQuestion get question => $_getN(10);
  @$pb.TagNumber(23)
  set question(WearQuestion value) => $_setField(23, value);
  @$pb.TagNumber(23)
  $core.bool hasQuestion() => $_has(10);
  @$pb.TagNumber(23)
  void clearQuestion() => $_clearField(23);
  @$pb.TagNumber(23)
  WearQuestion ensureQuestion() => $_ensure(10);

  /// Lifting a timed set: its seconds. The watch counts down from
  /// lifting_started_at_ms + this instead of up. 0 for any other set.
  @$pb.TagNumber(24)
  $core.int get liftingTargetSeconds => $_getIZ(11);
  @$pb.TagNumber(24)
  set liftingTargetSeconds($core.int value) => $_setSignedInt32(11, value);
  @$pb.TagNumber(24)
  $core.bool hasLiftingTargetSeconds() => $_has(11);
  @$pb.TagNumber(24)
  void clearLiftingTargetSeconds() => $_clearField(24);

  /// The times are unix ms on the phone's clock. Until 1.0 they were
  /// seconds at 4, 6, 15 and 16, and 1.0 sent ms at those same numbers, so
  /// a watch and a phone on either side of it read each other's times 1000
  /// times off; they moved here, and those numbers are never used again.
  @$pb.TagNumber(25)
  $fixnum.Int64 get workoutStartedAtMs => $_getI64(12);
  @$pb.TagNumber(25)
  set workoutStartedAtMs($fixnum.Int64 value) => $_setInt64(12, value);
  @$pb.TagNumber(25)
  $core.bool hasWorkoutStartedAtMs() => $_has(12);
  @$pb.TagNumber(25)
  void clearWorkoutStartedAtMs() => $_clearField(25);

  @$pb.TagNumber(26)
  $fixnum.Int64 get restUntilMs => $_getI64(13);
  @$pb.TagNumber(26)
  set restUntilMs($fixnum.Int64 value) => $_setInt64(13, value);
  @$pb.TagNumber(26)
  $core.bool hasRestUntilMs() => $_has(13);
  @$pb.TagNumber(26)
  void clearRestUntilMs() => $_clearField(26);

  @$pb.TagNumber(27)
  $fixnum.Int64 get liftingStartedAtMs => $_getI64(14);
  @$pb.TagNumber(27)
  set liftingStartedAtMs($fixnum.Int64 value) => $_setInt64(14, value);
  @$pb.TagNumber(27)
  $core.bool hasLiftingStartedAtMs() => $_has(14);
  @$pb.TagNumber(27)
  void clearLiftingStartedAtMs() => $_clearField(27);

  @$pb.TagNumber(28)
  $fixnum.Int64 get lastSetEndedAtMs => $_getI64(15);
  @$pb.TagNumber(28)
  set lastSetEndedAtMs($fixnum.Int64 value) => $_setInt64(15, value);
  @$pb.TagNumber(28)
  $core.bool hasLastSetEndedAtMs() => $_has(15);
  @$pb.TagNumber(28)
  void clearLastSetEndedAtMs() => $_clearField(28);

  /// What this snapshot's fields mean, in the version the phone that sent
  /// it knows. A watch shows only a snapshot of the version it knows, and
  /// for any other asks for the phone or the watch app to be updated, rather
  /// than read a field as something it no longer is. Bumped only when a
  /// change can't be a new field. 0 (unset): a phone from before it.
  @$pb.TagNumber(29)
  $core.int get wireVersion => $_getIZ(16);
  @$pb.TagNumber(29)
  set wireVersion($core.int value) => $_setSignedInt32(16, value);
  @$pb.TagNumber(29)
  $core.bool hasWireVersion() => $_has(16);
  @$pb.TagNumber(29)
  void clearWireVersion() => $_clearField(29);

  /// What a tap on the set in hand leads to, so the watch shows it at once
  /// and the phone's own picture replaces it. Unset when the phone can't say
  /// before the tap (a set that asks how it went, the last set, a set on an
  /// interval): the watch waits, as for any other tap.
  @$pb.TagNumber(30)
  WearAfterTap get afterTap => $_getN(17);
  @$pb.TagNumber(30)
  set afterTap(WearAfterTap value) => $_setField(30, value);
  @$pb.TagNumber(30)
  $core.bool hasAfterTap() => $_has(17);
  @$pb.TagNumber(30)
  void clearAfterTap() => $_clearField(30);
  @$pb.TagNumber(30)
  WearAfterTap ensureAfterTap() => $_ensure(17);

  /// The latest intent (WearIntent.intent_id) the phone has dealt with: the
  /// watch's answer to its tap. Empty before any, and from an older phone.
  @$pb.TagNumber(31)
  $core.String get lastIntentId => $_getSZ(18);
  @$pb.TagNumber(31)
  set lastIntentId($core.String value) => $_setString(18, value);
  @$pb.TagNumber(31)
  $core.bool hasLastIntentId() => $_has(18);
  @$pb.TagNumber(31)
  void clearLastIntentId() => $_clearField(31);

  /// When this copy was sent, on the phone's clock: what the watch reads the
  /// phone's clock from. A watch that asks is sent the last snapshot again,
  /// and emitted_at_ms, which puts snapshots in order, is when that was made.
  /// Unset by an older phone: emitted_at_ms then.
  @$pb.TagNumber(32)
  $fixnum.Int64 get sentAtMs => $_getI64(19);
  @$pb.TagNumber(32)
  set sentAtMs($fixnum.Int64 value) => $_setInt64(19, value);
  @$pb.TagNumber(32)
  $core.bool hasSentAtMs() => $_has(19);
  @$pb.TagNumber(32)
  void clearSentAtMs() => $_clearField(32);

  /// What the last answer made next time, for a few seconds. Unset otherwise.
  @$pb.TagNumber(33)
  WearTold get told => $_getN(20);
  @$pb.TagNumber(33)
  set told(WearTold value) => $_setField(33, value);
  @$pb.TagNumber(33)
  $core.bool hasTold() => $_has(20);
  @$pb.TagNumber(33)
  void clearTold() => $_clearField(33);
  @$pb.TagNumber(33)
  WearTold ensureTold() => $_ensure(20);

  /// LIFTING a set done at a pace: rep n is due at lifting_started_at_ms +
  /// lifting_lead_ms + n × this. 0 for any other set (then so are the rest,
  /// and lifting_target_seconds is 0 for a paced one).
  @$pb.TagNumber(40)
  $core.int get liftingRepMs => $_getIZ(21);
  @$pb.TagNumber(40)
  set liftingRepMs($core.int value) => $_setSignedInt32(21, value);
  @$pb.TagNumber(40)
  $core.bool hasLiftingRepMs() => $_has(21);
  @$pb.TagNumber(40)
  void clearLiftingRepMs() => $_clearField(40);

  @$pb.TagNumber(41)
  $core.int get liftingLeadMs => $_getIZ(22);
  @$pb.TagNumber(41)
  set liftingLeadMs($core.int value) => $_setSignedInt32(22, value);
  @$pb.TagNumber(41)
  $core.bool hasLiftingLeadMs() => $_has(22);
  @$pb.TagNumber(41)
  void clearLiftingLeadMs() => $_clearField(41);

  @$pb.TagNumber(42)
  $core.int get liftingTargetReps => $_getIZ(23);
  @$pb.TagNumber(42)
  set liftingTargetReps($core.int value) => $_setSignedInt32(23, value);
  @$pb.TagNumber(42)
  $core.bool hasLiftingTargetReps() => $_has(23);
  @$pb.TagNumber(42)
  void clearLiftingTargetReps() => $_clearField(42);

  @$pb.TagNumber(43)
  $core.bool get liftingOpenEnded => $_getBF(24);
  @$pb.TagNumber(43)
  set liftingOpenEnded($core.bool value) => $_setBool(24, value);
  @$pb.TagNumber(43)
  $core.bool hasLiftingOpenEnded() => $_has(24);
  @$pb.TagNumber(43)
  void clearLiftingOpenEnded() => $_clearField(43);
}

/// What an answer made next time, shown in place of the weight until
/// `until_ms` (the phone's clock).
class WearTold extends $pb.GeneratedMessage {
  factory WearTold({
    $core.String? title,
    $core.String? text,
    $fixnum.Int64? untilMs,
  }) {
    final result = create();
    if (title != null) result.title = title;
    if (text != null) result.text = text;
    if (untilMs != null) result.untilMs = untilMs;
    return result;
  }

  WearTold._();

  factory WearTold.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WearTold.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WearTold',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'title')
    ..aOS(2, _omitFieldNames ? '' : 'text')
    ..aInt64(3, _omitFieldNames ? '' : 'untilMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearTold clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearTold copyWith(void Function(WearTold) updates) =>
      super.copyWith((message) => updates(message as WearTold)) as WearTold;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WearTold create() => WearTold._();
  @$core.override
  WearTold createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WearTold getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<WearTold>(create);
  static WearTold? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get title => $_getSZ(0);
  @$pb.TagNumber(1)
  set title($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasTitle() => $_has(0);
  @$pb.TagNumber(1)
  void clearTitle() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get text => $_getSZ(1);
  @$pb.TagNumber(2)
  set text($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasText() => $_has(1);
  @$pb.TagNumber(2)
  void clearText() => $_clearField(2);

  @$pb.TagNumber(3)
  $fixnum.Int64 get untilMs => $_getI64(2);
  @$pb.TagNumber(3)
  set untilMs($fixnum.Int64 value) => $_setInt64(2, value);
  @$pb.TagNumber(3)
  $core.bool hasUntilMs() => $_has(2);
  @$pb.TagNumber(3)
  void clearUntilMs() => $_clearField(3);
}

class WearQuestion extends $pb.GeneratedMessage {
  factory WearQuestion({
    $core.String? setId,
    $core.String? title,
    $core.Iterable<WearAnswer>? answers,
    $core.String? skipLabel,
  }) {
    final result = create();
    if (setId != null) result.setId = setId;
    if (title != null) result.title = title;
    if (answers != null) result.answers.addAll(answers);
    if (skipLabel != null) result.skipLabel = skipLabel;
    return result;
  }

  WearQuestion._();

  factory WearQuestion.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WearQuestion.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WearQuestion',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'setId')
    ..aOS(2, _omitFieldNames ? '' : 'title')
    ..pPM<WearAnswer>(3, _omitFieldNames ? '' : 'answers',
        subBuilder: WearAnswer.create)
    ..aOS(4, _omitFieldNames ? '' : 'skipLabel')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearQuestion clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearQuestion copyWith(void Function(WearQuestion) updates) =>
      super.copyWith((message) => updates(message as WearQuestion))
          as WearQuestion;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WearQuestion create() => WearQuestion._();
  @$core.override
  WearQuestion createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WearQuestion getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WearQuestion>(create);
  static WearQuestion? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get setId => $_getSZ(0);
  @$pb.TagNumber(1)
  set setId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSetId() => $_has(0);
  @$pb.TagNumber(1)
  void clearSetId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get title => $_getSZ(1);
  @$pb.TagNumber(2)
  set title($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasTitle() => $_has(1);
  @$pb.TagNumber(2)
  void clearTitle() => $_clearField(2);

  @$pb.TagNumber(3)
  $pb.PbList<WearAnswer> get answers => $_getList(2);

  /// Back to the face without answering (the phone just moves on).
  @$pb.TagNumber(4)
  $core.String get skipLabel => $_getSZ(3);
  @$pb.TagNumber(4)
  set skipLabel($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasSkipLabel() => $_has(3);
  @$pb.TagNumber(4)
  void clearSkipLabel() => $_clearField(4);
}

class WearAnswer extends $pb.GeneratedMessage {
  factory WearAnswer({
    QuickAnswer? answer,
    $core.String? label,
  }) {
    final result = create();
    if (answer != null) result.answer = answer;
    if (label != null) result.label = label;
    return result;
  }

  WearAnswer._();

  factory WearAnswer.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WearAnswer.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WearAnswer',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aE<QuickAnswer>(1, _omitFieldNames ? '' : 'answer',
        enumValues: QuickAnswer.values)
    ..aOS(2, _omitFieldNames ? '' : 'label')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearAnswer clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearAnswer copyWith(void Function(WearAnswer) updates) =>
      super.copyWith((message) => updates(message as WearAnswer)) as WearAnswer;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WearAnswer create() => WearAnswer._();
  @$core.override
  WearAnswer createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WearAnswer getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WearAnswer>(create);
  static WearAnswer? _defaultInstance;

  @$pb.TagNumber(1)
  QuickAnswer get answer => $_getN(0);
  @$pb.TagNumber(1)
  set answer(QuickAnswer value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasAnswer() => $_has(0);
  @$pb.TagNumber(1)
  void clearAnswer() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get label => $_getSZ(1);
  @$pb.TagNumber(2)
  set label($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasLabel() => $_has(1);
  @$pb.TagNumber(2)
  void clearLabel() => $_clearField(2);
}

class WearCompletionSummary extends $pb.GeneratedMessage {
  factory WearCompletionSummary({
    $core.String? durationText,
    $core.int? completedWorkingSets,
    $core.String? volumeText,
  }) {
    final result = create();
    if (durationText != null) result.durationText = durationText;
    if (completedWorkingSets != null)
      result.completedWorkingSets = completedWorkingSets;
    if (volumeText != null) result.volumeText = volumeText;
    return result;
  }

  WearCompletionSummary._();

  factory WearCompletionSummary.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WearCompletionSummary.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WearCompletionSummary',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'durationText')
    ..aI(2, _omitFieldNames ? '' : 'completedWorkingSets')
    ..aOS(4, _omitFieldNames ? '' : 'volumeText')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearCompletionSummary clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearCompletionSummary copyWith(
          void Function(WearCompletionSummary) updates) =>
      super.copyWith((message) => updates(message as WearCompletionSummary))
          as WearCompletionSummary;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WearCompletionSummary create() => WearCompletionSummary._();
  @$core.override
  WearCompletionSummary createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WearCompletionSummary getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WearCompletionSummary>(create);
  static WearCompletionSummary? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get durationText => $_getSZ(0);
  @$pb.TagNumber(1)
  set durationText($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasDurationText() => $_has(0);
  @$pb.TagNumber(1)
  void clearDurationText() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get completedWorkingSets => $_getIZ(1);
  @$pb.TagNumber(2)
  set completedWorkingSets($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasCompletedWorkingSets() => $_has(1);
  @$pb.TagNumber(2)
  void clearCompletedWorkingSets() => $_clearField(2);

  @$pb.TagNumber(4)
  $core.String get volumeText => $_getSZ(2);
  @$pb.TagNumber(4)
  set volumeText($core.String value) => $_setString(2, value);
  @$pb.TagNumber(4)
  $core.bool hasVolumeText() => $_has(2);
  @$pb.TagNumber(4)
  void clearVolumeText() => $_clearField(4);
}

class CompleteSetIntent extends $pb.GeneratedMessage {
  factory CompleteSetIntent({
    $core.String? workoutId,
    $core.String? setId,
    $core.int? reps,
    $core.double? actualWeight,
    $fixnum.Int64? completedAtMs,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (setId != null) result.setId = setId;
    if (reps != null) result.reps = reps;
    if (actualWeight != null) result.actualWeight = actualWeight;
    if (completedAtMs != null) result.completedAtMs = completedAtMs;
    return result;
  }

  CompleteSetIntent._();

  factory CompleteSetIntent.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory CompleteSetIntent.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'CompleteSetIntent',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'setId')
    ..aI(3, _omitFieldNames ? '' : 'reps')
    ..aD(4, _omitFieldNames ? '' : 'actualWeight',
        fieldType: $pb.PbFieldType.OF)
    ..aInt64(7, _omitFieldNames ? '' : 'completedAtMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  CompleteSetIntent clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  CompleteSetIntent copyWith(void Function(CompleteSetIntent) updates) =>
      super.copyWith((message) => updates(message as CompleteSetIntent))
          as CompleteSetIntent;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static CompleteSetIntent create() => CompleteSetIntent._();
  @$core.override
  CompleteSetIntent createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static CompleteSetIntent getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<CompleteSetIntent>(create);
  static CompleteSetIntent? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get setId => $_getSZ(1);
  @$pb.TagNumber(2)
  set setId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSetId() => $_has(1);
  @$pb.TagNumber(2)
  void clearSetId() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get reps => $_getIZ(2);
  @$pb.TagNumber(3)
  set reps($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasReps() => $_has(2);
  @$pb.TagNumber(3)
  void clearReps() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.double get actualWeight => $_getN(3);
  @$pb.TagNumber(4)
  set actualWeight($core.double value) => $_setFloat(3, value);
  @$pb.TagNumber(4)
  $core.bool hasActualWeight() => $_has(3);
  @$pb.TagNumber(4)
  void clearActualWeight() => $_clearField(4);

  /// The first tap, on the phone's clock. Until 1.0 it was seconds at 5.
  @$pb.TagNumber(7)
  $fixnum.Int64 get completedAtMs => $_getI64(4);
  @$pb.TagNumber(7)
  set completedAtMs($fixnum.Int64 value) => $_setInt64(4, value);
  @$pb.TagNumber(7)
  $core.bool hasCompletedAtMs() => $_has(4);
  @$pb.TagNumber(7)
  void clearCompletedAtMs() => $_clearField(7);
}

class StartSetIntent extends $pb.GeneratedMessage {
  factory StartSetIntent({
    $core.String? workoutId,
    $core.String? setId,
    $fixnum.Int64? startedAtMs,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (setId != null) result.setId = setId;
    if (startedAtMs != null) result.startedAtMs = startedAtMs;
    return result;
  }

  StartSetIntent._();

  factory StartSetIntent.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory StartSetIntent.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'StartSetIntent',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'setId')
    ..aInt64(4, _omitFieldNames ? '' : 'startedAtMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  StartSetIntent clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  StartSetIntent copyWith(void Function(StartSetIntent) updates) =>
      super.copyWith((message) => updates(message as StartSetIntent))
          as StartSetIntent;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static StartSetIntent create() => StartSetIntent._();
  @$core.override
  StartSetIntent createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static StartSetIntent getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<StartSetIntent>(create);
  static StartSetIntent? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get setId => $_getSZ(1);
  @$pb.TagNumber(2)
  set setId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSetId() => $_has(1);
  @$pb.TagNumber(2)
  void clearSetId() => $_clearField(2);

  /// The tap, on the phone's clock. Until 1.0 it was seconds at 3.
  @$pb.TagNumber(4)
  $fixnum.Int64 get startedAtMs => $_getI64(2);
  @$pb.TagNumber(4)
  set startedAtMs($fixnum.Int64 value) => $_setInt64(2, value);
  @$pb.TagNumber(4)
  $core.bool hasStartedAtMs() => $_has(2);
  @$pb.TagNumber(4)
  void clearStartedAtMs() => $_clearField(4);
}

/// A tap on a set's circle on the watch: the phone does what a tap on its own
/// circle does (start, done, a rep off, undone).
class TapSetIntent extends $pb.GeneratedMessage {
  factory TapSetIntent({
    $core.String? workoutId,
    $core.String? setId,
    $fixnum.Int64? atMs,
    WearCircleState? seenState,
    $core.String? seenText,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (setId != null) result.setId = setId;
    if (atMs != null) result.atMs = atMs;
    if (seenState != null) result.seenState = seenState;
    if (seenText != null) result.seenText = seenText;
    return result;
  }

  TapSetIntent._();

  factory TapSetIntent.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory TapSetIntent.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'TapSetIntent',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'setId')
    ..aInt64(3, _omitFieldNames ? '' : 'atMs')
    ..aE<WearCircleState>(4, _omitFieldNames ? '' : 'seenState',
        enumValues: WearCircleState.values)
    ..aOS(5, _omitFieldNames ? '' : 'seenText')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TapSetIntent clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TapSetIntent copyWith(void Function(TapSetIntent) updates) =>
      super.copyWith((message) => updates(message as TapSetIntent))
          as TapSetIntent;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static TapSetIntent create() => TapSetIntent._();
  @$core.override
  TapSetIntent createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static TapSetIntent getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<TapSetIntent>(create);
  static TapSetIntent? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get setId => $_getSZ(1);
  @$pb.TagNumber(2)
  set setId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSetId() => $_has(1);
  @$pb.TagNumber(2)
  void clearSetId() => $_clearField(2);

  @$pb.TagNumber(3)
  $fixnum.Int64 get atMs => $_getI64(2);
  @$pb.TagNumber(3)
  set atMs($fixnum.Int64 value) => $_setInt64(2, value);
  @$pb.TagNumber(3)
  $core.bool hasAtMs() => $_has(2);
  @$pb.TagNumber(3)
  void clearAtMs() => $_clearField(3);

  /// The set's circle as the watch showed it. What a tap does depends on it,
  /// so the phone ignores a tap on one that has moved on since (a set done on
  /// the phone meanwhile would lose a rep). Unset by an older watch.
  @$pb.TagNumber(4)
  WearCircleState get seenState => $_getN(3);
  @$pb.TagNumber(4)
  set seenState(WearCircleState value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasSeenState() => $_has(3);
  @$pb.TagNumber(4)
  void clearSeenState() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.String get seenText => $_getSZ(4);
  @$pb.TagNumber(5)
  set seenText($core.String value) => $_setString(4, value);
  @$pb.TagNumber(5)
  $core.bool hasSeenText() => $_has(4);
  @$pb.TagNumber(5)
  void clearSeenText() => $_clearField(5);
}

class EndWorkoutIntent extends $pb.GeneratedMessage {
  factory EndWorkoutIntent({
    $core.String? workoutId,
    $fixnum.Int64? endedAtMs,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (endedAtMs != null) result.endedAtMs = endedAtMs;
    return result;
  }

  EndWorkoutIntent._();

  factory EndWorkoutIntent.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory EndWorkoutIntent.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'EndWorkoutIntent',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aInt64(2, _omitFieldNames ? '' : 'endedAtMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EndWorkoutIntent clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EndWorkoutIntent copyWith(void Function(EndWorkoutIntent) updates) =>
      super.copyWith((message) => updates(message as EndWorkoutIntent))
          as EndWorkoutIntent;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static EndWorkoutIntent create() => EndWorkoutIntent._();
  @$core.override
  EndWorkoutIntent createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static EndWorkoutIntent getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<EndWorkoutIntent>(create);
  static EndWorkoutIntent? _defaultInstance;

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

/// An answer to the question on the watch.
class AnswerQuestionIntent extends $pb.GeneratedMessage {
  factory AnswerQuestionIntent({
    $core.String? workoutId,
    $core.String? setId,
    QuickAnswer? answer,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (setId != null) result.setId = setId;
    if (answer != null) result.answer = answer;
    return result;
  }

  AnswerQuestionIntent._();

  factory AnswerQuestionIntent.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory AnswerQuestionIntent.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'AnswerQuestionIntent',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'setId')
    ..aE<QuickAnswer>(3, _omitFieldNames ? '' : 'answer',
        enumValues: QuickAnswer.values)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AnswerQuestionIntent clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  AnswerQuestionIntent copyWith(void Function(AnswerQuestionIntent) updates) =>
      super.copyWith((message) => updates(message as AnswerQuestionIntent))
          as AnswerQuestionIntent;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static AnswerQuestionIntent create() => AnswerQuestionIntent._();
  @$core.override
  AnswerQuestionIntent createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static AnswerQuestionIntent getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<AnswerQuestionIntent>(create);
  static AnswerQuestionIntent? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get setId => $_getSZ(1);
  @$pb.TagNumber(2)
  set setId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSetId() => $_has(1);
  @$pb.TagNumber(2)
  void clearSetId() => $_clearField(2);

  @$pb.TagNumber(3)
  QuickAnswer get answer => $_getN(2);
  @$pb.TagNumber(3)
  set answer(QuickAnswer value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasAnswer() => $_has(2);
  @$pb.TagNumber(3)
  void clearAnswer() => $_clearField(3);
}

/// The watch is buzzing this set's reps: the phone needn't.
class CueingIntent extends $pb.GeneratedMessage {
  factory CueingIntent({
    $core.String? workoutId,
    $core.String? setId,
    $fixnum.Int64? startedAtMs,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (setId != null) result.setId = setId;
    if (startedAtMs != null) result.startedAtMs = startedAtMs;
    return result;
  }

  CueingIntent._();

  factory CueingIntent.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory CueingIntent.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'CueingIntent',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aOS(2, _omitFieldNames ? '' : 'setId')
    ..aInt64(3, _omitFieldNames ? '' : 'startedAtMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  CueingIntent clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  CueingIntent copyWith(void Function(CueingIntent) updates) =>
      super.copyWith((message) => updates(message as CueingIntent))
          as CueingIntent;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static CueingIntent create() => CueingIntent._();
  @$core.override
  CueingIntent createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static CueingIntent getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<CueingIntent>(create);
  static CueingIntent? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get setId => $_getSZ(1);
  @$pb.TagNumber(2)
  set setId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSetId() => $_has(1);
  @$pb.TagNumber(2)
  void clearSetId() => $_clearField(2);

  @$pb.TagNumber(3)
  $fixnum.Int64 get startedAtMs => $_getI64(2);
  @$pb.TagNumber(3)
  set startedAtMs($fixnum.Int64 value) => $_setInt64(2, value);
  @$pb.TagNumber(3)
  $core.bool hasStartedAtMs() => $_has(2);
  @$pb.TagNumber(3)
  void clearStartedAtMs() => $_clearField(3);
}

enum WearIntent_Intent {
  completeSet,
  endWorkout,
  startSet,
  tapSet,
  answerQuestion,
  cueing,
  notSet
}

class WearIntent extends $pb.GeneratedMessage {
  factory WearIntent({
    $core.String? intentId,
    CompleteSetIntent? completeSet,
    EndWorkoutIntent? endWorkout,
    StartSetIntent? startSet,
    TapSetIntent? tapSet,
    AnswerQuestionIntent? answerQuestion,
    CueingIntent? cueing,
  }) {
    final result = create();
    if (intentId != null) result.intentId = intentId;
    if (completeSet != null) result.completeSet = completeSet;
    if (endWorkout != null) result.endWorkout = endWorkout;
    if (startSet != null) result.startSet = startSet;
    if (tapSet != null) result.tapSet = tapSet;
    if (answerQuestion != null) result.answerQuestion = answerQuestion;
    if (cueing != null) result.cueing = cueing;
    return result;
  }

  WearIntent._();

  factory WearIntent.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WearIntent.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static const $core.Map<$core.int, WearIntent_Intent> _WearIntent_IntentByTag =
      {
    11: WearIntent_Intent.completeSet,
    13: WearIntent_Intent.endWorkout,
    17: WearIntent_Intent.startSet,
    19: WearIntent_Intent.tapSet,
    20: WearIntent_Intent.answerQuestion,
    21: WearIntent_Intent.cueing,
    0: WearIntent_Intent.notSet
  };
  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WearIntent',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..oo(0, [11, 13, 17, 19, 20, 21])
    ..aOS(1, _omitFieldNames ? '' : 'intentId')
    ..aOM<CompleteSetIntent>(11, _omitFieldNames ? '' : 'completeSet',
        subBuilder: CompleteSetIntent.create)
    ..aOM<EndWorkoutIntent>(13, _omitFieldNames ? '' : 'endWorkout',
        subBuilder: EndWorkoutIntent.create)
    ..aOM<StartSetIntent>(17, _omitFieldNames ? '' : 'startSet',
        subBuilder: StartSetIntent.create)
    ..aOM<TapSetIntent>(19, _omitFieldNames ? '' : 'tapSet',
        subBuilder: TapSetIntent.create)
    ..aOM<AnswerQuestionIntent>(20, _omitFieldNames ? '' : 'answerQuestion',
        subBuilder: AnswerQuestionIntent.create)
    ..aOM<CueingIntent>(21, _omitFieldNames ? '' : 'cueing',
        subBuilder: CueingIntent.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearIntent clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearIntent copyWith(void Function(WearIntent) updates) =>
      super.copyWith((message) => updates(message as WearIntent)) as WearIntent;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WearIntent create() => WearIntent._();
  @$core.override
  WearIntent createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WearIntent getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WearIntent>(create);
  static WearIntent? _defaultInstance;

  @$pb.TagNumber(11)
  @$pb.TagNumber(13)
  @$pb.TagNumber(17)
  @$pb.TagNumber(19)
  @$pb.TagNumber(20)
  @$pb.TagNumber(21)
  WearIntent_Intent whichIntent() => _WearIntent_IntentByTag[$_whichOneof(0)]!;
  @$pb.TagNumber(11)
  @$pb.TagNumber(13)
  @$pb.TagNumber(17)
  @$pb.TagNumber(19)
  @$pb.TagNumber(20)
  @$pb.TagNumber(21)
  void clearIntent() => $_clearField($_whichOneof(0));

  @$pb.TagNumber(1)
  $core.String get intentId => $_getSZ(0);
  @$pb.TagNumber(1)
  set intentId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasIntentId() => $_has(0);
  @$pb.TagNumber(1)
  void clearIntentId() => $_clearField(1);

  @$pb.TagNumber(11)
  CompleteSetIntent get completeSet => $_getN(1);
  @$pb.TagNumber(11)
  set completeSet(CompleteSetIntent value) => $_setField(11, value);
  @$pb.TagNumber(11)
  $core.bool hasCompleteSet() => $_has(1);
  @$pb.TagNumber(11)
  void clearCompleteSet() => $_clearField(11);
  @$pb.TagNumber(11)
  CompleteSetIntent ensureCompleteSet() => $_ensure(1);

  @$pb.TagNumber(13)
  EndWorkoutIntent get endWorkout => $_getN(2);
  @$pb.TagNumber(13)
  set endWorkout(EndWorkoutIntent value) => $_setField(13, value);
  @$pb.TagNumber(13)
  $core.bool hasEndWorkout() => $_has(2);
  @$pb.TagNumber(13)
  void clearEndWorkout() => $_clearField(13);
  @$pb.TagNumber(13)
  EndWorkoutIntent ensureEndWorkout() => $_ensure(2);

  @$pb.TagNumber(17)
  StartSetIntent get startSet => $_getN(3);
  @$pb.TagNumber(17)
  set startSet(StartSetIntent value) => $_setField(17, value);
  @$pb.TagNumber(17)
  $core.bool hasStartSet() => $_has(3);
  @$pb.TagNumber(17)
  void clearStartSet() => $_clearField(17);
  @$pb.TagNumber(17)
  StartSetIntent ensureStartSet() => $_ensure(3);

  @$pb.TagNumber(19)
  TapSetIntent get tapSet => $_getN(4);
  @$pb.TagNumber(19)
  set tapSet(TapSetIntent value) => $_setField(19, value);
  @$pb.TagNumber(19)
  $core.bool hasTapSet() => $_has(4);
  @$pb.TagNumber(19)
  void clearTapSet() => $_clearField(19);
  @$pb.TagNumber(19)
  TapSetIntent ensureTapSet() => $_ensure(4);

  @$pb.TagNumber(20)
  AnswerQuestionIntent get answerQuestion => $_getN(5);
  @$pb.TagNumber(20)
  set answerQuestion(AnswerQuestionIntent value) => $_setField(20, value);
  @$pb.TagNumber(20)
  $core.bool hasAnswerQuestion() => $_has(5);
  @$pb.TagNumber(20)
  void clearAnswerQuestion() => $_clearField(20);
  @$pb.TagNumber(20)
  AnswerQuestionIntent ensureAnswerQuestion() => $_ensure(5);

  @$pb.TagNumber(21)
  CueingIntent get cueing => $_getN(6);
  @$pb.TagNumber(21)
  set cueing(CueingIntent value) => $_setField(21, value);
  @$pb.TagNumber(21)
  $core.bool hasCueing() => $_has(6);
  @$pb.TagNumber(21)
  void clearCueing() => $_clearField(21);
  @$pb.TagNumber(21)
  CueingIntent ensureCueing() => $_ensure(6);
}

class WearSensorBatch extends $pb.GeneratedMessage {
  factory WearSensorBatch({
    $core.String? batchId,
    $core.String? workoutId,
    $core.Iterable<$0.WorkoutHeartRatePoint>? heartRate,
  }) {
    final result = create();
    if (batchId != null) result.batchId = batchId;
    if (workoutId != null) result.workoutId = workoutId;
    if (heartRate != null) result.heartRate.addAll(heartRate);
    return result;
  }

  WearSensorBatch._();

  factory WearSensorBatch.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WearSensorBatch.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WearSensorBatch',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'batchId')
    ..aOS(2, _omitFieldNames ? '' : 'workoutId')
    ..pPM<$0.WorkoutHeartRatePoint>(3, _omitFieldNames ? '' : 'heartRate',
        subBuilder: $0.WorkoutHeartRatePoint.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearSensorBatch clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearSensorBatch copyWith(void Function(WearSensorBatch) updates) =>
      super.copyWith((message) => updates(message as WearSensorBatch))
          as WearSensorBatch;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WearSensorBatch create() => WearSensorBatch._();
  @$core.override
  WearSensorBatch createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WearSensorBatch getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WearSensorBatch>(create);
  static WearSensorBatch? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get batchId => $_getSZ(0);
  @$pb.TagNumber(1)
  set batchId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasBatchId() => $_has(0);
  @$pb.TagNumber(1)
  void clearBatchId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get workoutId => $_getSZ(1);
  @$pb.TagNumber(2)
  set workoutId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasWorkoutId() => $_has(1);
  @$pb.TagNumber(2)
  void clearWorkoutId() => $_clearField(2);

  /// Each reading at its time on the watch's estimate of the phone's clock.
  @$pb.TagNumber(3)
  $pb.PbList<$0.WorkoutHeartRatePoint> get heartRate => $_getList(2);
}

class WearSensorBatchAck extends $pb.GeneratedMessage {
  factory WearSensorBatchAck({
    $core.String? batchId,
    $core.String? workoutId,
  }) {
    final result = create();
    if (batchId != null) result.batchId = batchId;
    if (workoutId != null) result.workoutId = workoutId;
    return result;
  }

  WearSensorBatchAck._();

  factory WearSensorBatchAck.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WearSensorBatchAck.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WearSensorBatchAck',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'batchId')
    ..aOS(2, _omitFieldNames ? '' : 'workoutId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearSensorBatchAck clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WearSensorBatchAck copyWith(void Function(WearSensorBatchAck) updates) =>
      super.copyWith((message) => updates(message as WearSensorBatchAck))
          as WearSensorBatchAck;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WearSensorBatchAck create() => WearSensorBatchAck._();
  @$core.override
  WearSensorBatchAck createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WearSensorBatchAck getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WearSensorBatchAck>(create);
  static WearSensorBatchAck? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get batchId => $_getSZ(0);
  @$pb.TagNumber(1)
  set batchId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasBatchId() => $_has(0);
  @$pb.TagNumber(1)
  void clearBatchId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get workoutId => $_getSZ(1);
  @$pb.TagNumber(2)
  set workoutId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasWorkoutId() => $_has(1);
  @$pb.TagNumber(2)
  void clearWorkoutId() => $_clearField(2);
}

const $core.bool _omitFieldNames =
    $core.bool.fromEnvironment('protobuf.omit_field_names');
const $core.bool _omitMessageNames =
    $core.bool.fromEnvironment('protobuf.omit_message_names');
