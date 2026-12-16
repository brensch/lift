// This is a generated file - do not edit.
//
// Generated from workout/v1/settings.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports
// ignore_for_file: unused_import

import 'dart:convert' as $convert;
import 'dart:core' as $core;
import 'dart:typed_data' as $typed_data;

@$core.Deprecated('Use weightUnitDescriptor instead')
const WeightUnit$json = {
  '1': 'WeightUnit',
  '2': [
    {'1': 'WEIGHT_UNIT_UNSPECIFIED', '2': 0},
    {'1': 'WEIGHT_UNIT_LB', '2': 1},
    {'1': 'WEIGHT_UNIT_KG', '2': 2},
  ],
};

/// Descriptor for `WeightUnit`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List weightUnitDescriptor = $convert.base64Decode(
    'CgpXZWlnaHRVbml0EhsKF1dFSUdIVF9VTklUX1VOU1BFQ0lGSUVEEAASEgoOV0VJR0hUX1VOSV'
    'RfTEIQARISCg5XRUlHSFRfVU5JVF9LRxAC');

@$core.Deprecated('Use plateColorDescriptor instead')
const PlateColor$json = {
  '1': 'PlateColor',
  '2': [
    {'1': 'weight', '3': 1, '4': 1, '5': 2, '10': 'weight'},
    {'1': 'hex_color', '3': 2, '4': 1, '5': 9, '10': 'hexColor'},
  ],
};

/// Descriptor for `PlateColor`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List plateColorDescriptor = $convert.base64Decode(
    'CgpQbGF0ZUNvbG9yEhYKBndlaWdodBgBIAEoAlIGd2VpZ2h0EhsKCWhleF9jb2xvchgCIAEoCV'
    'IIaGV4Q29sb3I=');

@$core.Deprecated('Use plateColorsConfigDescriptor instead')
const PlateColorsConfig$json = {
  '1': 'PlateColorsConfig',
  '2': [
    {
      '1': 'plates',
      '3': 1,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.PlateColor',
      '10': 'plates'
    },
  ],
};

/// Descriptor for `PlateColorsConfig`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List plateColorsConfigDescriptor = $convert.base64Decode(
    'ChFQbGF0ZUNvbG9yc0NvbmZpZxIuCgZwbGF0ZXMYASADKAsyFi53b3Jrb3V0LnYxLlBsYXRlQ2'
    '9sb3JSBnBsYXRlcw==');

@$core.Deprecated('Use weightUnitConfigDescriptor instead')
const WeightUnitConfig$json = {
  '1': 'WeightUnitConfig',
  '2': [
    {
      '1': 'unit',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.workout.v1.WeightUnit',
      '10': 'unit'
    },
  ],
};

/// Descriptor for `WeightUnitConfig`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List weightUnitConfigDescriptor = $convert.base64Decode(
    'ChBXZWlnaHRVbml0Q29uZmlnEioKBHVuaXQYASABKA4yFi53b3Jrb3V0LnYxLldlaWdodFVuaX'
    'RSBHVuaXQ=');

@$core.Deprecated('Use foodUnitConfigDescriptor instead')
const FoodUnitConfig$json = {
  '1': 'FoodUnitConfig',
  '2': [
    {'1': 'key', '3': 1, '4': 1, '5': 9, '10': 'key'},
  ],
};

/// Descriptor for `FoodUnitConfig`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List foodUnitConfigDescriptor =
    $convert.base64Decode('Cg5Gb29kVW5pdENvbmZpZxIQCgNrZXkYASABKAlSA2tleQ==');

@$core.Deprecated('Use foodDescriptor instead')
const Food$json = {
  '1': 'Food',
  '2': [
    {'1': 'key', '3': 1, '4': 1, '5': 9, '10': 'key'},
    {'1': 'kcal', '3': 2, '4': 1, '5': 5, '10': 'kcal'},
  ],
};

/// Descriptor for `Food`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List foodDescriptor = $convert.base64Decode(
    'CgRGb29kEhAKA2tleRgBIAEoCVIDa2V5EhIKBGtjYWwYAiABKAVSBGtjYWw=');

@$core.Deprecated('Use userSettingDescriptor instead')
const UserSetting$json = {
  '1': 'UserSetting',
  '2': [
    {
      '1': 'plate_colors',
      '3': 10,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.PlateColorsConfig',
      '9': 0,
      '10': 'plateColors'
    },
    {
      '1': 'weight_unit',
      '3': 12,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.WeightUnitConfig',
      '9': 0,
      '10': 'weightUnit'
    },
    {
      '1': 'food_unit',
      '3': 13,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.FoodUnitConfig',
      '9': 0,
      '10': 'foodUnit'
    },
  ],
  '8': [
    {'1': 'setting'},
  ],
};

/// Descriptor for `UserSetting`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List userSettingDescriptor = $convert.base64Decode(
    'CgtVc2VyU2V0dGluZxJCCgxwbGF0ZV9jb2xvcnMYCiABKAsyHS53b3Jrb3V0LnYxLlBsYXRlQ2'
    '9sb3JzQ29uZmlnSABSC3BsYXRlQ29sb3JzEj8KC3dlaWdodF91bml0GAwgASgLMhwud29ya291'
    'dC52MS5XZWlnaHRVbml0Q29uZmlnSABSCndlaWdodFVuaXQSOQoJZm9vZF91bml0GA0gASgLMh'
    'oud29ya291dC52MS5Gb29kVW5pdENvbmZpZ0gAUghmb29kVW5pdEIJCgdzZXR0aW5n');

@$core.Deprecated('Use updateSettingRequestDescriptor instead')
const UpdateSettingRequest$json = {
  '1': 'UpdateSettingRequest',
  '2': [
    {
      '1': 'setting',
      '3': 1,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.UserSetting',
      '10': 'setting'
    },
  ],
};

/// Descriptor for `UpdateSettingRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List updateSettingRequestDescriptor = $convert.base64Decode(
    'ChRVcGRhdGVTZXR0aW5nUmVxdWVzdBIxCgdzZXR0aW5nGAEgASgLMhcud29ya291dC52MS5Vc2'
    'VyU2V0dGluZ1IHc2V0dGluZw==');

@$core.Deprecated('Use updateSettingResponseDescriptor instead')
const UpdateSettingResponse$json = {
  '1': 'UpdateSettingResponse',
};

/// Descriptor for `UpdateSettingResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List updateSettingResponseDescriptor =
    $convert.base64Decode('ChVVcGRhdGVTZXR0aW5nUmVzcG9uc2U=');

@$core.Deprecated('Use getSettingsRequestDescriptor instead')
const GetSettingsRequest$json = {
  '1': 'GetSettingsRequest',
};

/// Descriptor for `GetSettingsRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List getSettingsRequestDescriptor =
    $convert.base64Decode('ChJHZXRTZXR0aW5nc1JlcXVlc3Q=');

@$core.Deprecated('Use getSettingsResponseDescriptor instead')
const GetSettingsResponse$json = {
  '1': 'GetSettingsResponse',
  '2': [
    {
      '1': 'settings',
      '3': 1,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.UserSetting',
      '10': 'settings'
    },
  ],
};

/// Descriptor for `GetSettingsResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List getSettingsResponseDescriptor = $convert.base64Decode(
    'ChNHZXRTZXR0aW5nc1Jlc3BvbnNlEjMKCHNldHRpbmdzGAEgAygLMhcud29ya291dC52MS5Vc2'
    'VyU2V0dGluZ1IIc2V0dGluZ3M=');

@$core.Deprecated('Use listFoodsRequestDescriptor instead')
const ListFoodsRequest$json = {
  '1': 'ListFoodsRequest',
};

/// Descriptor for `ListFoodsRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List listFoodsRequestDescriptor =
    $convert.base64Decode('ChBMaXN0Rm9vZHNSZXF1ZXN0');

@$core.Deprecated('Use listFoodsResponseDescriptor instead')
const ListFoodsResponse$json = {
  '1': 'ListFoodsResponse',
  '2': [
    {
      '1': 'foods',
      '3': 1,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.Food',
      '10': 'foods'
    },
    {
      '1': 'current',
      '3': 2,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.Food',
      '10': 'current'
    },
  ],
};

/// Descriptor for `ListFoodsResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List listFoodsResponseDescriptor = $convert.base64Decode(
    'ChFMaXN0Rm9vZHNSZXNwb25zZRImCgVmb29kcxgBIAMoCzIQLndvcmtvdXQudjEuRm9vZFIFZm'
    '9vZHMSKgoHY3VycmVudBgCIAEoCzIQLndvcmtvdXQudjEuRm9vZFIHY3VycmVudA==');
