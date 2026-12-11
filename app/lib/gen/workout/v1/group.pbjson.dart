// This is a generated file - do not edit.
//
// Generated from workout/v1/group.proto.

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

@$core.Deprecated('Use friendAlertDescriptor instead')
const FriendAlert$json = {
  '1': 'FriendAlert',
  '2': [
    {'1': 'FRIEND_ALERT_UNSPECIFIED', '2': 0},
    {'1': 'FRIEND_ALERT_STARTED', '2': 1},
  ],
};

/// Descriptor for `FriendAlert`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List friendAlertDescriptor = $convert.base64Decode(
    'CgtGcmllbmRBbGVydBIcChhGUklFTkRfQUxFUlRfVU5TUEVDSUZJRUQQABIYChRGUklFTkRfQU'
    'xFUlRfU1RBUlRFRBAB');

@$core.Deprecated('Use setFriendAlertRequestDescriptor instead')
const SetFriendAlertRequest$json = {
  '1': 'SetFriendAlertRequest',
  '2': [
    {'1': 'user_id', '3': 1, '4': 1, '5': 9, '10': 'userId'},
    {
      '1': 'alert',
      '3': 2,
      '4': 1,
      '5': 14,
      '6': '.workout.v1.FriendAlert',
      '10': 'alert'
    },
    {'1': 'on', '3': 3, '4': 1, '5': 8, '10': 'on'},
  ],
};

/// Descriptor for `SetFriendAlertRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List setFriendAlertRequestDescriptor = $convert.base64Decode(
    'ChVTZXRGcmllbmRBbGVydFJlcXVlc3QSFwoHdXNlcl9pZBgBIAEoCVIGdXNlcklkEi0KBWFsZX'
    'J0GAIgASgOMhcud29ya291dC52MS5GcmllbmRBbGVydFIFYWxlcnQSDgoCb24YAyABKAhSAm9u');

@$core.Deprecated('Use setFriendAlertResponseDescriptor instead')
const SetFriendAlertResponse$json = {
  '1': 'SetFriendAlertResponse',
};

/// Descriptor for `SetFriendAlertResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List setFriendAlertResponseDescriptor =
    $convert.base64Decode('ChZTZXRGcmllbmRBbGVydFJlc3BvbnNl');

@$core.Deprecated('Use setCanSuggestRequestDescriptor instead')
const SetCanSuggestRequest$json = {
  '1': 'SetCanSuggestRequest',
  '2': [
    {'1': 'user_id', '3': 1, '4': 1, '5': 9, '10': 'userId'},
    {'1': 'allowed', '3': 2, '4': 1, '5': 8, '10': 'allowed'},
  ],
};

/// Descriptor for `SetCanSuggestRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List setCanSuggestRequestDescriptor = $convert.base64Decode(
    'ChRTZXRDYW5TdWdnZXN0UmVxdWVzdBIXCgd1c2VyX2lkGAEgASgJUgZ1c2VySWQSGAoHYWxsb3'
    'dlZBgCIAEoCFIHYWxsb3dlZA==');

@$core.Deprecated('Use setCanSuggestResponseDescriptor instead')
const SetCanSuggestResponse$json = {
  '1': 'SetCanSuggestResponse',
};

/// Descriptor for `SetCanSuggestResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List setCanSuggestResponseDescriptor =
    $convert.base64Decode('ChVTZXRDYW5TdWdnZXN0UmVzcG9uc2U=');

@$core.Deprecated('Use removeFriendRequestDescriptor instead')
const RemoveFriendRequest$json = {
  '1': 'RemoveFriendRequest',
  '2': [
    {'1': 'user_id', '3': 1, '4': 1, '5': 9, '10': 'userId'},
  ],
};

/// Descriptor for `RemoveFriendRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List removeFriendRequestDescriptor =
    $convert.base64Decode(
        'ChNSZW1vdmVGcmllbmRSZXF1ZXN0EhcKB3VzZXJfaWQYASABKAlSBnVzZXJJZA==');

@$core.Deprecated('Use removeFriendResponseDescriptor instead')
const RemoveFriendResponse$json = {
  '1': 'RemoveFriendResponse',
};

/// Descriptor for `RemoveFriendResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List removeFriendResponseDescriptor =
    $convert.base64Decode('ChRSZW1vdmVGcmllbmRSZXNwb25zZQ==');

@$core.Deprecated('Use suggestWorkoutRequestDescriptor instead')
const SuggestWorkoutRequest$json = {
  '1': 'SuggestWorkoutRequest',
  '2': [
    {'1': 'user_id', '3': 1, '4': 1, '5': 9, '10': 'userId'},
    {'1': 'template_id', '3': 2, '4': 1, '5': 9, '10': 'templateId'},
    {'1': 'note', '3': 3, '4': 1, '5': 9, '10': 'note'},
  ],
};

/// Descriptor for `SuggestWorkoutRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List suggestWorkoutRequestDescriptor = $convert.base64Decode(
    'ChVTdWdnZXN0V29ya291dFJlcXVlc3QSFwoHdXNlcl9pZBgBIAEoCVIGdXNlcklkEh8KC3RlbX'
    'BsYXRlX2lkGAIgASgJUgp0ZW1wbGF0ZUlkEhIKBG5vdGUYAyABKAlSBG5vdGU=');

@$core.Deprecated('Use suggestWorkoutResponseDescriptor instead')
const SuggestWorkoutResponse$json = {
  '1': 'SuggestWorkoutResponse',
};

/// Descriptor for `SuggestWorkoutResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List suggestWorkoutResponseDescriptor =
    $convert.base64Decode('ChZTdWdnZXN0V29ya291dFJlc3BvbnNl');

@$core.Deprecated('Use joinViaInviteRequestDescriptor instead')
const JoinViaInviteRequest$json = {
  '1': 'JoinViaInviteRequest',
  '2': [
    {'1': 'invite_token', '3': 1, '4': 1, '5': 9, '10': 'inviteToken'},
  ],
};

/// Descriptor for `JoinViaInviteRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List joinViaInviteRequestDescriptor = $convert.base64Decode(
    'ChRKb2luVmlhSW52aXRlUmVxdWVzdBIhCgxpbnZpdGVfdG9rZW4YASABKAlSC2ludml0ZVRva2'
    'Vu');

@$core.Deprecated('Use joinViaInviteResponseDescriptor instead')
const JoinViaInviteResponse$json = {
  '1': 'JoinViaInviteResponse',
  '2': [
    {'1': 'session_id', '3': 1, '4': 1, '5': 9, '10': 'sessionId'},
  ],
};

/// Descriptor for `JoinViaInviteResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List joinViaInviteResponseDescriptor = $convert.base64Decode(
    'ChVKb2luVmlhSW52aXRlUmVzcG9uc2USHQoKc2Vzc2lvbl9pZBgBIAEoCVIJc2Vzc2lvbklk');

@$core.Deprecated('Use getMyInviteTokenRequestDescriptor instead')
const GetMyInviteTokenRequest$json = {
  '1': 'GetMyInviteTokenRequest',
};

/// Descriptor for `GetMyInviteTokenRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List getMyInviteTokenRequestDescriptor =
    $convert.base64Decode('ChdHZXRNeUludml0ZVRva2VuUmVxdWVzdA==');

@$core.Deprecated('Use getMyInviteTokenResponseDescriptor instead')
const GetMyInviteTokenResponse$json = {
  '1': 'GetMyInviteTokenResponse',
  '2': [
    {'1': 'invite_token', '3': 1, '4': 1, '5': 9, '10': 'inviteToken'},
  ],
};

/// Descriptor for `GetMyInviteTokenResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List getMyInviteTokenResponseDescriptor =
    $convert.base64Decode(
        'ChhHZXRNeUludml0ZVRva2VuUmVzcG9uc2USIQoMaW52aXRlX3Rva2VuGAEgASgJUgtpbnZpdG'
        'VUb2tlbg==');

@$core.Deprecated('Use leaveCurrentSessionRequestDescriptor instead')
const LeaveCurrentSessionRequest$json = {
  '1': 'LeaveCurrentSessionRequest',
};

/// Descriptor for `LeaveCurrentSessionRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List leaveCurrentSessionRequestDescriptor =
    $convert.base64Decode('ChpMZWF2ZUN1cnJlbnRTZXNzaW9uUmVxdWVzdA==');

@$core.Deprecated('Use leaveCurrentSessionResponseDescriptor instead')
const LeaveCurrentSessionResponse$json = {
  '1': 'LeaveCurrentSessionResponse',
};

/// Descriptor for `LeaveCurrentSessionResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List leaveCurrentSessionResponseDescriptor =
    $convert.base64Decode('ChtMZWF2ZUN1cnJlbnRTZXNzaW9uUmVzcG9uc2U=');

@$core.Deprecated('Use getSessionRostersRequestDescriptor instead')
const GetSessionRostersRequest$json = {
  '1': 'GetSessionRostersRequest',
  '2': [
    {'1': 'session_ids', '3': 1, '4': 3, '5': 9, '10': 'sessionIds'},
  ],
};

/// Descriptor for `GetSessionRostersRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List getSessionRostersRequestDescriptor =
    $convert.base64Decode(
        'ChhHZXRTZXNzaW9uUm9zdGVyc1JlcXVlc3QSHwoLc2Vzc2lvbl9pZHMYASADKAlSCnNlc3Npb2'
        '5JZHM=');

@$core.Deprecated('Use getSessionRostersResponseDescriptor instead')
const GetSessionRostersResponse$json = {
  '1': 'GetSessionRostersResponse',
  '2': [
    {
      '1': 'rosters',
      '3': 1,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.SessionRoster',
      '10': 'rosters'
    },
  ],
};

/// Descriptor for `GetSessionRostersResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List getSessionRostersResponseDescriptor =
    $convert.base64Decode(
        'ChlHZXRTZXNzaW9uUm9zdGVyc1Jlc3BvbnNlEjMKB3Jvc3RlcnMYASADKAsyGS53b3Jrb3V0Ln'
        'YxLlNlc3Npb25Sb3N0ZXJSB3Jvc3RlcnM=');

@$core.Deprecated('Use keepSessionRostersRequestDescriptor instead')
const KeepSessionRostersRequest$json = {
  '1': 'KeepSessionRostersRequest',
  '2': [
    {'1': 'session_ids', '3': 1, '4': 3, '5': 9, '10': 'sessionIds'},
    {
      '1': 'rosters',
      '3': 2,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.SessionRoster',
      '10': 'rosters'
    },
  ],
};

/// Descriptor for `KeepSessionRostersRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List keepSessionRostersRequestDescriptor = $convert.base64Decode(
    'ChlLZWVwU2Vzc2lvblJvc3RlcnNSZXF1ZXN0Eh8KC3Nlc3Npb25faWRzGAEgAygJUgpzZXNzaW'
    '9uSWRzEjMKB3Jvc3RlcnMYAiADKAsyGS53b3Jrb3V0LnYxLlNlc3Npb25Sb3N0ZXJSB3Jvc3Rl'
    'cnM=');

@$core.Deprecated('Use keepSessionRostersResponseDescriptor instead')
const KeepSessionRostersResponse$json = {
  '1': 'KeepSessionRostersResponse',
};

/// Descriptor for `KeepSessionRostersResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List keepSessionRostersResponseDescriptor =
    $convert.base64Decode('ChpLZWVwU2Vzc2lvblJvc3RlcnNSZXNwb25zZQ==');

@$core.Deprecated('Use sessionRosterDescriptor instead')
const SessionRoster$json = {
  '1': 'SessionRoster',
  '2': [
    {'1': 'session_id', '3': 1, '4': 1, '5': 9, '10': 'sessionId'},
    {
      '1': 'partners',
      '3': 2,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.User',
      '10': 'partners'
    },
  ],
};

/// Descriptor for `SessionRoster`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List sessionRosterDescriptor = $convert.base64Decode(
    'Cg1TZXNzaW9uUm9zdGVyEh0KCnNlc3Npb25faWQYASABKAlSCXNlc3Npb25JZBIsCghwYXJ0bm'
    'VycxgCIAMoCzIQLndvcmtvdXQudjEuVXNlclIIcGFydG5lcnM=');

@$core.Deprecated('Use sessionDescriptor instead')
const Session$json = {
  '1': 'Session',
  '2': [
    {'1': 'session_id', '3': 1, '4': 1, '5': 9, '10': 'sessionId'},
    {
      '1': 'members',
      '3': 2,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.SessionMember',
      '10': 'members'
    },
  ],
};

/// Descriptor for `Session`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List sessionDescriptor = $convert.base64Decode(
    'CgdTZXNzaW9uEh0KCnNlc3Npb25faWQYASABKAlSCXNlc3Npb25JZBIzCgdtZW1iZXJzGAIgAy'
    'gLMhkud29ya291dC52MS5TZXNzaW9uTWVtYmVyUgdtZW1iZXJz');

@$core.Deprecated('Use sessionMemberDescriptor instead')
const SessionMember$json = {
  '1': 'SessionMember',
  '2': [
    {
      '1': 'user',
      '3': 1,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.User',
      '10': 'user'
    },
    {'1': 'joined_at_ms', '3': 2, '4': 1, '5': 3, '10': 'joinedAtMs'},
    {'1': 'ended_at_ms', '3': 3, '4': 1, '5': 3, '10': 'endedAtMs'},
  ],
};

/// Descriptor for `SessionMember`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List sessionMemberDescriptor = $convert.base64Decode(
    'Cg1TZXNzaW9uTWVtYmVyEiQKBHVzZXIYASABKAsyEC53b3Jrb3V0LnYxLlVzZXJSBHVzZXISIA'
    'oMam9pbmVkX2F0X21zGAIgASgDUgpqb2luZWRBdE1zEh4KC2VuZGVkX2F0X21zGAMgASgDUgll'
    'bmRlZEF0TXM=');

@$core.Deprecated('Use participantStatusDescriptor instead')
const ParticipantStatus$json = {
  '1': 'ParticipantStatus',
  '2': [
    {
      '1': 'user',
      '3': 1,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.User',
      '10': 'user'
    },
    {'1': 'active_workout_id', '3': 2, '4': 1, '5': 9, '10': 'activeWorkoutId'},
    {
      '1': 'active_workout',
      '3': 3,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.Workout',
      '10': 'activeWorkout'
    },
    {
      '1': 'proposed_sets',
      '3': 5,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.ProposedSet',
      '10': 'proposedSets'
    },
    {
      '1': 'completed_sets',
      '3': 6,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.CompletedSet',
      '10': 'completedSets'
    },
    {
      '1': 'next_up_set',
      '3': 7,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.ProposedSet',
      '10': 'nextUpSet'
    },
    {
      '1': 'state_snapshot',
      '3': 10,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.WorkoutStateSnapshot',
      '10': 'stateSnapshot'
    },
    {
      '1': 'passed_warmup_ids',
      '3': 11,
      '4': 3,
      '5': 9,
      '10': 'passedWarmupIds'
    },
    {
      '1': 'first_time_set_ids',
      '3': 12,
      '4': 3,
      '5': 9,
      '10': 'firstTimeSetIds'
    },
    {
      '1': 'exercises',
      '3': 13,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.ExerciseInfo',
      '10': 'exercises'
    },
  ],
};

/// Descriptor for `ParticipantStatus`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List participantStatusDescriptor = $convert.base64Decode(
    'ChFQYXJ0aWNpcGFudFN0YXR1cxIkCgR1c2VyGAEgASgLMhAud29ya291dC52MS5Vc2VyUgR1c2'
    'VyEioKEWFjdGl2ZV93b3Jrb3V0X2lkGAIgASgJUg9hY3RpdmVXb3Jrb3V0SWQSOgoOYWN0aXZl'
    'X3dvcmtvdXQYAyABKAsyEy53b3Jrb3V0LnYxLldvcmtvdXRSDWFjdGl2ZVdvcmtvdXQSPAoNcH'
    'JvcG9zZWRfc2V0cxgFIAMoCzIXLndvcmtvdXQudjEuUHJvcG9zZWRTZXRSDHByb3Bvc2VkU2V0'
    'cxI/Cg5jb21wbGV0ZWRfc2V0cxgGIAMoCzIYLndvcmtvdXQudjEuQ29tcGxldGVkU2V0Ug1jb2'
    '1wbGV0ZWRTZXRzEjcKC25leHRfdXBfc2V0GAcgASgLMhcud29ya291dC52MS5Qcm9wb3NlZFNl'
    'dFIJbmV4dFVwU2V0EkcKDnN0YXRlX3NuYXBzaG90GAogASgLMiAud29ya291dC52MS5Xb3Jrb3'
    'V0U3RhdGVTbmFwc2hvdFINc3RhdGVTbmFwc2hvdBIqChFwYXNzZWRfd2FybXVwX2lkcxgLIAMo'
    'CVIPcGFzc2VkV2FybXVwSWRzEisKEmZpcnN0X3RpbWVfc2V0X2lkcxgMIAMoCVIPZmlyc3RUaW'
    '1lU2V0SWRzEjYKCWV4ZXJjaXNlcxgNIAMoCzIYLndvcmtvdXQudjEuRXhlcmNpc2VJbmZvUgll'
    'eGVyY2lzZXM=');

@$core.Deprecated('Use trainingPartnerDescriptor instead')
const TrainingPartner$json = {
  '1': 'TrainingPartner',
  '2': [
    {
      '1': 'user',
      '3': 1,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.User',
      '10': 'user'
    },
    {
      '1': 'sessions_together',
      '3': 2,
      '4': 1,
      '5': 5,
      '10': 'sessionsTogether'
    },
    {
      '1': 'last_trained_at_ms',
      '3': 3,
      '4': 1,
      '5': 3,
      '10': 'lastTrainedAtMs'
    },
    {'1': 'can_suggest_to_me', '3': 4, '4': 1, '5': 8, '10': 'canSuggestToMe'},
    {'1': 'lets_me_suggest', '3': 5, '4': 1, '5': 8, '10': 'letsMeSuggest'},
    {
      '1': 'alerts',
      '3': 6,
      '4': 3,
      '5': 14,
      '6': '.workout.v1.FriendAlert',
      '10': 'alerts'
    },
  ],
};

/// Descriptor for `TrainingPartner`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List trainingPartnerDescriptor = $convert.base64Decode(
    'Cg9UcmFpbmluZ1BhcnRuZXISJAoEdXNlchgBIAEoCzIQLndvcmtvdXQudjEuVXNlclIEdXNlch'
    'IrChFzZXNzaW9uc190b2dldGhlchgCIAEoBVIQc2Vzc2lvbnNUb2dldGhlchIrChJsYXN0X3Ry'
    'YWluZWRfYXRfbXMYAyABKANSD2xhc3RUcmFpbmVkQXRNcxIpChFjYW5fc3VnZ2VzdF90b19tZR'
    'gEIAEoCFIOY2FuU3VnZ2VzdFRvTWUSJgoPbGV0c19tZV9zdWdnZXN0GAUgASgIUg1sZXRzTWVT'
    'dWdnZXN0Ei8KBmFsZXJ0cxgGIAMoDjIXLndvcmtvdXQudjEuRnJpZW5kQWxlcnRSBmFsZXJ0cw'
    '==');

@$core.Deprecated('Use getTrainingPartnersRequestDescriptor instead')
const GetTrainingPartnersRequest$json = {
  '1': 'GetTrainingPartnersRequest',
};

/// Descriptor for `GetTrainingPartnersRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List getTrainingPartnersRequestDescriptor =
    $convert.base64Decode('ChpHZXRUcmFpbmluZ1BhcnRuZXJzUmVxdWVzdA==');

@$core.Deprecated('Use getTrainingPartnersResponseDescriptor instead')
const GetTrainingPartnersResponse$json = {
  '1': 'GetTrainingPartnersResponse',
  '2': [
    {
      '1': 'partners',
      '3': 1,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.TrainingPartner',
      '10': 'partners'
    },
  ],
};

/// Descriptor for `GetTrainingPartnersResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List getTrainingPartnersResponseDescriptor =
    $convert.base64Decode(
        'ChtHZXRUcmFpbmluZ1BhcnRuZXJzUmVzcG9uc2USNwoIcGFydG5lcnMYASADKAsyGy53b3Jrb3'
        'V0LnYxLlRyYWluaW5nUGFydG5lclIIcGFydG5lcnM=');

@$core.Deprecated('Use requestJoinPartnerRequestDescriptor instead')
const RequestJoinPartnerRequest$json = {
  '1': 'RequestJoinPartnerRequest',
  '2': [
    {'1': 'partner_user_id', '3': 1, '4': 1, '5': 9, '10': 'partnerUserId'},
  ],
};

/// Descriptor for `RequestJoinPartnerRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List requestJoinPartnerRequestDescriptor =
    $convert.base64Decode(
        'ChlSZXF1ZXN0Sm9pblBhcnRuZXJSZXF1ZXN0EiYKD3BhcnRuZXJfdXNlcl9pZBgBIAEoCVINcG'
        'FydG5lclVzZXJJZA==');

@$core.Deprecated('Use requestJoinPartnerResponseDescriptor instead')
const RequestJoinPartnerResponse$json = {
  '1': 'RequestJoinPartnerResponse',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
  ],
};

/// Descriptor for `RequestJoinPartnerResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List requestJoinPartnerResponseDescriptor =
    $convert.base64Decode(
        'ChpSZXF1ZXN0Sm9pblBhcnRuZXJSZXNwb25zZRIdCgpyZXF1ZXN0X2lkGAEgASgJUglyZXF1ZX'
        'N0SWQ=');

@$core.Deprecated('Use joinRequestDescriptor instead')
const JoinRequest$json = {
  '1': 'JoinRequest',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {
      '1': 'from_user',
      '3': 2,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.User',
      '10': 'fromUser'
    },
    {'1': 'created_at_ms', '3': 3, '4': 1, '5': 3, '10': 'createdAtMs'},
  ],
};

/// Descriptor for `JoinRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List joinRequestDescriptor = $convert.base64Decode(
    'CgtKb2luUmVxdWVzdBIdCgpyZXF1ZXN0X2lkGAEgASgJUglyZXF1ZXN0SWQSLQoJZnJvbV91c2'
    'VyGAIgASgLMhAud29ya291dC52MS5Vc2VyUghmcm9tVXNlchIiCg1jcmVhdGVkX2F0X21zGAMg'
    'ASgDUgtjcmVhdGVkQXRNcw==');

@$core.Deprecated('Use getJoinRequestsRequestDescriptor instead')
const GetJoinRequestsRequest$json = {
  '1': 'GetJoinRequestsRequest',
};

/// Descriptor for `GetJoinRequestsRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List getJoinRequestsRequestDescriptor =
    $convert.base64Decode('ChZHZXRKb2luUmVxdWVzdHNSZXF1ZXN0');

@$core.Deprecated('Use getJoinRequestsResponseDescriptor instead')
const GetJoinRequestsResponse$json = {
  '1': 'GetJoinRequestsResponse',
  '2': [
    {
      '1': 'requests',
      '3': 1,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.JoinRequest',
      '10': 'requests'
    },
  ],
};

/// Descriptor for `GetJoinRequestsResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List getJoinRequestsResponseDescriptor =
    $convert.base64Decode(
        'ChdHZXRKb2luUmVxdWVzdHNSZXNwb25zZRIzCghyZXF1ZXN0cxgBIAMoCzIXLndvcmtvdXQudj'
        'EuSm9pblJlcXVlc3RSCHJlcXVlc3Rz');

@$core.Deprecated('Use respondJoinRequestRequestDescriptor instead')
const RespondJoinRequestRequest$json = {
  '1': 'RespondJoinRequestRequest',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'accept', '3': 2, '4': 1, '5': 8, '10': 'accept'},
  ],
};

/// Descriptor for `RespondJoinRequestRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List respondJoinRequestRequestDescriptor =
    $convert.base64Decode(
        'ChlSZXNwb25kSm9pblJlcXVlc3RSZXF1ZXN0Eh0KCnJlcXVlc3RfaWQYASABKAlSCXJlcXVlc3'
        'RJZBIWCgZhY2NlcHQYAiABKAhSBmFjY2VwdA==');

@$core.Deprecated('Use respondJoinRequestResponseDescriptor instead')
const RespondJoinRequestResponse$json = {
  '1': 'RespondJoinRequestResponse',
  '2': [
    {'1': 'session_id', '3': 1, '4': 1, '5': 9, '10': 'sessionId'},
  ],
};

/// Descriptor for `RespondJoinRequestResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List respondJoinRequestResponseDescriptor =
    $convert.base64Decode(
        'ChpSZXNwb25kSm9pblJlcXVlc3RSZXNwb25zZRIdCgpzZXNzaW9uX2lkGAEgASgJUglzZXNzaW'
        '9uSWQ=');
