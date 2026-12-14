// This is a generated file - do not edit.
//
// Generated from workout/v1/account.proto.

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

@$core.Deprecated('Use importHistoryDescriptor instead')
const ImportHistory$json = {
  '1': 'ImportHistory',
  '2': [
    {
      '1': 'workouts',
      '3': 1,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.ImportedWorkout',
      '10': 'workouts'
    },
    {
      '1': 'starting_weights',
      '3': 3,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.ExerciseWeight',
      '10': 'startingWeights'
    },
  ],
};

/// Descriptor for `ImportHistory`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List importHistoryDescriptor = $convert.base64Decode(
    'Cg1JbXBvcnRIaXN0b3J5EjcKCHdvcmtvdXRzGAEgAygLMhsud29ya291dC52MS5JbXBvcnRlZF'
    'dvcmtvdXRSCHdvcmtvdXRzEkUKEHN0YXJ0aW5nX3dlaWdodHMYAyADKAsyGi53b3Jrb3V0LnYx'
    'LkV4ZXJjaXNlV2VpZ2h0Ug9zdGFydGluZ1dlaWdodHM=');

@$core.Deprecated('Use importHistoryResponseDescriptor instead')
const ImportHistoryResponse$json = {
  '1': 'ImportHistoryResponse',
};

/// Descriptor for `ImportHistoryResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List importHistoryResponseDescriptor =
    $convert.base64Decode('ChVJbXBvcnRIaXN0b3J5UmVzcG9uc2U=');

@$core.Deprecated('Use previewImportRequestDescriptor instead')
const PreviewImportRequest$json = {
  '1': 'PreviewImportRequest',
  '2': [
    {'1': 'csv', '3': 1, '4': 1, '5': 9, '10': 'csv'},
    {
      '1': 'unit',
      '3': 2,
      '4': 1,
      '5': 14,
      '6': '.workout.v1.WeightUnit',
      '10': 'unit'
    },
    {
      '1': 'utc_offset_seconds',
      '3': 3,
      '4': 1,
      '5': 5,
      '10': 'utcOffsetSeconds'
    },
    {'1': 'unit_chosen', '3': 4, '4': 1, '5': 8, '10': 'unitChosen'},
  ],
};

/// Descriptor for `PreviewImportRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List previewImportRequestDescriptor = $convert.base64Decode(
    'ChRQcmV2aWV3SW1wb3J0UmVxdWVzdBIQCgNjc3YYASABKAlSA2NzdhIqCgR1bml0GAIgASgOMh'
    'Yud29ya291dC52MS5XZWlnaHRVbml0UgR1bml0EiwKEnV0Y19vZmZzZXRfc2Vjb25kcxgDIAEo'
    'BVIQdXRjT2Zmc2V0U2Vjb25kcxIfCgt1bml0X2Nob3NlbhgEIAEoCFIKdW5pdENob3Nlbg==');

@$core.Deprecated('Use previewImportResponseDescriptor instead')
const PreviewImportResponse$json = {
  '1': 'PreviewImportResponse',
  '2': [
    {'1': 'source', '3': 1, '4': 1, '5': 9, '10': 'source'},
    {'1': 'workouts', '3': 2, '4': 1, '5': 5, '10': 'workouts'},
    {'1': 'sets', '3': 3, '4': 1, '5': 5, '10': 'sets'},
    {'1': 'first_at_ms', '3': 4, '4': 1, '5': 3, '10': 'firstAtMs'},
    {'1': 'last_at_ms', '3': 5, '4': 1, '5': 3, '10': 'lastAtMs'},
    {'1': 'already_here', '3': 6, '4': 1, '5': 5, '10': 'alreadyHere'},
    {
      '1': 'exercises',
      '3': 7,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.ImportedExercise',
      '10': 'exercises'
    },
    {'1': 'problems', '3': 8, '4': 3, '5': 9, '10': 'problems'},
    {'1': 'unit_given', '3': 9, '4': 1, '5': 8, '10': 'unitGiven'},
    {
      '1': 'heaviest_exercise',
      '3': 10,
      '4': 1,
      '5': 9,
      '10': 'heaviestExercise'
    },
    {'1': 'heaviest_weight', '3': 11, '4': 1, '5': 2, '10': 'heaviestWeight'},
    {'1': 'heaviest_reps', '3': 12, '4': 1, '5': 5, '10': 'heaviestReps'},
    {
      '1': 'unit',
      '3': 13,
      '4': 1,
      '5': 14,
      '6': '.workout.v1.WeightUnit',
      '10': 'unit'
    },
  ],
};

/// Descriptor for `PreviewImportResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List previewImportResponseDescriptor = $convert.base64Decode(
    'ChVQcmV2aWV3SW1wb3J0UmVzcG9uc2USFgoGc291cmNlGAEgASgJUgZzb3VyY2USGgoId29ya2'
    '91dHMYAiABKAVSCHdvcmtvdXRzEhIKBHNldHMYAyABKAVSBHNldHMSHgoLZmlyc3RfYXRfbXMY'
    'BCABKANSCWZpcnN0QXRNcxIcCgpsYXN0X2F0X21zGAUgASgDUghsYXN0QXRNcxIhCgxhbHJlYW'
    'R5X2hlcmUYBiABKAVSC2FscmVhZHlIZXJlEjoKCWV4ZXJjaXNlcxgHIAMoCzIcLndvcmtvdXQu'
    'djEuSW1wb3J0ZWRFeGVyY2lzZVIJZXhlcmNpc2VzEhoKCHByb2JsZW1zGAggAygJUghwcm9ibG'
    'VtcxIdCgp1bml0X2dpdmVuGAkgASgIUgl1bml0R2l2ZW4SKwoRaGVhdmllc3RfZXhlcmNpc2UY'
    'CiABKAlSEGhlYXZpZXN0RXhlcmNpc2USJwoPaGVhdmllc3Rfd2VpZ2h0GAsgASgCUg5oZWF2aW'
    'VzdFdlaWdodBIjCg1oZWF2aWVzdF9yZXBzGAwgASgFUgxoZWF2aWVzdFJlcHMSKgoEdW5pdBgN'
    'IAEoDjIWLndvcmtvdXQudjEuV2VpZ2h0VW5pdFIEdW5pdA==');

@$core.Deprecated('Use importedExerciseDescriptor instead')
const ImportedExercise$json = {
  '1': 'ImportedExercise',
  '2': [
    {'1': 'name', '3': 1, '4': 1, '5': 9, '10': 'name'},
    {'1': 'sessions', '3': 2, '4': 1, '5': 5, '10': 'sessions'},
    {'1': 'sets', '3': 3, '4': 1, '5': 5, '10': 'sets'},
    {'1': 'exercise', '3': 4, '4': 1, '5': 9, '10': 'exercise'},
    {
      '1': 'draft',
      '3': 5,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.ExerciseDraft',
      '10': 'draft'
    },
  ],
};

/// Descriptor for `ImportedExercise`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List importedExerciseDescriptor = $convert.base64Decode(
    'ChBJbXBvcnRlZEV4ZXJjaXNlEhIKBG5hbWUYASABKAlSBG5hbWUSGgoIc2Vzc2lvbnMYAiABKA'
    'VSCHNlc3Npb25zEhIKBHNldHMYAyABKAVSBHNldHMSGgoIZXhlcmNpc2UYBCABKAlSCGV4ZXJj'
    'aXNlEi8KBWRyYWZ0GAUgASgLMhkud29ya291dC52MS5FeGVyY2lzZURyYWZ0UgVkcmFmdA==');

@$core.Deprecated('Use exerciseDraftDescriptor instead')
const ExerciseDraft$json = {
  '1': 'ExerciseDraft',
  '2': [
    {'1': 'key', '3': 1, '4': 1, '5': 9, '10': 'key'},
    {'1': 'name', '3': 2, '4': 1, '5': 9, '10': 'name'},
    {'1': 'short_name', '3': 3, '4': 1, '5': 9, '10': 'shortName'},
    {
      '1': 'equipment',
      '3': 4,
      '4': 1,
      '5': 14,
      '6': '.workout.v1.EquipmentKind',
      '10': 'equipment'
    },
    {
      '1': 'measure',
      '3': 5,
      '4': 1,
      '5': 14,
      '6': '.workout.v1.Measure',
      '10': 'measure'
    },
    {
      '1': 'weights',
      '3': 7,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.MuscleWeight',
      '10': 'weights'
    },
    {'1': 'per_side', '3': 8, '4': 1, '5': 8, '10': 'perSide'},
    {'1': 'description', '3': 9, '4': 1, '5': 9, '10': 'description'},
    {'1': 'like', '3': 10, '4': 1, '5': 9, '10': 'like'},
  ],
  '9': [
    {'1': 6, '2': 7},
  ],
  '10': ['class_name'],
};

/// Descriptor for `ExerciseDraft`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List exerciseDraftDescriptor = $convert.base64Decode(
    'Cg1FeGVyY2lzZURyYWZ0EhAKA2tleRgBIAEoCVIDa2V5EhIKBG5hbWUYAiABKAlSBG5hbWUSHQ'
    'oKc2hvcnRfbmFtZRgDIAEoCVIJc2hvcnROYW1lEjcKCWVxdWlwbWVudBgEIAEoDjIZLndvcmtv'
    'dXQudjEuRXF1aXBtZW50S2luZFIJZXF1aXBtZW50Ei0KB21lYXN1cmUYBSABKA4yEy53b3Jrb3'
    'V0LnYxLk1lYXN1cmVSB21lYXN1cmUSMgoHd2VpZ2h0cxgHIAMoCzIYLndvcmtvdXQudjEuTXVz'
    'Y2xlV2VpZ2h0Ugd3ZWlnaHRzEhkKCHBlcl9zaWRlGAggASgIUgdwZXJTaWRlEiAKC2Rlc2NyaX'
    'B0aW9uGAkgASgJUgtkZXNjcmlwdGlvbhISCgRsaWtlGAogASgJUgRsaWtlSgQIBhAHUgpjbGFz'
    'c19uYW1l');

@$core.Deprecated('Use importFileRequestDescriptor instead')
const ImportFileRequest$json = {
  '1': 'ImportFileRequest',
  '2': [
    {'1': 'csv', '3': 1, '4': 1, '5': 9, '10': 'csv'},
    {
      '1': 'unit',
      '3': 2,
      '4': 1,
      '5': 14,
      '6': '.workout.v1.WeightUnit',
      '10': 'unit'
    },
    {
      '1': 'utc_offset_seconds',
      '3': 3,
      '4': 1,
      '5': 5,
      '10': 'utcOffsetSeconds'
    },
    {
      '1': 'exercises',
      '3': 4,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.ImportFileRequest.ExercisesEntry',
      '10': 'exercises'
    },
    {
      '1': 'new_exercises',
      '3': 5,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.ExerciseDraft',
      '10': 'newExercises'
    },
    {'1': 'unit_chosen', '3': 6, '4': 1, '5': 8, '10': 'unitChosen'},
  ],
  '3': [ImportFileRequest_ExercisesEntry$json],
};

@$core.Deprecated('Use importFileRequestDescriptor instead')
const ImportFileRequest_ExercisesEntry$json = {
  '1': 'ExercisesEntry',
  '2': [
    {'1': 'key', '3': 1, '4': 1, '5': 9, '10': 'key'},
    {'1': 'value', '3': 2, '4': 1, '5': 9, '10': 'value'},
  ],
  '7': {'7': true},
};

/// Descriptor for `ImportFileRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List importFileRequestDescriptor = $convert.base64Decode(
    'ChFJbXBvcnRGaWxlUmVxdWVzdBIQCgNjc3YYASABKAlSA2NzdhIqCgR1bml0GAIgASgOMhYud2'
    '9ya291dC52MS5XZWlnaHRVbml0UgR1bml0EiwKEnV0Y19vZmZzZXRfc2Vjb25kcxgDIAEoBVIQ'
    'dXRjT2Zmc2V0U2Vjb25kcxJKCglleGVyY2lzZXMYBCADKAsyLC53b3Jrb3V0LnYxLkltcG9ydE'
    'ZpbGVSZXF1ZXN0LkV4ZXJjaXNlc0VudHJ5UglleGVyY2lzZXMSPgoNbmV3X2V4ZXJjaXNlcxgF'
    'IAMoCzIZLndvcmtvdXQudjEuRXhlcmNpc2VEcmFmdFIMbmV3RXhlcmNpc2VzEh8KC3VuaXRfY2'
    'hvc2VuGAYgASgIUgp1bml0Q2hvc2VuGjwKDkV4ZXJjaXNlc0VudHJ5EhAKA2tleRgBIAEoCVID'
    'a2V5EhQKBXZhbHVlGAIgASgJUgV2YWx1ZToCOAE=');

@$core.Deprecated('Use importFileResponseDescriptor instead')
const ImportFileResponse$json = {
  '1': 'ImportFileResponse',
  '2': [
    {'1': 'workouts', '3': 1, '4': 1, '5': 5, '10': 'workouts'},
    {'1': 'sets', '3': 2, '4': 1, '5': 5, '10': 'sets'},
    {'1': 'already_here', '3': 3, '4': 1, '5': 5, '10': 'alreadyHere'},
  ],
};

/// Descriptor for `ImportFileResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List importFileResponseDescriptor = $convert.base64Decode(
    'ChJJbXBvcnRGaWxlUmVzcG9uc2USGgoId29ya291dHMYASABKAVSCHdvcmtvdXRzEhIKBHNldH'
    'MYAiABKAVSBHNldHMSIQoMYWxyZWFkeV9oZXJlGAMgASgFUgthbHJlYWR5SGVyZQ==');

@$core.Deprecated('Use sortExerciseRequestDescriptor instead')
const SortExerciseRequest$json = {
  '1': 'SortExerciseRequest',
  '2': [
    {'1': 'exercise', '3': 1, '4': 1, '5': 9, '10': 'exercise'},
    {'1': 'into', '3': 2, '4': 1, '5': 9, '10': 'into'},
  ],
};

/// Descriptor for `SortExerciseRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List sortExerciseRequestDescriptor = $convert.base64Decode(
    'ChNTb3J0RXhlcmNpc2VSZXF1ZXN0EhoKCGV4ZXJjaXNlGAEgASgJUghleGVyY2lzZRISCgRpbn'
    'RvGAIgASgJUgRpbnRv');

@$core.Deprecated('Use sortExerciseResponseDescriptor instead')
const SortExerciseResponse$json = {
  '1': 'SortExerciseResponse',
  '2': [
    {'1': 'workouts', '3': 1, '4': 1, '5': 5, '10': 'workouts'},
  ],
};

/// Descriptor for `SortExerciseResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List sortExerciseResponseDescriptor =
    $convert.base64Decode(
        'ChRTb3J0RXhlcmNpc2VSZXNwb25zZRIaCgh3b3Jrb3V0cxgBIAEoBVIId29ya291dHM=');

@$core.Deprecated('Use importedWorkoutDescriptor instead')
const ImportedWorkout$json = {
  '1': 'ImportedWorkout',
  '2': [
    {
      '1': 'workout',
      '3': 1,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.Workout',
      '10': 'workout'
    },
    {
      '1': 'proposed_sets',
      '3': 2,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.ProposedSet',
      '10': 'proposedSets'
    },
    {
      '1': 'completed_sets',
      '3': 3,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.CompletedSet',
      '10': 'completedSets'
    },
    {
      '1': 'heart_rate',
      '3': 4,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.WorkoutHeartRatePoint',
      '10': 'heartRate'
    },
    {
      '1': 'exercise_logs',
      '3': 5,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.ExerciseLog',
      '10': 'exerciseLogs'
    },
  ],
};

/// Descriptor for `ImportedWorkout`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List importedWorkoutDescriptor = $convert.base64Decode(
    'Cg9JbXBvcnRlZFdvcmtvdXQSLQoHd29ya291dBgBIAEoCzITLndvcmtvdXQudjEuV29ya291dF'
    'IHd29ya291dBI8Cg1wcm9wb3NlZF9zZXRzGAIgAygLMhcud29ya291dC52MS5Qcm9wb3NlZFNl'
    'dFIMcHJvcG9zZWRTZXRzEj8KDmNvbXBsZXRlZF9zZXRzGAMgAygLMhgud29ya291dC52MS5Db2'
    '1wbGV0ZWRTZXRSDWNvbXBsZXRlZFNldHMSQAoKaGVhcnRfcmF0ZRgEIAMoCzIhLndvcmtvdXQu'
    'djEuV29ya291dEhlYXJ0UmF0ZVBvaW50UgloZWFydFJhdGUSPAoNZXhlcmNpc2VfbG9ncxgFIA'
    'MoCzIXLndvcmtvdXQudjEuRXhlcmNpc2VMb2dSDGV4ZXJjaXNlTG9ncw==');

@$core.Deprecated('Use syncRequestDescriptor instead')
const SyncRequest$json = {
  '1': 'SyncRequest',
  '2': [
    {
      '1': 'open',
      '3': 5,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.SyncOpen',
      '9': 0,
      '10': 'open'
    },
    {'1': 'events', '3': 4, '4': 1, '5': 12, '9': 0, '10': 'events'},
    {
      '1': 'heartbeat',
      '3': 2,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.Heartbeat',
      '9': 0,
      '10': 'heartbeat'
    },
  ],
  '8': [
    {'1': 'kind'},
  ],
};

/// Descriptor for `SyncRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List syncRequestDescriptor = $convert.base64Decode(
    'CgtTeW5jUmVxdWVzdBIqCgRvcGVuGAUgASgLMhQud29ya291dC52MS5TeW5jT3BlbkgAUgRvcG'
    'VuEhgKBmV2ZW50cxgEIAEoDEgAUgZldmVudHMSNQoJaGVhcnRiZWF0GAIgASgLMhUud29ya291'
    'dC52MS5IZWFydGJlYXRIAFIJaGVhcnRiZWF0QgYKBGtpbmQ=');

@$core.Deprecated('Use heartbeatDescriptor instead')
const Heartbeat$json = {
  '1': 'Heartbeat',
};

/// Descriptor for `Heartbeat`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List heartbeatDescriptor =
    $convert.base64Decode('CglIZWFydGJlYXQ=');

@$core.Deprecated('Use syncOpenDescriptor instead')
const SyncOpen$json = {
  '1': 'SyncOpen',
  '2': [
    {'1': 'after_seq', '3': 1, '4': 1, '5': 3, '10': 'afterSeq'},
    {'1': 'fold', '3': 2, '4': 1, '5': 9, '10': 'fold'},
    {'1': 'pending_ids', '3': 3, '4': 3, '5': 9, '10': 'pendingIds'},
    {'1': 'last_id', '3': 4, '4': 1, '5': 9, '10': 'lastId'},
  ],
};

/// Descriptor for `SyncOpen`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List syncOpenDescriptor = $convert.base64Decode(
    'CghTeW5jT3BlbhIbCglhZnRlcl9zZXEYASABKANSCGFmdGVyU2VxEhIKBGZvbGQYAiABKAlSBG'
    'ZvbGQSHwoLcGVuZGluZ19pZHMYAyADKAlSCnBlbmRpbmdJZHMSFwoHbGFzdF9pZBgEIAEoCVIG'
    'bGFzdElk');

@$core.Deprecated('Use syncResponseDescriptor instead')
const SyncResponse$json = {
  '1': 'SyncResponse',
  '2': [
    {
      '1': 'events',
      '3': 5,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.Events',
      '9': 0,
      '10': 'events'
    },
    {'1': 'head', '3': 1, '4': 1, '5': 3, '9': 0, '10': 'head'},
    {
      '1': 'session',
      '3': 6,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.Session',
      '9': 0,
      '10': 'session'
    },
    {
      '1': 'partner_events',
      '3': 7,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.PartnerEvents',
      '9': 0,
      '10': 'partnerEvents'
    },
    {
      '1': 'join_requests',
      '3': 3,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.GetJoinRequestsResponse',
      '9': 0,
      '10': 'joinRequests'
    },
    {
      '1': 'account',
      '3': 8,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.AccountState',
      '9': 0,
      '10': 'account'
    },
  ],
  '8': [
    {'1': 'kind'},
  ],
};

/// Descriptor for `SyncResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List syncResponseDescriptor = $convert.base64Decode(
    'CgxTeW5jUmVzcG9uc2USLAoGZXZlbnRzGAUgASgLMhIud29ya291dC52MS5FdmVudHNIAFIGZX'
    'ZlbnRzEhQKBGhlYWQYASABKANIAFIEaGVhZBIvCgdzZXNzaW9uGAYgASgLMhMud29ya291dC52'
    'MS5TZXNzaW9uSABSB3Nlc3Npb24SQgoOcGFydG5lcl9ldmVudHMYByABKAsyGS53b3Jrb3V0Ln'
    'YxLlBhcnRuZXJFdmVudHNIAFINcGFydG5lckV2ZW50cxJKCg1qb2luX3JlcXVlc3RzGAMgASgL'
    'MiMud29ya291dC52MS5HZXRKb2luUmVxdWVzdHNSZXNwb25zZUgAUgxqb2luUmVxdWVzdHMSNA'
    'oHYWNjb3VudBgIIAEoCzIYLndvcmtvdXQudjEuQWNjb3VudFN0YXRlSABSB2FjY291bnRCBgoE'
    'a2luZA==');

@$core.Deprecated('Use partnerEventsDescriptor instead')
const PartnerEvents$json = {
  '1': 'PartnerEvents',
  '2': [
    {'1': 'user_id', '3': 1, '4': 1, '5': 9, '10': 'userId'},
    {'1': 'packed', '3': 2, '4': 1, '5': 12, '10': 'packed'},
    {'1': 'whole', '3': 3, '4': 1, '5': 8, '10': 'whole'},
  ],
};

/// Descriptor for `PartnerEvents`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List partnerEventsDescriptor = $convert.base64Decode(
    'Cg1QYXJ0bmVyRXZlbnRzEhcKB3VzZXJfaWQYASABKAlSBnVzZXJJZBIWCgZwYWNrZWQYAiABKA'
    'xSBnBhY2tlZBIUCgV3aG9sZRgDIAEoCFIFd2hvbGU=');

@$core.Deprecated('Use accountStateDescriptor instead')
const AccountState$json = {
  '1': 'AccountState',
  '2': [
    {'1': 'snapshot', '3': 1, '4': 1, '5': 12, '10': 'snapshot'},
    {'1': 'seq', '3': 2, '4': 1, '5': 3, '10': 'seq'},
    {'1': 'placed_ids', '3': 3, '4': 3, '5': 9, '10': 'placedIds'},
    {'1': 'last_id', '3': 4, '4': 1, '5': 9, '10': 'lastId'},
  ],
};

/// Descriptor for `AccountState`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List accountStateDescriptor = $convert.base64Decode(
    'CgxBY2NvdW50U3RhdGUSGgoIc25hcHNob3QYASABKAxSCHNuYXBzaG90EhAKA3NlcRgCIAEoA1'
    'IDc2VxEh0KCnBsYWNlZF9pZHMYAyADKAlSCXBsYWNlZElkcxIXCgdsYXN0X2lkGAQgASgJUgZs'
    'YXN0SWQ=');

@$core.Deprecated('Use eventsDescriptor instead')
const Events$json = {
  '1': 'Events',
  '2': [
    {'1': 'packed', '3': 1, '4': 1, '5': 12, '10': 'packed'},
    {'1': 'head', '3': 2, '4': 1, '5': 3, '10': 'head'},
  ],
};

/// Descriptor for `Events`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List eventsDescriptor = $convert.base64Decode(
    'CgZFdmVudHMSFgoGcGFja2VkGAEgASgMUgZwYWNrZWQSEgoEaGVhZBgCIAEoA1IEaGVhZA==');
