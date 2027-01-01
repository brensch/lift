// This is a generated file - do not edit.
//
// Generated from workout/v1/settings.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports

import 'dart:core' as $core;

import 'package:protobuf/protobuf.dart' as $pb;

import 'settings.pbenum.dart';

export 'package:protobuf/protobuf.dart' show GeneratedMessageGenericExtensions;

export 'settings.pbenum.dart';

class PlateColor extends $pb.GeneratedMessage {
  factory PlateColor({
    $core.double? weight,
    $core.String? hexColor,
  }) {
    final result = create();
    if (weight != null) result.weight = weight;
    if (hexColor != null) result.hexColor = hexColor;
    return result;
  }

  PlateColor._();

  factory PlateColor.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory PlateColor.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PlateColor',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aD(1, _omitFieldNames ? '' : 'weight', fieldType: $pb.PbFieldType.OF)
    ..aOS(2, _omitFieldNames ? '' : 'hexColor')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlateColor clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlateColor copyWith(void Function(PlateColor) updates) =>
      super.copyWith((message) => updates(message as PlateColor)) as PlateColor;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static PlateColor create() => PlateColor._();
  @$core.override
  PlateColor createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static PlateColor getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PlateColor>(create);
  static PlateColor? _defaultInstance;

  @$pb.TagNumber(1)
  $core.double get weight => $_getN(0);
  @$pb.TagNumber(1)
  set weight($core.double value) => $_setFloat(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWeight() => $_has(0);
  @$pb.TagNumber(1)
  void clearWeight() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get hexColor => $_getSZ(1);
  @$pb.TagNumber(2)
  set hexColor($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasHexColor() => $_has(1);
  @$pb.TagNumber(2)
  void clearHexColor() => $_clearField(2);
}

class PlateColorsConfig extends $pb.GeneratedMessage {
  factory PlateColorsConfig({
    $core.Iterable<PlateColor>? plates,
  }) {
    final result = create();
    if (plates != null) result.plates.addAll(plates);
    return result;
  }

  PlateColorsConfig._();

  factory PlateColorsConfig.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory PlateColorsConfig.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PlateColorsConfig',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<PlateColor>(1, _omitFieldNames ? '' : 'plates',
        subBuilder: PlateColor.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlateColorsConfig clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlateColorsConfig copyWith(void Function(PlateColorsConfig) updates) =>
      super.copyWith((message) => updates(message as PlateColorsConfig))
          as PlateColorsConfig;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static PlateColorsConfig create() => PlateColorsConfig._();
  @$core.override
  PlateColorsConfig createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static PlateColorsConfig getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PlateColorsConfig>(create);
  static PlateColorsConfig? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<PlateColor> get plates => $_getList(0);
}

class WeightUnitConfig extends $pb.GeneratedMessage {
  factory WeightUnitConfig({
    WeightUnit? unit,
  }) {
    final result = create();
    if (unit != null) result.unit = unit;
    return result;
  }

  WeightUnitConfig._();

  factory WeightUnitConfig.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WeightUnitConfig.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WeightUnitConfig',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aE<WeightUnit>(1, _omitFieldNames ? '' : 'unit',
        enumValues: WeightUnit.values)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WeightUnitConfig clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WeightUnitConfig copyWith(void Function(WeightUnitConfig) updates) =>
      super.copyWith((message) => updates(message as WeightUnitConfig))
          as WeightUnitConfig;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WeightUnitConfig create() => WeightUnitConfig._();
  @$core.override
  WeightUnitConfig createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WeightUnitConfig getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WeightUnitConfig>(create);
  static WeightUnitConfig? _defaultInstance;

  @$pb.TagNumber(1)
  WeightUnit get unit => $_getN(0);
  @$pb.TagNumber(1)
  set unit(WeightUnit value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasUnit() => $_has(0);
  @$pb.TagNumber(1)
  void clearUnit() => $_clearField(1);
}

/// The food a lifetime's calories are counted in (the menu's burgers), by its
/// key in the core's list (`schlift_core::foods`): a name, not a number, so
/// the list can change. A key the core doesn't know reads as the default.
class FoodUnitConfig extends $pb.GeneratedMessage {
  factory FoodUnitConfig({
    $core.String? key,
  }) {
    final result = create();
    if (key != null) result.key = key;
    return result;
  }

  FoodUnitConfig._();

  factory FoodUnitConfig.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory FoodUnitConfig.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'FoodUnitConfig',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'key')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  FoodUnitConfig clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  FoodUnitConfig copyWith(void Function(FoodUnitConfig) updates) =>
      super.copyWith((message) => updates(message as FoodUnitConfig))
          as FoodUnitConfig;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static FoodUnitConfig create() => FoodUnitConfig._();
  @$core.override
  FoodUnitConfig createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static FoodUnitConfig getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<FoodUnitConfig>(create);
  static FoodUnitConfig? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get key => $_getSZ(0);
  @$pb.TagNumber(1)
  set key($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasKey() => $_has(0);
  @$pb.TagNumber(1)
  void clearKey() => $_clearField(1);
}

/// A food a total can be counted in: its key and the kcal in one.
class Food extends $pb.GeneratedMessage {
  factory Food({
    $core.String? key,
    $core.int? kcal,
  }) {
    final result = create();
    if (key != null) result.key = key;
    if (kcal != null) result.kcal = kcal;
    return result;
  }

  Food._();

  factory Food.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory Food.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Food',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'key')
    ..aI(2, _omitFieldNames ? '' : 'kcal')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Food clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Food copyWith(void Function(Food) updates) =>
      super.copyWith((message) => updates(message as Food)) as Food;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static Food create() => Food._();
  @$core.override
  Food createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static Food getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<Food>(create);
  static Food? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get key => $_getSZ(0);
  @$pb.TagNumber(1)
  set key($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasKey() => $_has(0);
  @$pb.TagNumber(1)
  void clearKey() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get kcal => $_getIZ(1);
  @$pb.TagNumber(2)
  set kcal($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasKcal() => $_has(1);
  @$pb.TagNumber(2)
  void clearKcal() => $_clearField(2);
}

/// The body the figure is drawn with, and that a lift never done starts by.
/// An account with none set is drawn at 1.
class BodyFigureConfig extends $pb.GeneratedMessage {
  factory BodyFigureConfig({
    $core.String? figure,
    $core.double? mix,
    $core.double? cake,
  }) {
    final result = create();
    if (figure != null) result.figure = figure;
    if (mix != null) result.mix = mix;
    if (cake != null) result.cake = cake;
    return result;
  }

  BodyFigureConfig._();

  factory BodyFigureConfig.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory BodyFigureConfig.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'BodyFigureConfig',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'figure')
    ..aD(2, _omitFieldNames ? '' : 'mix', fieldType: $pb.PbFieldType.OF)
    ..aD(3, _omitFieldNames ? '' : 'cake', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyFigureConfig clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BodyFigureConfig copyWith(void Function(BodyFigureConfig) updates) =>
      super.copyWith((message) => updates(message as BodyFigureConfig))
          as BodyFigureConfig;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static BodyFigureConfig create() => BodyFigureConfig._();
  @$core.override
  BodyFigureConfig createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static BodyFigureConfig getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<BodyFigureConfig>(create);
  static BodyFigureConfig? _defaultInstance;

  /// "m" or "f": what apps wrote before `mix`, and, until the account counts
  /// by small muscles, the nearest to `mix`, for an app that knows no other.
  /// "m" with a mix of 0 is an "m" alone, and reads as 1; anything else is
  /// read by `mix`. Read for good: events that hold it stay as they are.
  @$pb.TagNumber(1)
  $core.String get figure => $_getSZ(0);
  @$pb.TagNumber(1)
  set figure($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasFigure() => $_has(0);
  @$pb.TagNumber(1)
  void clearFigure() => $_clearField(1);

  /// How far from F (0) to M (1), anywhere between.
  @$pb.TagNumber(2)
  $core.double get mix => $_getN(1);
  @$pb.TagNumber(2)
  set mix($core.double value) => $_setFloat(1, value);
  @$pb.TagNumber(2)
  $core.bool hasMix() => $_has(1);
  @$pb.TagNumber(2)
  void clearMix() => $_clearField(2);

  /// How much more (to 1) or less (to -1) of a backside it has than it is
  /// drawn with. Only for how it looks.
  @$pb.TagNumber(3)
  $core.double get cake => $_getN(2);
  @$pb.TagNumber(3)
  set cake($core.double value) => $_setFloat(2, value);
  @$pb.TagNumber(3)
  $core.bool hasCake() => $_has(2);
  @$pb.TagNumber(3)
  void clearCake() => $_clearField(3);
}

/// What the person's empty barbell weighs, in each unit's own scale: 45 lb
/// and 20 kg until they say. Theirs whatever programme they are on: it goes
/// in the place of each programme's own (`equipment.plates.bar`).
class BarbellConfig extends $pb.GeneratedMessage {
  factory BarbellConfig({
    $core.double? lb,
    $core.double? kg,
  }) {
    final result = create();
    if (lb != null) result.lb = lb;
    if (kg != null) result.kg = kg;
    return result;
  }

  BarbellConfig._();

  factory BarbellConfig.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory BarbellConfig.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'BarbellConfig',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aD(1, _omitFieldNames ? '' : 'lb', fieldType: $pb.PbFieldType.OF)
    ..aD(2, _omitFieldNames ? '' : 'kg', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BarbellConfig clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BarbellConfig copyWith(void Function(BarbellConfig) updates) =>
      super.copyWith((message) => updates(message as BarbellConfig))
          as BarbellConfig;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static BarbellConfig create() => BarbellConfig._();
  @$core.override
  BarbellConfig createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static BarbellConfig getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<BarbellConfig>(create);
  static BarbellConfig? _defaultInstance;

  @$pb.TagNumber(1)
  $core.double get lb => $_getN(0);
  @$pb.TagNumber(1)
  set lb($core.double value) => $_setFloat(0, value);
  @$pb.TagNumber(1)
  $core.bool hasLb() => $_has(0);
  @$pb.TagNumber(1)
  void clearLb() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.double get kg => $_getN(1);
  @$pb.TagNumber(2)
  set kg($core.double value) => $_setFloat(1, value);
  @$pb.TagNumber(2)
  $core.bool hasKg() => $_has(1);
  @$pb.TagNumber(2)
  void clearKg() => $_clearField(2);
}

enum UserSetting_Setting {
  plateColors,
  weightUnit,
  foodUnit,
  bodyFigure,
  barbell,
  notSet
}

class UserSetting extends $pb.GeneratedMessage {
  factory UserSetting({
    PlateColorsConfig? plateColors,
    WeightUnitConfig? weightUnit,
    FoodUnitConfig? foodUnit,
    BodyFigureConfig? bodyFigure,
    BarbellConfig? barbell,
  }) {
    final result = create();
    if (plateColors != null) result.plateColors = plateColors;
    if (weightUnit != null) result.weightUnit = weightUnit;
    if (foodUnit != null) result.foodUnit = foodUnit;
    if (bodyFigure != null) result.bodyFigure = bodyFigure;
    if (barbell != null) result.barbell = barbell;
    return result;
  }

  UserSetting._();

  factory UserSetting.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory UserSetting.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static const $core.Map<$core.int, UserSetting_Setting>
      _UserSetting_SettingByTag = {
    10: UserSetting_Setting.plateColors,
    12: UserSetting_Setting.weightUnit,
    13: UserSetting_Setting.foodUnit,
    14: UserSetting_Setting.bodyFigure,
    15: UserSetting_Setting.barbell,
    0: UserSetting_Setting.notSet
  };
  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'UserSetting',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..oo(0, [10, 12, 13, 14, 15])
    ..aOM<PlateColorsConfig>(10, _omitFieldNames ? '' : 'plateColors',
        subBuilder: PlateColorsConfig.create)
    ..aOM<WeightUnitConfig>(12, _omitFieldNames ? '' : 'weightUnit',
        subBuilder: WeightUnitConfig.create)
    ..aOM<FoodUnitConfig>(13, _omitFieldNames ? '' : 'foodUnit',
        subBuilder: FoodUnitConfig.create)
    ..aOM<BodyFigureConfig>(14, _omitFieldNames ? '' : 'bodyFigure',
        subBuilder: BodyFigureConfig.create)
    ..aOM<BarbellConfig>(15, _omitFieldNames ? '' : 'barbell',
        subBuilder: BarbellConfig.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UserSetting clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UserSetting copyWith(void Function(UserSetting) updates) =>
      super.copyWith((message) => updates(message as UserSetting))
          as UserSetting;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static UserSetting create() => UserSetting._();
  @$core.override
  UserSetting createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static UserSetting getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<UserSetting>(create);
  static UserSetting? _defaultInstance;

  @$pb.TagNumber(10)
  @$pb.TagNumber(12)
  @$pb.TagNumber(13)
  @$pb.TagNumber(14)
  @$pb.TagNumber(15)
  UserSetting_Setting whichSetting() =>
      _UserSetting_SettingByTag[$_whichOneof(0)]!;
  @$pb.TagNumber(10)
  @$pb.TagNumber(12)
  @$pb.TagNumber(13)
  @$pb.TagNumber(14)
  @$pb.TagNumber(15)
  void clearSetting() => $_clearField($_whichOneof(0));

  @$pb.TagNumber(10)
  PlateColorsConfig get plateColors => $_getN(0);
  @$pb.TagNumber(10)
  set plateColors(PlateColorsConfig value) => $_setField(10, value);
  @$pb.TagNumber(10)
  $core.bool hasPlateColors() => $_has(0);
  @$pb.TagNumber(10)
  void clearPlateColors() => $_clearField(10);
  @$pb.TagNumber(10)
  PlateColorsConfig ensurePlateColors() => $_ensure(0);

  @$pb.TagNumber(12)
  WeightUnitConfig get weightUnit => $_getN(1);
  @$pb.TagNumber(12)
  set weightUnit(WeightUnitConfig value) => $_setField(12, value);
  @$pb.TagNumber(12)
  $core.bool hasWeightUnit() => $_has(1);
  @$pb.TagNumber(12)
  void clearWeightUnit() => $_clearField(12);
  @$pb.TagNumber(12)
  WeightUnitConfig ensureWeightUnit() => $_ensure(1);

  @$pb.TagNumber(13)
  FoodUnitConfig get foodUnit => $_getN(2);
  @$pb.TagNumber(13)
  set foodUnit(FoodUnitConfig value) => $_setField(13, value);
  @$pb.TagNumber(13)
  $core.bool hasFoodUnit() => $_has(2);
  @$pb.TagNumber(13)
  void clearFoodUnit() => $_clearField(13);
  @$pb.TagNumber(13)
  FoodUnitConfig ensureFoodUnit() => $_ensure(2);

  @$pb.TagNumber(14)
  BodyFigureConfig get bodyFigure => $_getN(3);
  @$pb.TagNumber(14)
  set bodyFigure(BodyFigureConfig value) => $_setField(14, value);
  @$pb.TagNumber(14)
  $core.bool hasBodyFigure() => $_has(3);
  @$pb.TagNumber(14)
  void clearBodyFigure() => $_clearField(14);
  @$pb.TagNumber(14)
  BodyFigureConfig ensureBodyFigure() => $_ensure(3);

  @$pb.TagNumber(15)
  BarbellConfig get barbell => $_getN(4);
  @$pb.TagNumber(15)
  set barbell(BarbellConfig value) => $_setField(15, value);
  @$pb.TagNumber(15)
  $core.bool hasBarbell() => $_has(4);
  @$pb.TagNumber(15)
  void clearBarbell() => $_clearField(15);
  @$pb.TagNumber(15)
  BarbellConfig ensureBarbell() => $_ensure(4);
}

class UpdateSettingRequest extends $pb.GeneratedMessage {
  factory UpdateSettingRequest({
    UserSetting? setting,
  }) {
    final result = create();
    if (setting != null) result.setting = setting;
    return result;
  }

  UpdateSettingRequest._();

  factory UpdateSettingRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory UpdateSettingRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'UpdateSettingRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<UserSetting>(1, _omitFieldNames ? '' : 'setting',
        subBuilder: UserSetting.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UpdateSettingRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UpdateSettingRequest copyWith(void Function(UpdateSettingRequest) updates) =>
      super.copyWith((message) => updates(message as UpdateSettingRequest))
          as UpdateSettingRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static UpdateSettingRequest create() => UpdateSettingRequest._();
  @$core.override
  UpdateSettingRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static UpdateSettingRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<UpdateSettingRequest>(create);
  static UpdateSettingRequest? _defaultInstance;

  @$pb.TagNumber(1)
  UserSetting get setting => $_getN(0);
  @$pb.TagNumber(1)
  set setting(UserSetting value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasSetting() => $_has(0);
  @$pb.TagNumber(1)
  void clearSetting() => $_clearField(1);
  @$pb.TagNumber(1)
  UserSetting ensureSetting() => $_ensure(0);
}

class UpdateSettingResponse extends $pb.GeneratedMessage {
  factory UpdateSettingResponse() => create();

  UpdateSettingResponse._();

  factory UpdateSettingResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory UpdateSettingResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'UpdateSettingResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UpdateSettingResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  UpdateSettingResponse copyWith(
          void Function(UpdateSettingResponse) updates) =>
      super.copyWith((message) => updates(message as UpdateSettingResponse))
          as UpdateSettingResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static UpdateSettingResponse create() => UpdateSettingResponse._();
  @$core.override
  UpdateSettingResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static UpdateSettingResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<UpdateSettingResponse>(create);
  static UpdateSettingResponse? _defaultInstance;
}

class GetSettingsRequest extends $pb.GeneratedMessage {
  factory GetSettingsRequest() => create();

  GetSettingsRequest._();

  factory GetSettingsRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetSettingsRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetSettingsRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetSettingsRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetSettingsRequest copyWith(void Function(GetSettingsRequest) updates) =>
      super.copyWith((message) => updates(message as GetSettingsRequest))
          as GetSettingsRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetSettingsRequest create() => GetSettingsRequest._();
  @$core.override
  GetSettingsRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetSettingsRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetSettingsRequest>(create);
  static GetSettingsRequest? _defaultInstance;
}

class GetSettingsResponse extends $pb.GeneratedMessage {
  factory GetSettingsResponse({
    $core.Iterable<UserSetting>? settings,
  }) {
    final result = create();
    if (settings != null) result.settings.addAll(settings);
    return result;
  }

  GetSettingsResponse._();

  factory GetSettingsResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetSettingsResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetSettingsResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<UserSetting>(1, _omitFieldNames ? '' : 'settings',
        subBuilder: UserSetting.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetSettingsResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetSettingsResponse copyWith(void Function(GetSettingsResponse) updates) =>
      super.copyWith((message) => updates(message as GetSettingsResponse))
          as GetSettingsResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetSettingsResponse create() => GetSettingsResponse._();
  @$core.override
  GetSettingsResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetSettingsResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetSettingsResponse>(create);
  static GetSettingsResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<UserSetting> get settings => $_getList(0);
}

/// The foods a total can be counted in (the core's `ListFoods`).
class ListFoodsRequest extends $pb.GeneratedMessage {
  factory ListFoodsRequest() => create();

  ListFoodsRequest._();

  factory ListFoodsRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListFoodsRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListFoodsRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListFoodsRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListFoodsRequest copyWith(void Function(ListFoodsRequest) updates) =>
      super.copyWith((message) => updates(message as ListFoodsRequest))
          as ListFoodsRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListFoodsRequest create() => ListFoodsRequest._();
  @$core.override
  ListFoodsRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListFoodsRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListFoodsRequest>(create);
  static ListFoodsRequest? _defaultInstance;
}

class ListFoodsResponse extends $pb.GeneratedMessage {
  factory ListFoodsResponse({
    $core.Iterable<Food>? foods,
    Food? current,
  }) {
    final result = create();
    if (foods != null) result.foods.addAll(foods);
    if (current != null) result.current = current;
    return result;
  }

  ListFoodsResponse._();

  factory ListFoodsResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ListFoodsResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ListFoodsResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<Food>(1, _omitFieldNames ? '' : 'foods', subBuilder: Food.create)
    ..aOM<Food>(2, _omitFieldNames ? '' : 'current', subBuilder: Food.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListFoodsResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ListFoodsResponse copyWith(void Function(ListFoodsResponse) updates) =>
      super.copyWith((message) => updates(message as ListFoodsResponse))
          as ListFoodsResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ListFoodsResponse create() => ListFoodsResponse._();
  @$core.override
  ListFoodsResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ListFoodsResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ListFoodsResponse>(create);
  static ListFoodsResponse? _defaultInstance;

  /// Every one, the default first.
  @$pb.TagNumber(1)
  $pb.PbList<Food> get foods => $_getList(0);

  /// The one the account's totals are counted in: the one picked, else the
  /// default (also for one picked on a newer app that this core lacks).
  @$pb.TagNumber(2)
  Food get current => $_getN(1);
  @$pb.TagNumber(2)
  set current(Food value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasCurrent() => $_has(1);
  @$pb.TagNumber(2)
  void clearCurrent() => $_clearField(2);
  @$pb.TagNumber(2)
  Food ensureCurrent() => $_ensure(1);
}

const $core.bool _omitFieldNames =
    $core.bool.fromEnvironment('protobuf.omit_field_names');
const $core.bool _omitMessageNames =
    $core.bool.fromEnvironment('protobuf.omit_message_names');
