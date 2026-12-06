// This is a generated file - do not edit.
//
// Generated from workout/v1/wearable.proto.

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

@$core.Deprecated('Use wearActionTypeDescriptor instead')
const WearActionType$json = {
  '1': 'WearActionType',
  '2': [
    {'1': 'WEAR_ACTION_TYPE_UNSPECIFIED', '2': 0},
    {'1': 'WEAR_ACTION_TYPE_COMPLETE_SET', '2': 2},
    {'1': 'WEAR_ACTION_TYPE_END_WORKOUT', '2': 4},
    {'1': 'WEAR_ACTION_TYPE_START_SET', '2': 8},
  ],
  '4': [
    {'1': 1, '2': 1},
    {'1': 3, '2': 3},
    {'1': 5, '2': 5},
    {'1': 6, '2': 6},
    {'1': 7, '2': 7},
  ],
  '5': [
    'WEAR_ACTION_TYPE_FEWER_REPS',
    'WEAR_ACTION_TYPE_SKIP_REST',
    'WEAR_ACTION_TYPE_RATE_EXERCISE',
    'WEAR_ACTION_TYPE_SKIP_WARMUP'
  ],
};

/// Descriptor for `WearActionType`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List wearActionTypeDescriptor = $convert.base64Decode(
    'Cg5XZWFyQWN0aW9uVHlwZRIgChxXRUFSX0FDVElPTl9UWVBFX1VOU1BFQ0lGSUVEEAASIQodV0'
    'VBUl9BQ1RJT05fVFlQRV9DT01QTEVURV9TRVQQAhIgChxXRUFSX0FDVElPTl9UWVBFX0VORF9X'
    'T1JLT1VUEAQSHgoaV0VBUl9BQ1RJT05fVFlQRV9TVEFSVF9TRVQQCCIECAEQASIECAMQAyIECA'
    'UQBSIECAYQBiIECAcQByobV0VBUl9BQ1RJT05fVFlQRV9GRVdFUl9SRVBTKhpXRUFSX0FDVElP'
    'Tl9UWVBFX1NLSVBfUkVTVCoeV0VBUl9BQ1RJT05fVFlQRV9SQVRFX0VYRVJDSVNFKhxXRUFSX0'
    'FDVElPTl9UWVBFX1NLSVBfV0FSTVVQ');

@$core.Deprecated('Use wearCircleStateDescriptor instead')
const WearCircleState$json = {
  '1': 'WearCircleState',
  '2': [
    {'1': 'WEAR_CIRCLE_STATE_UNSPECIFIED', '2': 0},
    {'1': 'WEAR_CIRCLE_STATE_PENDING', '2': 1},
    {'1': 'WEAR_CIRCLE_STATE_NEXT', '2': 2},
    {'1': 'WEAR_CIRCLE_STATE_LIFTING', '2': 3},
    {'1': 'WEAR_CIRCLE_STATE_FULL', '2': 4},
    {'1': 'WEAR_CIRCLE_STATE_SHORT', '2': 5},
    {'1': 'WEAR_CIRCLE_STATE_ZERO', '2': 6},
    {'1': 'WEAR_CIRCLE_STATE_SKIPPED', '2': 7},
  ],
};

/// Descriptor for `WearCircleState`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List wearCircleStateDescriptor = $convert.base64Decode(
    'Cg9XZWFyQ2lyY2xlU3RhdGUSIQodV0VBUl9DSVJDTEVfU1RBVEVfVU5TUEVDSUZJRUQQABIdCh'
    'lXRUFSX0NJUkNMRV9TVEFURV9QRU5ESU5HEAESGgoWV0VBUl9DSVJDTEVfU1RBVEVfTkVYVBAC'
    'Eh0KGVdFQVJfQ0lSQ0xFX1NUQVRFX0xJRlRJTkcQAxIaChZXRUFSX0NJUkNMRV9TVEFURV9GVU'
    'xMEAQSGwoXV0VBUl9DSVJDTEVfU1RBVEVfU0hPUlQQBRIaChZXRUFSX0NJUkNMRV9TVEFURV9a'
    'RVJPEAYSHQoZV0VBUl9DSVJDTEVfU1RBVEVfU0tJUFBFRBAH');

@$core.Deprecated('Use quickAnswerDescriptor instead')
const QuickAnswer$json = {
  '1': 'QuickAnswer',
  '2': [
    {'1': 'QUICK_ANSWER_UNSPECIFIED', '2': 0},
    {'1': 'QUICK_ANSWER_EASY', '2': 1},
    {'1': 'QUICK_ANSWER_HARD', '2': 2},
    {'1': 'QUICK_ANSWER_ONE_LESS', '2': 3},
  ],
};

/// Descriptor for `QuickAnswer`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List quickAnswerDescriptor = $convert.base64Decode(
    'CgtRdWlja0Fuc3dlchIcChhRVUlDS19BTlNXRVJfVU5TUEVDSUZJRUQQABIVChFRVUlDS19BTl'
    'NXRVJfRUFTWRABEhUKEVFVSUNLX0FOU1dFUl9IQVJEEAISGQoVUVVJQ0tfQU5TV0VSX09ORV9M'
    'RVNTEAM=');

@$core.Deprecated('Use wearStatusCardDescriptor instead')
const WearStatusCard$json = {
  '1': 'WearStatusCard',
  '2': [
    {'1': 'state_label', '3': 3, '4': 1, '5': 9, '10': 'stateLabel'},
    {'1': 'exercise_name', '3': 9, '4': 1, '5': 9, '10': 'exerciseName'},
    {'1': 'set_line', '3': 10, '4': 1, '5': 9, '10': 'setLine'},
    {'1': 'set_text', '3': 11, '4': 1, '5': 9, '10': 'setText'},
    {'1': 'yapping_label', '3': 12, '4': 1, '5': 9, '10': 'yappingLabel'},
    {'1': 'weight_text', '3': 14, '4': 1, '5': 9, '10': 'weightText'},
    {'1': 'unit_text', '3': 15, '4': 1, '5': 9, '10': 'unitText'},
    {'1': 'reps_text', '3': 16, '4': 1, '5': 9, '10': 'repsText'},
    {'1': 'first_time', '3': 18, '4': 1, '5': 8, '10': 'firstTime'},
    {'1': 'first_time_text', '3': 22, '4': 1, '5': 9, '10': 'firstTimeText'},
    {
      '1': 'plates',
      '3': 19,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.WearPlate',
      '10': 'plates'
    },
    {'1': 'plates_text', '3': 20, '4': 1, '5': 9, '10': 'platesText'},
  ],
  '9': [
    {'1': 1, '2': 2},
    {'1': 2, '2': 3},
    {'1': 4, '2': 5},
    {'1': 5, '2': 6},
    {'1': 6, '2': 7},
    {'1': 7, '2': 8},
    {'1': 8, '2': 9},
    {'1': 13, '2': 14},
    {'1': 21, '2': 22},
  ],
  '10': [
    'side_label',
    'header',
    'timer_text',
    'is_complete',
    'display_set',
    'current_group_set',
    'total_group_sets',
    'done_label',
    'bar_text'
  ],
};

/// Descriptor for `WearStatusCard`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List wearStatusCardDescriptor = $convert.base64Decode(
    'Cg5XZWFyU3RhdHVzQ2FyZBIfCgtzdGF0ZV9sYWJlbBgDIAEoCVIKc3RhdGVMYWJlbBIjCg1leG'
    'VyY2lzZV9uYW1lGAkgASgJUgxleGVyY2lzZU5hbWUSGQoIc2V0X2xpbmUYCiABKAlSB3NldExp'
    'bmUSGQoIc2V0X3RleHQYCyABKAlSB3NldFRleHQSIwoNeWFwcGluZ19sYWJlbBgMIAEoCVIMeW'
    'FwcGluZ0xhYmVsEh8KC3dlaWdodF90ZXh0GA4gASgJUgp3ZWlnaHRUZXh0EhsKCXVuaXRfdGV4'
    'dBgPIAEoCVIIdW5pdFRleHQSGwoJcmVwc190ZXh0GBAgASgJUghyZXBzVGV4dBIdCgpmaXJzdF'
    '90aW1lGBIgASgIUglmaXJzdFRpbWUSJgoPZmlyc3RfdGltZV90ZXh0GBYgASgJUg1maXJzdFRp'
    'bWVUZXh0Ei0KBnBsYXRlcxgTIAMoCzIVLndvcmtvdXQudjEuV2VhclBsYXRlUgZwbGF0ZXMSHw'
    'oLcGxhdGVzX3RleHQYFCABKAlSCnBsYXRlc1RleHRKBAgBEAJKBAgCEANKBAgEEAVKBAgFEAZK'
    'BAgGEAdKBAgHEAhKBAgIEAlKBAgNEA5KBAgVEBZSCnNpZGVfbGFiZWxSBmhlYWRlclIKdGltZX'
    'JfdGV4dFILaXNfY29tcGxldGVSC2Rpc3BsYXlfc2V0UhFjdXJyZW50X2dyb3VwX3NldFIQdG90'
    'YWxfZ3JvdXBfc2V0c1IKZG9uZV9sYWJlbFIIYmFyX3RleHQ=');

@$core.Deprecated('Use wearAmbientCopyDescriptor instead')
const WearAmbientCopy$json = {
  '1': 'WearAmbientCopy',
  '2': [
    {'1': 'min_left', '3': 1, '4': 1, '5': 9, '10': 'minLeft'},
    {'1': 'under_a_min', '3': 2, '4': 1, '5': 9, '10': 'underAMin'},
    {'1': 'min_over', '3': 3, '4': 1, '5': 9, '10': 'minOver'},
    {'1': 'rest_until', '3': 4, '4': 1, '5': 9, '10': 'restUntil'},
  ],
};

/// Descriptor for `WearAmbientCopy`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List wearAmbientCopyDescriptor = $convert.base64Decode(
    'Cg9XZWFyQW1iaWVudENvcHkSGQoIbWluX2xlZnQYASABKAlSB21pbkxlZnQSHgoLdW5kZXJfYV'
    '9taW4YAiABKAlSCXVuZGVyQU1pbhIZCghtaW5fb3ZlchgDIAEoCVIHbWluT3ZlchIdCgpyZXN0'
    'X3VudGlsGAQgASgJUglyZXN0VW50aWw=');

@$core.Deprecated('Use wearSetCircleDescriptor instead')
const WearSetCircle$json = {
  '1': 'WearSetCircle',
  '2': [
    {'1': 'set_id', '3': 1, '4': 1, '5': 9, '10': 'setId'},
    {'1': 'text', '3': 2, '4': 1, '5': 9, '10': 'text'},
    {
      '1': 'state',
      '3': 3,
      '4': 1,
      '5': 14,
      '6': '.workout.v1.WearCircleState',
      '10': 'state'
    },
    {'1': 'warmup', '3': 4, '4': 1, '5': 8, '10': 'warmup'},
  ],
};

/// Descriptor for `WearSetCircle`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List wearSetCircleDescriptor = $convert.base64Decode(
    'Cg1XZWFyU2V0Q2lyY2xlEhUKBnNldF9pZBgBIAEoCVIFc2V0SWQSEgoEdGV4dBgCIAEoCVIEdG'
    'V4dBIxCgVzdGF0ZRgDIAEoDjIbLndvcmtvdXQudjEuV2VhckNpcmNsZVN0YXRlUgVzdGF0ZRIW'
    'CgZ3YXJtdXAYBCABKAhSBndhcm11cA==');

@$core.Deprecated('Use wearPlateDescriptor instead')
const WearPlate$json = {
  '1': 'WearPlate',
  '2': [
    {'1': 'label', '3': 1, '4': 1, '5': 9, '10': 'label'},
    {'1': 'color_hex', '3': 2, '4': 1, '5': 9, '10': 'colorHex'},
    {'1': 'size', '3': 3, '4': 1, '5': 2, '10': 'size'},
  ],
};

/// Descriptor for `WearPlate`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List wearPlateDescriptor = $convert.base64Decode(
    'CglXZWFyUGxhdGUSFAoFbGFiZWwYASABKAlSBWxhYmVsEhsKCWNvbG9yX2hleBgCIAEoCVIIY2'
    '9sb3JIZXgSEgoEc2l6ZRgDIAEoAlIEc2l6ZQ==');

@$core.Deprecated('Use wearActionDescriptor instead')
const WearAction$json = {
  '1': 'WearAction',
  '2': [
    {
      '1': 'type',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.workout.v1.WearActionType',
      '10': 'type'
    },
    {'1': 'label', '3': 3, '4': 1, '5': 9, '10': 'label'},
    {'1': 'set_id', '3': 4, '4': 1, '5': 9, '10': 'setId'},
    {'1': 'reps', '3': 5, '4': 1, '5': 5, '10': 'reps'},
    {'1': 'actual_weight', '3': 6, '4': 1, '5': 2, '10': 'actualWeight'},
  ],
  '9': [
    {'1': 2, '2': 3},
    {'1': 7, '2': 8},
  ],
  '10': ['style', 'effort'],
};

/// Descriptor for `WearAction`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List wearActionDescriptor = $convert.base64Decode(
    'CgpXZWFyQWN0aW9uEi4KBHR5cGUYASABKA4yGi53b3Jrb3V0LnYxLldlYXJBY3Rpb25UeXBlUg'
    'R0eXBlEhQKBWxhYmVsGAMgASgJUgVsYWJlbBIVCgZzZXRfaWQYBCABKAlSBXNldElkEhIKBHJl'
    'cHMYBSABKAVSBHJlcHMSIwoNYWN0dWFsX3dlaWdodBgGIAEoAlIMYWN0dWFsV2VpZ2h0SgQIAh'
    'ADSgQIBxAIUgVzdHlsZVIGZWZmb3J0');

@$core.Deprecated('Use wearWorkoutSnapshotDescriptor instead')
const WearWorkoutSnapshot$json = {
  '1': 'WearWorkoutSnapshot',
  '2': [
    {'1': 'wire_version', '3': 29, '4': 1, '5': 5, '10': 'wireVersion'},
    {'1': 'workout_id', '3': 1, '4': 1, '5': 9, '10': 'workoutId'},
    {'1': 'emitted_at_ms', '3': 2, '4': 1, '5': 3, '10': 'emittedAtMs'},
    {
      '1': 'state',
      '3': 3,
      '4': 1,
      '5': 14,
      '6': '.workout.v1.WorkoutState',
      '10': 'state'
    },
    {
      '1': 'workout_started_at_ms',
      '3': 25,
      '4': 1,
      '5': 3,
      '10': 'workoutStartedAtMs'
    },
    {'1': 'rest_until_ms', '3': 26, '4': 1, '5': 3, '10': 'restUntilMs'},
    {
      '1': 'lifting_started_at_ms',
      '3': 27,
      '4': 1,
      '5': 3,
      '10': 'liftingStartedAtMs'
    },
    {
      '1': 'you_card',
      '3': 9,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.WearStatusCard',
      '10': 'youCard'
    },
    {
      '1': 'actions',
      '3': 11,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.WearAction',
      '10': 'actions'
    },
    {
      '1': 'completion_summary',
      '3': 12,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.WearCompletionSummary',
      '10': 'completionSummary'
    },
    {
      '1': 'last_set_ended_at_ms',
      '3': 28,
      '4': 1,
      '5': 3,
      '10': 'lastSetEndedAtMs'
    },
    {
      '1': 'circles',
      '3': 17,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.WearSetCircle',
      '10': 'circles'
    },
    {'1': 'up_next_text', '3': 20, '4': 1, '5': 9, '10': 'upNextText'},
    {'1': 'up_next_emoji', '3': 22, '4': 1, '5': 9, '10': 'upNextEmoji'},
    {
      '1': 'ambient_copy',
      '3': 21,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.WearAmbientCopy',
      '10': 'ambientCopy'
    },
    {
      '1': 'question',
      '3': 23,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.WearQuestion',
      '10': 'question'
    },
    {
      '1': 'lifting_target_seconds',
      '3': 24,
      '4': 1,
      '5': 5,
      '10': 'liftingTargetSeconds'
    },
  ],
  '9': [
    {'1': 4, '2': 5},
    {'1': 6, '2': 7},
    {'1': 15, '2': 16},
    {'1': 16, '2': 17},
    {'1': 5, '2': 6},
    {'1': 7, '2': 8},
    {'1': 8, '2': 9},
    {'1': 10, '2': 11},
    {'1': 13, '2': 14},
    {'1': 14, '2': 15},
    {'1': 18, '2': 19},
    {'1': 19, '2': 20},
  ],
  '10': [
    'workout_start_time',
    'rest_until',
    'lifting_started_at',
    'last_set_ended_at',
    'active_started_at',
    'last_rest_end',
    'elapsed_text',
    'group_card',
    'effort_prompt',
    'next_up_emoji'
  ],
};

/// Descriptor for `WearWorkoutSnapshot`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List wearWorkoutSnapshotDescriptor = $convert.base64Decode(
    'ChNXZWFyV29ya291dFNuYXBzaG90EiEKDHdpcmVfdmVyc2lvbhgdIAEoBVILd2lyZVZlcnNpb2'
    '4SHQoKd29ya291dF9pZBgBIAEoCVIJd29ya291dElkEiIKDWVtaXR0ZWRfYXRfbXMYAiABKANS'
    'C2VtaXR0ZWRBdE1zEi4KBXN0YXRlGAMgASgOMhgud29ya291dC52MS5Xb3Jrb3V0U3RhdGVSBX'
    'N0YXRlEjEKFXdvcmtvdXRfc3RhcnRlZF9hdF9tcxgZIAEoA1ISd29ya291dFN0YXJ0ZWRBdE1z'
    'EiIKDXJlc3RfdW50aWxfbXMYGiABKANSC3Jlc3RVbnRpbE1zEjEKFWxpZnRpbmdfc3RhcnRlZF'
    '9hdF9tcxgbIAEoA1ISbGlmdGluZ1N0YXJ0ZWRBdE1zEjUKCHlvdV9jYXJkGAkgASgLMhoud29y'
    'a291dC52MS5XZWFyU3RhdHVzQ2FyZFIHeW91Q2FyZBIwCgdhY3Rpb25zGAsgAygLMhYud29ya2'
    '91dC52MS5XZWFyQWN0aW9uUgdhY3Rpb25zElAKEmNvbXBsZXRpb25fc3VtbWFyeRgMIAEoCzIh'
    'LndvcmtvdXQudjEuV2VhckNvbXBsZXRpb25TdW1tYXJ5UhFjb21wbGV0aW9uU3VtbWFyeRIuCh'
    'RsYXN0X3NldF9lbmRlZF9hdF9tcxgcIAEoA1IQbGFzdFNldEVuZGVkQXRNcxIzCgdjaXJjbGVz'
    'GBEgAygLMhkud29ya291dC52MS5XZWFyU2V0Q2lyY2xlUgdjaXJjbGVzEiAKDHVwX25leHRfdG'
    'V4dBgUIAEoCVIKdXBOZXh0VGV4dBIiCg11cF9uZXh0X2Vtb2ppGBYgASgJUgt1cE5leHRFbW9q'
    'aRI+CgxhbWJpZW50X2NvcHkYFSABKAsyGy53b3Jrb3V0LnYxLldlYXJBbWJpZW50Q29weVILYW'
    '1iaWVudENvcHkSNAoIcXVlc3Rpb24YFyABKAsyGC53b3Jrb3V0LnYxLldlYXJRdWVzdGlvblII'
    'cXVlc3Rpb24SNAoWbGlmdGluZ190YXJnZXRfc2Vjb25kcxgYIAEoBVIUbGlmdGluZ1RhcmdldF'
    'NlY29uZHNKBAgEEAVKBAgGEAdKBAgPEBBKBAgQEBFKBAgFEAZKBAgHEAhKBAgIEAlKBAgKEAtK'
    'BAgNEA5KBAgOEA9KBAgSEBNKBAgTEBRSEndvcmtvdXRfc3RhcnRfdGltZVIKcmVzdF91bnRpbF'
    'ISbGlmdGluZ19zdGFydGVkX2F0UhFsYXN0X3NldF9lbmRlZF9hdFIRYWN0aXZlX3N0YXJ0ZWRf'
    'YXRSDWxhc3RfcmVzdF9lbmRSDGVsYXBzZWRfdGV4dFIKZ3JvdXBfY2FyZFINZWZmb3J0X3Byb2'
    '1wdFINbmV4dF91cF9lbW9qaQ==');

@$core.Deprecated('Use wearQuestionDescriptor instead')
const WearQuestion$json = {
  '1': 'WearQuestion',
  '2': [
    {'1': 'set_id', '3': 1, '4': 1, '5': 9, '10': 'setId'},
    {'1': 'title', '3': 2, '4': 1, '5': 9, '10': 'title'},
    {
      '1': 'answers',
      '3': 3,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.WearAnswer',
      '10': 'answers'
    },
    {'1': 'skip_label', '3': 4, '4': 1, '5': 9, '10': 'skipLabel'},
  ],
};

/// Descriptor for `WearQuestion`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List wearQuestionDescriptor = $convert.base64Decode(
    'CgxXZWFyUXVlc3Rpb24SFQoGc2V0X2lkGAEgASgJUgVzZXRJZBIUCgV0aXRsZRgCIAEoCVIFdG'
    'l0bGUSMAoHYW5zd2VycxgDIAMoCzIWLndvcmtvdXQudjEuV2VhckFuc3dlclIHYW5zd2VycxId'
    'Cgpza2lwX2xhYmVsGAQgASgJUglza2lwTGFiZWw=');

@$core.Deprecated('Use wearAnswerDescriptor instead')
const WearAnswer$json = {
  '1': 'WearAnswer',
  '2': [
    {
      '1': 'answer',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.workout.v1.QuickAnswer',
      '10': 'answer'
    },
    {'1': 'label', '3': 2, '4': 1, '5': 9, '10': 'label'},
  ],
};

/// Descriptor for `WearAnswer`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List wearAnswerDescriptor = $convert.base64Decode(
    'CgpXZWFyQW5zd2VyEi8KBmFuc3dlchgBIAEoDjIXLndvcmtvdXQudjEuUXVpY2tBbnN3ZXJSBm'
    'Fuc3dlchIUCgVsYWJlbBgCIAEoCVIFbGFiZWw=');

@$core.Deprecated('Use wearCompletionSummaryDescriptor instead')
const WearCompletionSummary$json = {
  '1': 'WearCompletionSummary',
  '2': [
    {'1': 'duration_text', '3': 1, '4': 1, '5': 9, '10': 'durationText'},
    {
      '1': 'completed_working_sets',
      '3': 2,
      '4': 1,
      '5': 5,
      '10': 'completedWorkingSets'
    },
    {'1': 'volume_text', '3': 4, '4': 1, '5': 9, '10': 'volumeText'},
  ],
  '9': [
    {'1': 3, '2': 4},
  ],
  '10': ['total_volume_lb'],
};

/// Descriptor for `WearCompletionSummary`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List wearCompletionSummaryDescriptor = $convert.base64Decode(
    'ChVXZWFyQ29tcGxldGlvblN1bW1hcnkSIwoNZHVyYXRpb25fdGV4dBgBIAEoCVIMZHVyYXRpb2'
    '5UZXh0EjQKFmNvbXBsZXRlZF93b3JraW5nX3NldHMYAiABKAVSFGNvbXBsZXRlZFdvcmtpbmdT'
    'ZXRzEh8KC3ZvbHVtZV90ZXh0GAQgASgJUgp2b2x1bWVUZXh0SgQIAxAEUg90b3RhbF92b2x1bW'
    'VfbGI=');

@$core.Deprecated('Use completeSetIntentDescriptor instead')
const CompleteSetIntent$json = {
  '1': 'CompleteSetIntent',
  '2': [
    {'1': 'workout_id', '3': 1, '4': 1, '5': 9, '10': 'workoutId'},
    {'1': 'set_id', '3': 2, '4': 1, '5': 9, '10': 'setId'},
    {'1': 'reps', '3': 3, '4': 1, '5': 5, '10': 'reps'},
    {'1': 'actual_weight', '3': 4, '4': 1, '5': 2, '10': 'actualWeight'},
    {'1': 'completed_at_ms', '3': 7, '4': 1, '5': 3, '10': 'completedAtMs'},
  ],
  '9': [
    {'1': 5, '2': 6},
    {'1': 6, '2': 7},
  ],
  '10': ['completed_at', 'effort'],
};

/// Descriptor for `CompleteSetIntent`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List completeSetIntentDescriptor = $convert.base64Decode(
    'ChFDb21wbGV0ZVNldEludGVudBIdCgp3b3Jrb3V0X2lkGAEgASgJUgl3b3Jrb3V0SWQSFQoGc2'
    'V0X2lkGAIgASgJUgVzZXRJZBISCgRyZXBzGAMgASgFUgRyZXBzEiMKDWFjdHVhbF93ZWlnaHQY'
    'BCABKAJSDGFjdHVhbFdlaWdodBImCg9jb21wbGV0ZWRfYXRfbXMYByABKANSDWNvbXBsZXRlZE'
    'F0TXNKBAgFEAZKBAgGEAdSDGNvbXBsZXRlZF9hdFIGZWZmb3J0');

@$core.Deprecated('Use startSetIntentDescriptor instead')
const StartSetIntent$json = {
  '1': 'StartSetIntent',
  '2': [
    {'1': 'workout_id', '3': 1, '4': 1, '5': 9, '10': 'workoutId'},
    {'1': 'set_id', '3': 2, '4': 1, '5': 9, '10': 'setId'},
    {'1': 'started_at_ms', '3': 4, '4': 1, '5': 3, '10': 'startedAtMs'},
  ],
  '9': [
    {'1': 3, '2': 4},
  ],
  '10': ['started_at'],
};

/// Descriptor for `StartSetIntent`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List startSetIntentDescriptor = $convert.base64Decode(
    'Cg5TdGFydFNldEludGVudBIdCgp3b3Jrb3V0X2lkGAEgASgJUgl3b3Jrb3V0SWQSFQoGc2V0X2'
    'lkGAIgASgJUgVzZXRJZBIiCg1zdGFydGVkX2F0X21zGAQgASgDUgtzdGFydGVkQXRNc0oECAMQ'
    'BFIKc3RhcnRlZF9hdA==');

@$core.Deprecated('Use tapSetIntentDescriptor instead')
const TapSetIntent$json = {
  '1': 'TapSetIntent',
  '2': [
    {'1': 'workout_id', '3': 1, '4': 1, '5': 9, '10': 'workoutId'},
    {'1': 'set_id', '3': 2, '4': 1, '5': 9, '10': 'setId'},
    {'1': 'at_ms', '3': 3, '4': 1, '5': 3, '10': 'atMs'},
  ],
};

/// Descriptor for `TapSetIntent`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List tapSetIntentDescriptor = $convert.base64Decode(
    'CgxUYXBTZXRJbnRlbnQSHQoKd29ya291dF9pZBgBIAEoCVIJd29ya291dElkEhUKBnNldF9pZB'
    'gCIAEoCVIFc2V0SWQSEwoFYXRfbXMYAyABKANSBGF0TXM=');

@$core.Deprecated('Use endWorkoutIntentDescriptor instead')
const EndWorkoutIntent$json = {
  '1': 'EndWorkoutIntent',
  '2': [
    {'1': 'workout_id', '3': 1, '4': 1, '5': 9, '10': 'workoutId'},
    {'1': 'ended_at_ms', '3': 2, '4': 1, '5': 3, '10': 'endedAtMs'},
  ],
};

/// Descriptor for `EndWorkoutIntent`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List endWorkoutIntentDescriptor = $convert.base64Decode(
    'ChBFbmRXb3Jrb3V0SW50ZW50Eh0KCndvcmtvdXRfaWQYASABKAlSCXdvcmtvdXRJZBIeCgtlbm'
    'RlZF9hdF9tcxgCIAEoA1IJZW5kZWRBdE1z');

@$core.Deprecated('Use answerQuestionIntentDescriptor instead')
const AnswerQuestionIntent$json = {
  '1': 'AnswerQuestionIntent',
  '2': [
    {'1': 'workout_id', '3': 1, '4': 1, '5': 9, '10': 'workoutId'},
    {'1': 'set_id', '3': 2, '4': 1, '5': 9, '10': 'setId'},
    {
      '1': 'answer',
      '3': 3,
      '4': 1,
      '5': 14,
      '6': '.workout.v1.QuickAnswer',
      '10': 'answer'
    },
  ],
};

/// Descriptor for `AnswerQuestionIntent`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List answerQuestionIntentDescriptor = $convert.base64Decode(
    'ChRBbnN3ZXJRdWVzdGlvbkludGVudBIdCgp3b3Jrb3V0X2lkGAEgASgJUgl3b3Jrb3V0SWQSFQ'
    'oGc2V0X2lkGAIgASgJUgVzZXRJZBIvCgZhbnN3ZXIYAyABKA4yFy53b3Jrb3V0LnYxLlF1aWNr'
    'QW5zd2VyUgZhbnN3ZXI=');

@$core.Deprecated('Use wearIntentDescriptor instead')
const WearIntent$json = {
  '1': 'WearIntent',
  '2': [
    {'1': 'intent_id', '3': 1, '4': 1, '5': 9, '10': 'intentId'},
    {
      '1': 'complete_set',
      '3': 11,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.CompleteSetIntent',
      '9': 0,
      '10': 'completeSet'
    },
    {
      '1': 'end_workout',
      '3': 13,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.EndWorkoutIntent',
      '9': 0,
      '10': 'endWorkout'
    },
    {
      '1': 'start_set',
      '3': 17,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.StartSetIntent',
      '9': 0,
      '10': 'startSet'
    },
    {
      '1': 'tap_set',
      '3': 19,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.TapSetIntent',
      '9': 0,
      '10': 'tapSet'
    },
    {
      '1': 'answer_question',
      '3': 20,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.AnswerQuestionIntent',
      '9': 0,
      '10': 'answerQuestion'
    },
  ],
  '8': [
    {'1': 'intent'},
  ],
  '9': [
    {'1': 2, '2': 3},
    {'1': 10, '2': 11},
    {'1': 12, '2': 13},
    {'1': 14, '2': 15},
    {'1': 15, '2': 16},
    {'1': 16, '2': 17},
    {'1': 18, '2': 19},
  ],
  '10': [
    'sent_at',
    'fewer_reps',
    'skip_rest',
    'rate_exercise',
    'skip_warmup',
    'edit_completed_set'
  ],
};

/// Descriptor for `WearIntent`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List wearIntentDescriptor = $convert.base64Decode(
    'CgpXZWFySW50ZW50EhsKCWludGVudF9pZBgBIAEoCVIIaW50ZW50SWQSQgoMY29tcGxldGVfc2'
    'V0GAsgASgLMh0ud29ya291dC52MS5Db21wbGV0ZVNldEludGVudEgAUgtjb21wbGV0ZVNldBI/'
    'CgtlbmRfd29ya291dBgNIAEoCzIcLndvcmtvdXQudjEuRW5kV29ya291dEludGVudEgAUgplbm'
    'RXb3Jrb3V0EjkKCXN0YXJ0X3NldBgRIAEoCzIaLndvcmtvdXQudjEuU3RhcnRTZXRJbnRlbnRI'
    'AFIIc3RhcnRTZXQSMwoHdGFwX3NldBgTIAEoCzIYLndvcmtvdXQudjEuVGFwU2V0SW50ZW50SA'
    'BSBnRhcFNldBJLCg9hbnN3ZXJfcXVlc3Rpb24YFCABKAsyIC53b3Jrb3V0LnYxLkFuc3dlclF1'
    'ZXN0aW9uSW50ZW50SABSDmFuc3dlclF1ZXN0aW9uQggKBmludGVudEoECAIQA0oECAoQC0oECA'
    'wQDUoECA4QD0oECA8QEEoECBAQEUoECBIQE1IHc2VudF9hdFIKZmV3ZXJfcmVwc1IJc2tpcF9y'
    'ZXN0Ug1yYXRlX2V4ZXJjaXNlUgtza2lwX3dhcm11cFISZWRpdF9jb21wbGV0ZWRfc2V0');

@$core.Deprecated('Use wearSensorBatchDescriptor instead')
const WearSensorBatch$json = {
  '1': 'WearSensorBatch',
  '2': [
    {'1': 'batch_id', '3': 1, '4': 1, '5': 9, '10': 'batchId'},
    {'1': 'workout_id', '3': 2, '4': 1, '5': 9, '10': 'workoutId'},
    {
      '1': 'heart_rate',
      '3': 3,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.WorkoutHeartRatePoint',
      '10': 'heartRate'
    },
  ],
  '9': [
    {'1': 4, '2': 5},
  ],
  '10': ['heart_rate_samples'],
};

/// Descriptor for `WearSensorBatch`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List wearSensorBatchDescriptor = $convert.base64Decode(
    'Cg9XZWFyU2Vuc29yQmF0Y2gSGQoIYmF0Y2hfaWQYASABKAlSB2JhdGNoSWQSHQoKd29ya291dF'
    '9pZBgCIAEoCVIJd29ya291dElkEkAKCmhlYXJ0X3JhdGUYAyADKAsyIS53b3Jrb3V0LnYxLldv'
    'cmtvdXRIZWFydFJhdGVQb2ludFIJaGVhcnRSYXRlSgQIBBAFUhJoZWFydF9yYXRlX3NhbXBsZX'
    'M=');

@$core.Deprecated('Use wearSensorBatchAckDescriptor instead')
const WearSensorBatchAck$json = {
  '1': 'WearSensorBatchAck',
  '2': [
    {'1': 'batch_id', '3': 1, '4': 1, '5': 9, '10': 'batchId'},
    {'1': 'workout_id', '3': 2, '4': 1, '5': 9, '10': 'workoutId'},
  ],
  '9': [
    {'1': 3, '2': 4},
  ],
  '10': ['received_at'],
};

/// Descriptor for `WearSensorBatchAck`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List wearSensorBatchAckDescriptor = $convert.base64Decode(
    'ChJXZWFyU2Vuc29yQmF0Y2hBY2sSGQoIYmF0Y2hfaWQYASABKAlSB2JhdGNoSWQSHQoKd29ya2'
    '91dF9pZBgCIAEoCVIJd29ya291dElkSgQIAxAEUgtyZWNlaXZlZF9hdA==');
