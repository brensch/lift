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

import 'package:protobuf/protobuf.dart' as $pb;

/// How an exercise is loaded. Drives the equipment filter in the picker
/// and the size of a progression step.
class EquipmentKind extends $pb.ProtobufEnum {
  static const EquipmentKind EQUIPMENT_KIND_UNSPECIFIED =
      EquipmentKind._(0, _omitEnumNames ? '' : 'EQUIPMENT_KIND_UNSPECIFIED');
  static const EquipmentKind EQUIPMENT_KIND_BARBELL =
      EquipmentKind._(1, _omitEnumNames ? '' : 'EQUIPMENT_KIND_BARBELL');
  static const EquipmentKind EQUIPMENT_KIND_DUMBBELL =
      EquipmentKind._(2, _omitEnumNames ? '' : 'EQUIPMENT_KIND_DUMBBELL');
  static const EquipmentKind EQUIPMENT_KIND_MACHINE =
      EquipmentKind._(3, _omitEnumNames ? '' : 'EQUIPMENT_KIND_MACHINE');
  static const EquipmentKind EQUIPMENT_KIND_CABLE =
      EquipmentKind._(4, _omitEnumNames ? '' : 'EQUIPMENT_KIND_CABLE');
  static const EquipmentKind EQUIPMENT_KIND_BODYWEIGHT =
      EquipmentKind._(5, _omitEnumNames ? '' : 'EQUIPMENT_KIND_BODYWEIGHT');

  /// A resistance band: like bodyweight, no weight to load.
  static const EquipmentKind EQUIPMENT_KIND_BAND =
      EquipmentKind._(6, _omitEnumNames ? '' : 'EQUIPMENT_KIND_BAND');

  /// Only what an exercise is shown and looked for as (ExerciseInfo.shown_as):
  /// both load as a dumbbell.
  static const EquipmentKind EQUIPMENT_KIND_KETTLEBELL =
      EquipmentKind._(7, _omitEnumNames ? '' : 'EQUIPMENT_KIND_KETTLEBELL');
  static const EquipmentKind EQUIPMENT_KIND_OTHER =
      EquipmentKind._(8, _omitEnumNames ? '' : 'EQUIPMENT_KIND_OTHER');

  static const $core.List<EquipmentKind> values = <EquipmentKind>[
    EQUIPMENT_KIND_UNSPECIFIED,
    EQUIPMENT_KIND_BARBELL,
    EQUIPMENT_KIND_DUMBBELL,
    EQUIPMENT_KIND_MACHINE,
    EQUIPMENT_KIND_CABLE,
    EQUIPMENT_KIND_BODYWEIGHT,
    EQUIPMENT_KIND_BAND,
    EQUIPMENT_KIND_KETTLEBELL,
    EQUIPMENT_KIND_OTHER,
  ];

  static final $core.List<EquipmentKind?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 8);
  static EquipmentKind? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const EquipmentKind._(super.value, super.name);
}

/// How many more reps a calibration rung done in full had left in it. Each
/// answer counts as a reserve in the rung's shown max (core/src/plan.rs):
/// 0–1 as 0.5, 2–4 as 3, 5+ as 8. Just right is no number: the weight is the
/// right one, so the set counts as it would unanswered, and a ramp ends there
/// with the working sets at the weight just lifted.
class RepsLeft extends $pb.ProtobufEnum {
  static const RepsLeft REPS_LEFT_UNSPECIFIED =
      RepsLeft._(0, _omitEnumNames ? '' : 'REPS_LEFT_UNSPECIFIED');
  static const RepsLeft REPS_LEFT_ZERO_TO_ONE =
      RepsLeft._(1, _omitEnumNames ? '' : 'REPS_LEFT_ZERO_TO_ONE');
  static const RepsLeft REPS_LEFT_TWO_TO_FOUR =
      RepsLeft._(2, _omitEnumNames ? '' : 'REPS_LEFT_TWO_TO_FOUR');
  static const RepsLeft REPS_LEFT_FIVE_PLUS =
      RepsLeft._(3, _omitEnumNames ? '' : 'REPS_LEFT_FIVE_PLUS');
  static const RepsLeft REPS_LEFT_JUST_RIGHT =
      RepsLeft._(4, _omitEnumNames ? '' : 'REPS_LEFT_JUST_RIGHT');

  static const $core.List<RepsLeft> values = <RepsLeft>[
    REPS_LEFT_UNSPECIFIED,
    REPS_LEFT_ZERO_TO_ONE,
    REPS_LEFT_TWO_TO_FOUR,
    REPS_LEFT_FIVE_PLUS,
    REPS_LEFT_JUST_RIGHT,
  ];

  static final $core.List<RepsLeft?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 4);
  static RepsLeft? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const RepsLeft._(super.value, super.name);
}

class PlanReasonKind extends $pb.ProtobufEnum {
  static const PlanReasonKind PLAN_REASON_KIND_UNSPECIFIED =
      PlanReasonKind._(0, _omitEnumNames ? '' : 'PLAN_REASON_KIND_UNSPECIFIED');

  /// Every working rep hit last time: the max nudged up.
  static const PlanReasonKind PLAN_REASON_KIND_MAX_UP =
      PlanReasonKind._(1, _omitEnumNames ? '' : 'PLAN_REASON_KIND_MAX_UP');

  /// A rep missed last time: the max reset to the most a set showed.
  static const PlanReasonKind PLAN_REASON_KIND_MAX_FROM_MISS = PlanReasonKind._(
      2, _omitEnumNames ? '' : 'PLAN_REASON_KIND_MAX_FROM_MISS');

  /// Stopped early, a rushed miss, or the user lowered the weight: the max
  /// unchanged. `cause` says which when it was not the weight (STOPPED_EARLY,
  /// RUSHED).
  static const PlanReasonKind PLAN_REASON_KIND_HELD =
      PlanReasonKind._(3, _omitEnumNames ? '' : 'PLAN_REASON_KIND_HELD');

  /// Three weeks or more away (six or more): the max cut to 90% (80%).
  static const PlanReasonKind PLAN_REASON_KIND_TIME_OFF =
      PlanReasonKind._(4, _omitEnumNames ? '' : 'PLAN_REASON_KIND_TIME_OFF');

  /// Never done: a calibration ramp finds the max (a bodyweight lift
  /// starts at the bottom of its range).
  static const PlanReasonKind PLAN_REASON_KIND_FIRST_TIME =
      PlanReasonKind._(5, _omitEnumNames ? '' : 'PLAN_REASON_KIND_FIRST_TIME');

  /// The user's own weight and reps, set at `at`.
  static const PlanReasonKind PLAN_REASON_KIND_USER_SET =
      PlanReasonKind._(6, _omitEnumNames ? '' : 'PLAN_REASON_KIND_USER_SET');

  /// The plan against the lift's last session, what the user sees move:
  /// before/after are the weights (lb), reps_*/sets_* the reps and sets,
  /// and `cause` why. One of these comes first whenever the lift has a
  /// last session to compare with (not after an override or a ramp alone).
  /// Heavier than last time.
  static const PlanReasonKind PLAN_REASON_KIND_WEIGHT_UP =
      PlanReasonKind._(8, _omitEnumNames ? '' : 'PLAN_REASON_KIND_WEIGHT_UP');

  /// Lighter than last time.
  static const PlanReasonKind PLAN_REASON_KIND_WEIGHT_DOWN =
      PlanReasonKind._(9, _omitEnumNames ? '' : 'PLAN_REASON_KIND_WEIGHT_DOWN');

  /// The same weight, more reps.
  static const PlanReasonKind PLAN_REASON_KIND_REPS_UP =
      PlanReasonKind._(10, _omitEnumNames ? '' : 'PLAN_REASON_KIND_REPS_UP');

  /// The same weight, fewer reps.
  static const PlanReasonKind PLAN_REASON_KIND_REPS_DOWN =
      PlanReasonKind._(11, _omitEnumNames ? '' : 'PLAN_REASON_KIND_REPS_DOWN');

  /// The same weight and reps as last time.
  static const PlanReasonKind PLAN_REASON_KIND_SAME_AS_LAST = PlanReasonKind._(
      12, _omitEnumNames ? '' : 'PLAN_REASON_KIND_SAME_AS_LAST');

  /// The lift follows a progression of the program's other than the
  /// estimated max: `rule` names it, `text` is the program's note on it.
  static const PlanReasonKind PLAN_REASON_KIND_RULE =
      PlanReasonKind._(13, _omitEnumNames ? '' : 'PLAN_REASON_KIND_RULE');

  /// `count` sessions in a row with a rep missed: the weight cut to
  /// `after` from `before` (lb).
  static const PlanReasonKind PLAN_REASON_KIND_DELOAD =
      PlanReasonKind._(14, _omitEnumNames ? '' : 'PLAN_REASON_KIND_DELOAD');

  /// The lift's rule could not plan it (`text` says why): planned from the
  /// estimated max instead.
  static const PlanReasonKind PLAN_REASON_KIND_FALLBACK =
      PlanReasonKind._(15, _omitEnumNames ? '' : 'PLAN_REASON_KIND_FALLBACK');

  /// A cycle's step `count` of `of`: `after` is the fraction of the max.
  static const PlanReasonKind PLAN_REASON_KIND_CYCLE_STEP =
      PlanReasonKind._(16, _omitEnumNames ? '' : 'PLAN_REASON_KIND_CYCLE_STEP');

  static const $core.List<PlanReasonKind> values = <PlanReasonKind>[
    PLAN_REASON_KIND_UNSPECIFIED,
    PLAN_REASON_KIND_MAX_UP,
    PLAN_REASON_KIND_MAX_FROM_MISS,
    PLAN_REASON_KIND_HELD,
    PLAN_REASON_KIND_TIME_OFF,
    PLAN_REASON_KIND_FIRST_TIME,
    PLAN_REASON_KIND_USER_SET,
    PLAN_REASON_KIND_WEIGHT_UP,
    PLAN_REASON_KIND_WEIGHT_DOWN,
    PLAN_REASON_KIND_REPS_UP,
    PLAN_REASON_KIND_REPS_DOWN,
    PLAN_REASON_KIND_SAME_AS_LAST,
    PLAN_REASON_KIND_RULE,
    PLAN_REASON_KIND_DELOAD,
    PLAN_REASON_KIND_FALLBACK,
    PLAN_REASON_KIND_CYCLE_STEP,
  ];

  static final $core.List<PlanReasonKind?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 16);
  static PlanReasonKind? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const PlanReasonKind._(super.value, super.name);
}

/// Why a plan differs from (or matches) the lift's last session.
class PlanChangeCause extends $pb.ProtobufEnum {
  static const PlanChangeCause PLAN_CHANGE_CAUSE_UNSPECIFIED =
      PlanChangeCause._(
          0, _omitEnumNames ? '' : 'PLAN_CHANGE_CAUSE_UNSPECIFIED');

  /// Every rep hit last time.
  static const PlanChangeCause PLAN_CHANGE_CAUSE_HIT =
      PlanChangeCause._(1, _omitEnumNames ? '' : 'PLAN_CHANGE_CAUSE_HIT');

  /// A rep missed last time.
  static const PlanChangeCause PLAN_CHANGE_CAUSE_MISSED =
      PlanChangeCause._(2, _omitEnumNames ? '' : 'PLAN_CHANGE_CAUSE_MISSED');

  /// Last time stopped early: the max held.
  static const PlanChangeCause PLAN_CHANGE_CAUSE_STOPPED_EARLY =
      PlanChangeCause._(
          3, _omitEnumNames ? '' : 'PLAN_CHANGE_CAUSE_STOPPED_EARLY');

  /// A different number of sets: last time's sets would have kept last
  /// time's numbers (sets_before, sets_after).
  static const PlanChangeCause PLAN_CHANGE_CAUSE_SETS =
      PlanChangeCause._(4, _omitEnumNames ? '' : 'PLAN_CHANGE_CAUSE_SETS');

  /// Three weeks or more away (days_off): the max cut.
  static const PlanChangeCause PLAN_CHANGE_CAUSE_TIME_OFF =
      PlanChangeCause._(5, _omitEnumNames ? '' : 'PLAN_CHANGE_CAUSE_TIME_OFF');

  /// Every working set done, but a miss came before the previous set's rest
  /// was up: excused, the max held.
  static const PlanChangeCause PLAN_CHANGE_CAUSE_RUSHED =
      PlanChangeCause._(6, _omitEnumNames ? '' : 'PLAN_CHANGE_CAUSE_RUSHED');

  /// Every rep hit last time, and they said it was easy (LiftAnswer).
  static const PlanChangeCause PLAN_CHANGE_CAUSE_SAID_EASY =
      PlanChangeCause._(7, _omitEnumNames ? '' : 'PLAN_CHANGE_CAUSE_SAID_EASY');

  /// Every rep hit last time, and they said it was hard.
  static const PlanChangeCause PLAN_CHANGE_CAUSE_SAID_HARD =
      PlanChangeCause._(8, _omitEnumNames ? '' : 'PLAN_CHANGE_CAUSE_SAID_HARD');

  static const $core.List<PlanChangeCause> values = <PlanChangeCause>[
    PLAN_CHANGE_CAUSE_UNSPECIFIED,
    PLAN_CHANGE_CAUSE_HIT,
    PLAN_CHANGE_CAUSE_MISSED,
    PLAN_CHANGE_CAUSE_STOPPED_EARLY,
    PLAN_CHANGE_CAUSE_SETS,
    PLAN_CHANGE_CAUSE_TIME_OFF,
    PLAN_CHANGE_CAUSE_RUSHED,
    PLAN_CHANGE_CAUSE_SAID_EASY,
    PLAN_CHANGE_CAUSE_SAID_HARD,
  ];

  static final $core.List<PlanChangeCause?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 8);
  static PlanChangeCause? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const PlanChangeCause._(super.value, super.name);
}

/// A set's role within its lift (docs/plans/set-types.md).
class SetRole extends $pb.ProtobufEnum {
  /// A plain working set: every set recorded before roles, and a warmup or
  /// rung (which keep their own flags).
  static const SetRole SET_ROLE_UNSPECIFIED =
      SetRole._(0, _omitEnumNames ? '' : 'SET_ROLE_UNSPECIFIED');
  static const SetRole SET_ROLE_TOP =
      SetRole._(1, _omitEnumNames ? '' : 'SET_ROLE_TOP');
  static const SetRole SET_ROLE_BACKOFF =
      SetRole._(2, _omitEnumNames ? '' : 'SET_ROLE_BACKOFF');

  /// Straight after the set before it, lighter, no rest: taken to failure.
  static const SetRole SET_ROLE_DROP =
      SetRole._(3, _omitEnumNames ? '' : 'SET_ROLE_DROP');

  /// A short set after a short rest: rest-pause, myo-reps, clusters.
  static const SetRole SET_ROLE_MINI =
      SetRole._(4, _omitEnumNames ? '' : 'SET_ROLE_MINI');

  /// As many as you can: target_reps is the fewest that count as hit.
  static const SetRole SET_ROLE_AMRAP =
      SetRole._(5, _omitEnumNames ? '' : 'SET_ROLE_AMRAP');

  static const $core.List<SetRole> values = <SetRole>[
    SET_ROLE_UNSPECIFIED,
    SET_ROLE_TOP,
    SET_ROLE_BACKOFF,
    SET_ROLE_DROP,
    SET_ROLE_MINI,
    SET_ROLE_AMRAP,
  ];

  static final $core.List<SetRole?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 5);
  static SetRole? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const SetRole._(super.value, super.name);
}

/// How a lift went, as the person says once its last set is done: what each
/// answer does to the next session is the program's (AnswerSteps).
class LiftAnswer extends $pb.ProtobufEnum {
  static const LiftAnswer LIFT_ANSWER_UNSPECIFIED =
      LiftAnswer._(0, _omitEnumNames ? '' : 'LIFT_ANSWER_UNSPECIFIED');
  static const LiftAnswer LIFT_ANSWER_EASY =
      LiftAnswer._(1, _omitEnumNames ? '' : 'LIFT_ANSWER_EASY');
  static const LiftAnswer LIFT_ANSWER_PERFECT =
      LiftAnswer._(2, _omitEnumNames ? '' : 'LIFT_ANSWER_PERFECT');
  static const LiftAnswer LIFT_ANSWER_HARD =
      LiftAnswer._(3, _omitEnumNames ? '' : 'LIFT_ANSWER_HARD');

  static const $core.List<LiftAnswer> values = <LiftAnswer>[
    LIFT_ANSWER_UNSPECIFIED,
    LIFT_ANSWER_EASY,
    LIFT_ANSWER_PERFECT,
    LIFT_ANSWER_HARD,
  ];

  static final $core.List<LiftAnswer?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 3);
  static LiftAnswer? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const LiftAnswer._(super.value, super.name);
}

/// What a lift's number counts.
class Measure extends $pb.ProtobufEnum {
  /// Reps: every lift before measures.
  static const Measure MEASURE_UNSPECIFIED =
      Measure._(0, _omitEnumNames ? '' : 'MEASURE_UNSPECIFIED');
  static const Measure MEASURE_SECONDS =
      Measure._(1, _omitEnumNames ? '' : 'MEASURE_SECONDS');
  static const Measure MEASURE_METRES =
      Measure._(2, _omitEnumNames ? '' : 'MEASURE_METRES');

  static const $core.List<Measure> values = <Measure>[
    MEASURE_UNSPECIFIED,
    MEASURE_SECONDS,
    MEASURE_METRES,
  ];

  static final $core.List<Measure?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 2);
  static Measure? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const Measure._(super.value, super.name);
}

/// How a set's reps are done.
class SetStyle extends $pb.ProtobufEnum {
  /// Whole reps.
  static const SetStyle SET_STYLE_UNSPECIFIED =
      SetStyle._(0, _omitEnumNames ? '' : 'SET_STYLE_UNSPECIFIED');

  /// Short reps at one end of the movement: they say nothing of strength.
  static const SetStyle SET_STYLE_PULSE =
      SetStyle._(1, _omitEnumNames ? '' : 'SET_STYLE_PULSE');

  /// One and a quarter reps.
  static const SetStyle SET_STYLE_ONE_AND_QUARTER =
      SetStyle._(2, _omitEnumNames ? '' : 'SET_STYLE_ONE_AND_QUARTER');

  static const $core.List<SetStyle> values = <SetStyle>[
    SET_STYLE_UNSPECIFIED,
    SET_STYLE_PULSE,
    SET_STYLE_ONE_AND_QUARTER,
  ];

  static final $core.List<SetStyle?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 2);
  static SetStyle? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const SetStyle._(super.value, super.name);
}

class WeightChangeCause extends $pb.ProtobufEnum {
  static const WeightChangeCause WEIGHT_CHANGE_CAUSE_UNSPECIFIED =
      WeightChangeCause._(
          0, _omitEnumNames ? '' : 'WEIGHT_CHANGE_CAUSE_UNSPECIFIED');

  /// AdjustExerciseWeight, from the phone or the watch.
  static const WeightChangeCause WEIGHT_CHANGE_CAUSE_USER_ADJUST =
      WeightChangeCause._(
          1, _omitEnumNames ? '' : 'WEIGHT_CHANGE_CAUSE_USER_ADJUST');

  /// The calibration ramp's next rung.
  static const WeightChangeCause WEIGHT_CHANGE_CAUSE_CALIBRATION_STEP =
      WeightChangeCause._(
          2, _omitEnumNames ? '' : 'WEIGHT_CHANGE_CAUSE_CALIBRATION_STEP');

  /// The ramp done: the working weight set.
  static const WeightChangeCause WEIGHT_CHANGE_CAUSE_CALIBRATION_SETTLED =
      WeightChangeCause._(
          3, _omitEnumNames ? '' : 'WEIGHT_CHANGE_CAUSE_CALIBRATION_SETTLED');

  /// EditCompletedSet: the weight recorded on a done set fixed.
  static const WeightChangeCause WEIGHT_CHANGE_CAUSE_CORRECTION =
      WeightChangeCause._(
          4, _omitEnumNames ? '' : 'WEIGHT_CHANGE_CAUSE_CORRECTION');

  /// A set missed: the lift's sets still to do lighter (OnMiss.fraction),
  /// or back where they were once it's put back to every rep.
  static const WeightChangeCause WEIGHT_CHANGE_CAUSE_MISS =
      WeightChangeCause._(5, _omitEnumNames ? '' : 'WEIGHT_CHANGE_CAUSE_MISS');

  static const $core.List<WeightChangeCause> values = <WeightChangeCause>[
    WEIGHT_CHANGE_CAUSE_UNSPECIFIED,
    WEIGHT_CHANGE_CAUSE_USER_ADJUST,
    WEIGHT_CHANGE_CAUSE_CALIBRATION_STEP,
    WEIGHT_CHANGE_CAUSE_CALIBRATION_SETTLED,
    WEIGHT_CHANGE_CAUSE_CORRECTION,
    WEIGHT_CHANGE_CAUSE_MISS,
  ];

  static final $core.List<WeightChangeCause?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 5);
  static WeightChangeCause? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const WeightChangeCause._(super.value, super.name);
}

class LastChangeKind extends $pb.ProtobufEnum {
  static const LastChangeKind LAST_CHANGE_KIND_UNSPECIFIED =
      LastChangeKind._(0, _omitEnumNames ? '' : 'LAST_CHANGE_KIND_UNSPECIFIED');

  /// `exercise`'s sets: `fields` says what of them.
  static const LastChangeKind LAST_CHANGE_KIND_SETS =
      LastChangeKind._(1, _omitEnumNames ? '' : 'LAST_CHANGE_KIND_SETS');
  static const LastChangeKind LAST_CHANGE_KIND_ADDED =
      LastChangeKind._(2, _omitEnumNames ? '' : 'LAST_CHANGE_KIND_ADDED');
  static const LastChangeKind LAST_CHANGE_KIND_REMOVED =
      LastChangeKind._(3, _omitEnumNames ? '' : 'LAST_CHANGE_KIND_REMOVED');

  /// `exercise` took the place of `instead_of`.
  static const LastChangeKind LAST_CHANGE_KIND_SWAPPED =
      LastChangeKind._(4, _omitEnumNames ? '' : 'LAST_CHANGE_KIND_SWAPPED');
  static const LastChangeKind LAST_CHANGE_KIND_ORDER =
      LastChangeKind._(5, _omitEnumNames ? '' : 'LAST_CHANGE_KIND_ORDER');
  static const LastChangeKind LAST_CHANGE_KIND_GROUPED =
      LastChangeKind._(6, _omitEnumNames ? '' : 'LAST_CHANGE_KIND_GROUPED');
  static const LastChangeKind LAST_CHANGE_KIND_UNGROUPED =
      LastChangeKind._(7, _omitEnumNames ? '' : 'LAST_CHANGE_KIND_UNGROUPED');
  static const LastChangeKind LAST_CHANGE_KIND_WARMUPS_SKIPPED =
      LastChangeKind._(
          8, _omitEnumNames ? '' : 'LAST_CHANGE_KIND_WARMUPS_SKIPPED');

  /// All that a change they accepted did.
  static const LastChangeKind LAST_CHANGE_KIND_ACCEPTED =
      LastChangeKind._(9, _omitEnumNames ? '' : 'LAST_CHANGE_KIND_ACCEPTED');

  static const $core.List<LastChangeKind> values = <LastChangeKind>[
    LAST_CHANGE_KIND_UNSPECIFIED,
    LAST_CHANGE_KIND_SETS,
    LAST_CHANGE_KIND_ADDED,
    LAST_CHANGE_KIND_REMOVED,
    LAST_CHANGE_KIND_SWAPPED,
    LAST_CHANGE_KIND_ORDER,
    LAST_CHANGE_KIND_GROUPED,
    LAST_CHANGE_KIND_UNGROUPED,
    LAST_CHANGE_KIND_WARMUPS_SKIPPED,
    LAST_CHANGE_KIND_ACCEPTED,
  ];

  static final $core.List<LastChangeKind?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 9);
  static LastChangeKind? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const LastChangeKind._(super.value, super.name);
}

class RecordKind extends $pb.ProtobufEnum {
  static const RecordKind RECORD_KIND_UNSPECIFIED =
      RecordKind._(0, _omitEnumNames ? '' : 'RECORD_KIND_UNSPECIFIED');

  /// A heavier top set than ever.
  static const RecordKind RECORD_KIND_HEAVIEST =
      RecordKind._(1, _omitEnumNames ? '' : 'RECORD_KIND_HEAVIEST');

  /// A higher estimated max than ever.
  static const RecordKind RECORD_KIND_ESTIMATED_MAX =
      RecordKind._(2, _omitEnumNames ? '' : 'RECORD_KIND_ESTIMATED_MAX');

  /// More reps at the top set's weight than any session as heavy or
  /// heavier.
  static const RecordKind RECORD_KIND_REPS =
      RecordKind._(3, _omitEnumNames ? '' : 'RECORD_KIND_REPS');

  /// More working volume on the lift in one session than ever.
  static const RecordKind RECORD_KIND_LIFT_VOLUME =
      RecordKind._(4, _omitEnumNames ? '' : 'RECORD_KIND_LIFT_VOLUME');

  /// More working volume in one workout than ever.
  static const RecordKind RECORD_KIND_WORKOUT_VOLUME =
      RecordKind._(5, _omitEnumNames ? '' : 'RECORD_KIND_WORKOUT_VOLUME');

  static const $core.List<RecordKind> values = <RecordKind>[
    RECORD_KIND_UNSPECIFIED,
    RECORD_KIND_HEAVIEST,
    RECORD_KIND_ESTIMATED_MAX,
    RECORD_KIND_REPS,
    RECORD_KIND_LIFT_VOLUME,
    RECORD_KIND_WORKOUT_VOLUME,
  ];

  static final $core.List<RecordKind?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 5);
  static RecordKind? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const RecordKind._(super.value, super.name);
}

/// A set is pending, done or cancelled. The workout's state is derived from
/// one moment, when the last set was done, and that set's prescribed rest:
///   READY    no set done yet (the first set is up)
///   LIFTING  a set has been started and not yet done (counts up)
///   RESTING  the last done set's rest is still running (counts down)
///   YAPPING  that rest has run out and the next set isn't started (counts up)
///   ALL_DONE nothing left to do
/// There is no in-progress set.
class WorkoutState extends $pb.ProtobufEnum {
  static const WorkoutState WORKOUT_STATE_UNSPECIFIED =
      WorkoutState._(0, _omitEnumNames ? '' : 'WORKOUT_STATE_UNSPECIFIED');
  static const WorkoutState WORKOUT_STATE_ALL_DONE =
      WorkoutState._(1, _omitEnumNames ? '' : 'WORKOUT_STATE_ALL_DONE');
  static const WorkoutState WORKOUT_STATE_RESTING =
      WorkoutState._(3, _omitEnumNames ? '' : 'WORKOUT_STATE_RESTING');
  static const WorkoutState WORKOUT_STATE_READY =
      WorkoutState._(5, _omitEnumNames ? '' : 'WORKOUT_STATE_READY');
  static const WorkoutState WORKOUT_STATE_YAPPING =
      WorkoutState._(6, _omitEnumNames ? '' : 'WORKOUT_STATE_YAPPING');
  static const WorkoutState WORKOUT_STATE_LIFTING =
      WorkoutState._(7, _omitEnumNames ? '' : 'WORKOUT_STATE_LIFTING');

  static const $core.List<WorkoutState> values = <WorkoutState>[
    WORKOUT_STATE_UNSPECIFIED,
    WORKOUT_STATE_ALL_DONE,
    WORKOUT_STATE_RESTING,
    WORKOUT_STATE_READY,
    WORKOUT_STATE_YAPPING,
    WORKOUT_STATE_LIFTING,
  ];

  static final $core.List<WorkoutState?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 7);
  static WorkoutState? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const WorkoutState._(super.value, super.name);
}

class KeptState extends $pb.ProtobufEnum {
  static const KeptState KEPT_STATE_UNSPECIFIED =
      KeptState._(0, _omitEnumNames ? '' : 'KEPT_STATE_UNSPECIFIED');
  static const KeptState KEPT_STATE_KEPT =
      KeptState._(1, _omitEnumNames ? '' : 'KEPT_STATE_KEPT');
  static const KeptState KEPT_STATE_JUST_TODAY =
      KeptState._(2, _omitEnumNames ? '' : 'KEPT_STATE_JUST_TODAY');

  /// Nothing to write: the lift goes on from what is done today.
  static const KeptState KEPT_STATE_CARRIES_ON =
      KeptState._(3, _omitEnumNames ? '' : 'KEPT_STATE_CARRIES_ON');

  static const $core.List<KeptState> values = <KeptState>[
    KEPT_STATE_UNSPECIFIED,
    KEPT_STATE_KEPT,
    KEPT_STATE_JUST_TODAY,
    KEPT_STATE_CARRIES_ON,
  ];

  static final $core.List<KeptState?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 3);
  static KeptState? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const KeptState._(super.value, super.name);
}

class NextRule extends $pb.ProtobufEnum {
  /// By volume: the program's default rule.
  static const NextRule NEXT_RULE_UNSPECIFIED =
      NextRule._(0, _omitEnumNames ? '' : 'NEXT_RULE_UNSPECIFIED');
  static const NextRule NEXT_RULE_SEQUENCE =
      NextRule._(1, _omitEnumNames ? '' : 'NEXT_RULE_SEQUENCE');
  static const NextRule NEXT_RULE_SCHEDULE =
      NextRule._(2, _omitEnumNames ? '' : 'NEXT_RULE_SCHEDULE');

  static const $core.List<NextRule> values = <NextRule>[
    NEXT_RULE_UNSPECIFIED,
    NEXT_RULE_SEQUENCE,
    NEXT_RULE_SCHEDULE,
  ];

  static final $core.List<NextRule?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 2);
  static NextRule? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const NextRule._(super.value, super.name);
}

class RotationWarningKind extends $pb.ProtobufEnum {
  static const RotationWarningKind ROTATION_WARNING_KIND_UNSPECIFIED =
      RotationWarningKind._(
          0, _omitEnumNames ? '' : 'ROTATION_WARNING_KIND_UNSPECIFIED');

  /// A muscle nothing in rotation trains.
  static const RotationWarningKind ROTATION_WARNING_KIND_GAP =
      RotationWarningKind._(
          1, _omitEnumNames ? '' : 'ROTATION_WARNING_KIND_GAP');

  /// Two templates sharing over 70% of the smaller one's lifts.
  static const RotationWarningKind ROTATION_WARNING_KIND_OVERLAP =
      RotationWarningKind._(
          2, _omitEnumNames ? '' : 'ROTATION_WARNING_KIND_OVERLAP');

  static const $core.List<RotationWarningKind> values = <RotationWarningKind>[
    ROTATION_WARNING_KIND_UNSPECIFIED,
    ROTATION_WARNING_KIND_GAP,
    ROTATION_WARNING_KIND_OVERLAP,
  ];

  static final $core.List<RotationWarningKind?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 2);
  static RotationWarningKind? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const RotationWarningKind._(super.value, super.name);
}

class ChangeState extends $pb.ProtobufEnum {
  /// Waiting for the person.
  static const ChangeState CHANGE_STATE_UNSPECIFIED =
      ChangeState._(0, _omitEnumNames ? '' : 'CHANGE_STATE_UNSPECIFIED');
  static const ChangeState CHANGE_STATE_ACCEPTED =
      ChangeState._(1, _omitEnumNames ? '' : 'CHANGE_STATE_ACCEPTED');
  static const ChangeState CHANGE_STATE_DECLINED =
      ChangeState._(2, _omitEnumNames ? '' : 'CHANGE_STATE_DECLINED');

  /// Taken back for the sender: their access gone, or a newer programme
  /// from them in its place.
  static const ChangeState CHANGE_STATE_WITHDRAWN =
      ChangeState._(3, _omitEnumNames ? '' : 'CHANGE_STATE_WITHDRAWN');

  static const $core.List<ChangeState> values = <ChangeState>[
    CHANGE_STATE_UNSPECIFIED,
    CHANGE_STATE_ACCEPTED,
    CHANGE_STATE_DECLINED,
    CHANGE_STATE_WITHDRAWN,
  ];

  static final $core.List<ChangeState?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 3);
  static ChangeState? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const ChangeState._(super.value, super.name);
}

/// What a programme change does to a workout.
class ChangeVerb extends $pb.ProtobufEnum {
  static const ChangeVerb CHANGE_VERB_UNSPECIFIED =
      ChangeVerb._(0, _omitEnumNames ? '' : 'CHANGE_VERB_UNSPECIFIED');
  static const ChangeVerb CHANGE_VERB_ADD =
      ChangeVerb._(1, _omitEnumNames ? '' : 'CHANGE_VERB_ADD');
  static const ChangeVerb CHANGE_VERB_CHANGE =
      ChangeVerb._(2, _omitEnumNames ? '' : 'CHANGE_VERB_CHANGE');
  static const ChangeVerb CHANGE_VERB_REMOVE =
      ChangeVerb._(3, _omitEnumNames ? '' : 'CHANGE_VERB_REMOVE');

  static const $core.List<ChangeVerb> values = <ChangeVerb>[
    CHANGE_VERB_UNSPECIFIED,
    CHANGE_VERB_ADD,
    CHANGE_VERB_CHANGE,
    CHANGE_VERB_REMOVE,
  ];

  static final $core.List<ChangeVerb?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 3);
  static ChangeVerb? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const ChangeVerb._(super.value, super.name);
}

/// How the simulated sessions go.
class SimulatedEffort extends $pb.ProtobufEnum {
  static const SimulatedEffort SIMULATED_EFFORT_UNSPECIFIED = SimulatedEffort._(
      0, _omitEnumNames ? '' : 'SIMULATED_EFFORT_UNSPECIFIED');

  /// Every rep of every set.
  static const SimulatedEffort SIMULATED_EFFORT_ALL_HIT =
      SimulatedEffort._(1, _omitEnumNames ? '' : 'SIMULATED_EFFORT_ALL_HIT');

  /// The last set of each lift one rep short.
  static const SimulatedEffort SIMULATED_EFFORT_LAST_SET_SHORT =
      SimulatedEffort._(
          2, _omitEnumNames ? '' : 'SIMULATED_EFFORT_LAST_SET_SHORT');

  /// Every set one rep short.
  static const SimulatedEffort SIMULATED_EFFORT_ALL_SHORT =
      SimulatedEffort._(3, _omitEnumNames ? '' : 'SIMULATED_EFFORT_ALL_SHORT');

  /// All hit, but every `miss_every`th session of a lift the last set one
  /// rep short.
  static const SimulatedEffort SIMULATED_EFFORT_MISS_EVERY =
      SimulatedEffort._(4, _omitEnumNames ? '' : 'SIMULATED_EFFORT_MISS_EVERY');

  static const $core.List<SimulatedEffort> values = <SimulatedEffort>[
    SIMULATED_EFFORT_UNSPECIFIED,
    SIMULATED_EFFORT_ALL_HIT,
    SIMULATED_EFFORT_LAST_SET_SHORT,
    SIMULATED_EFFORT_ALL_SHORT,
    SIMULATED_EFFORT_MISS_EVERY,
  ];

  static final $core.List<SimulatedEffort?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 4);
  static SimulatedEffort? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const SimulatedEffort._(super.value, super.name);
}

class QuoteStatus extends $pb.ProtobufEnum {
  static const QuoteStatus QUOTE_STATUS_UNSPECIFIED =
      QuoteStatus._(0, _omitEnumNames ? '' : 'QUOTE_STATUS_UNSPECIFIED');
  static const QuoteStatus QUOTE_STATUS_WAITING =
      QuoteStatus._(1, _omitEnumNames ? '' : 'QUOTE_STATUS_WAITING');

  /// Everyone may be given it at the start of a workout.
  static const QuoteStatus QUOTE_STATUS_ACCEPTED =
      QuoteStatus._(2, _omitEnumNames ? '' : 'QUOTE_STATUS_ACCEPTED');
  static const QuoteStatus QUOTE_STATUS_DECLINED =
      QuoteStatus._(3, _omitEnumNames ? '' : 'QUOTE_STATUS_DECLINED');

  static const $core.List<QuoteStatus> values = <QuoteStatus>[
    QUOTE_STATUS_UNSPECIFIED,
    QUOTE_STATUS_WAITING,
    QUOTE_STATUS_ACCEPTED,
    QUOTE_STATUS_DECLINED,
  ];

  static final $core.List<QuoteStatus?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 3);
  static QuoteStatus? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const QuoteStatus._(super.value, super.name);
}

/// A platform's push service, which a phone's token is from.
class PushPlatform extends $pb.ProtobufEnum {
  static const PushPlatform PUSH_PLATFORM_UNSPECIFIED =
      PushPlatform._(0, _omitEnumNames ? '' : 'PUSH_PLATFORM_UNSPECIFIED');

  /// Apple's (APNs), for an App Store or TestFlight build.
  static const PushPlatform PUSH_PLATFORM_APNS =
      PushPlatform._(1, _omitEnumNames ? '' : 'PUSH_PLATFORM_APNS');

  /// Apple's development service, for a build run from Xcode.
  static const PushPlatform PUSH_PLATFORM_APNS_SANDBOX =
      PushPlatform._(2, _omitEnumNames ? '' : 'PUSH_PLATFORM_APNS_SANDBOX');

  /// Google's (FCM), for Android.
  static const PushPlatform PUSH_PLATFORM_FCM =
      PushPlatform._(3, _omitEnumNames ? '' : 'PUSH_PLATFORM_FCM');

  static const $core.List<PushPlatform> values = <PushPlatform>[
    PUSH_PLATFORM_UNSPECIFIED,
    PUSH_PLATFORM_APNS,
    PUSH_PLATFORM_APNS_SANDBOX,
    PUSH_PLATFORM_FCM,
  ];

  static final $core.List<PushPlatform?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 3);
  static PushPlatform? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const PushPlatform._(super.value, super.name);
}

const $core.bool _omitEnumNames =
    $core.bool.fromEnvironment('protobuf.omit_enum_names');
