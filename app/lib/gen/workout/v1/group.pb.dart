// This is a generated file - do not edit.
//
// Generated from workout/v1/group.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports

import 'dart:core' as $core;

import 'package:fixnum/fixnum.dart' as $fixnum;
import 'package:protobuf/protobuf.dart' as $pb;

import 'group.pbenum.dart';
import 'settings.pb.dart' as $2;
import 'workout.pb.dart' as $1;

export 'package:protobuf/protobuf.dart' show GeneratedMessageGenericExtensions;

export 'group.pbenum.dart';

class SetFriendAlertRequest extends $pb.GeneratedMessage {
  factory SetFriendAlertRequest({
    $core.String? userId,
    FriendAlert? alert,
    $core.bool? on,
  }) {
    final result = create();
    if (userId != null) result.userId = userId;
    if (alert != null) result.alert = alert;
    if (on != null) result.on = on;
    return result;
  }

  SetFriendAlertRequest._();

  factory SetFriendAlertRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SetFriendAlertRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SetFriendAlertRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'userId')
    ..aE<FriendAlert>(2, _omitFieldNames ? '' : 'alert',
        enumValues: FriendAlert.values)
    ..aOB(3, _omitFieldNames ? '' : 'on')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetFriendAlertRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetFriendAlertRequest copyWith(
          void Function(SetFriendAlertRequest) updates) =>
      super.copyWith((message) => updates(message as SetFriendAlertRequest))
          as SetFriendAlertRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SetFriendAlertRequest create() => SetFriendAlertRequest._();
  @$core.override
  SetFriendAlertRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SetFriendAlertRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SetFriendAlertRequest>(create);
  static SetFriendAlertRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get userId => $_getSZ(0);
  @$pb.TagNumber(1)
  set userId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasUserId() => $_has(0);
  @$pb.TagNumber(1)
  void clearUserId() => $_clearField(1);

  @$pb.TagNumber(2)
  FriendAlert get alert => $_getN(1);
  @$pb.TagNumber(2)
  set alert(FriendAlert value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasAlert() => $_has(1);
  @$pb.TagNumber(2)
  void clearAlert() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.bool get on => $_getBF(2);
  @$pb.TagNumber(3)
  set on($core.bool value) => $_setBool(2, value);
  @$pb.TagNumber(3)
  $core.bool hasOn() => $_has(2);
  @$pb.TagNumber(3)
  void clearOn() => $_clearField(3);
}

class SetFriendAlertResponse extends $pb.GeneratedMessage {
  factory SetFriendAlertResponse() => create();

  SetFriendAlertResponse._();

  factory SetFriendAlertResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SetFriendAlertResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SetFriendAlertResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetFriendAlertResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SetFriendAlertResponse copyWith(
          void Function(SetFriendAlertResponse) updates) =>
      super.copyWith((message) => updates(message as SetFriendAlertResponse))
          as SetFriendAlertResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SetFriendAlertResponse create() => SetFriendAlertResponse._();
  @$core.override
  SetFriendAlertResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SetFriendAlertResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SetFriendAlertResponse>(create);
  static SetFriendAlertResponse? _defaultInstance;
}

class RemoveFriendRequest extends $pb.GeneratedMessage {
  factory RemoveFriendRequest({
    $core.String? userId,
  }) {
    final result = create();
    if (userId != null) result.userId = userId;
    return result;
  }

  RemoveFriendRequest._();

  factory RemoveFriendRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RemoveFriendRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RemoveFriendRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'userId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RemoveFriendRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RemoveFriendRequest copyWith(void Function(RemoveFriendRequest) updates) =>
      super.copyWith((message) => updates(message as RemoveFriendRequest))
          as RemoveFriendRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RemoveFriendRequest create() => RemoveFriendRequest._();
  @$core.override
  RemoveFriendRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RemoveFriendRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RemoveFriendRequest>(create);
  static RemoveFriendRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get userId => $_getSZ(0);
  @$pb.TagNumber(1)
  set userId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasUserId() => $_has(0);
  @$pb.TagNumber(1)
  void clearUserId() => $_clearField(1);
}

class RemoveFriendResponse extends $pb.GeneratedMessage {
  factory RemoveFriendResponse() => create();

  RemoveFriendResponse._();

  factory RemoveFriendResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RemoveFriendResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RemoveFriendResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RemoveFriendResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RemoveFriendResponse copyWith(void Function(RemoveFriendResponse) updates) =>
      super.copyWith((message) => updates(message as RemoveFriendResponse))
          as RemoveFriendResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RemoveFriendResponse create() => RemoveFriendResponse._();
  @$core.override
  RemoveFriendResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RemoveFriendResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RemoveFriendResponse>(create);
  static RemoveFriendResponse? _defaultInstance;
}

class SuggestWorkoutRequest extends $pb.GeneratedMessage {
  factory SuggestWorkoutRequest({
    $core.String? userId,
    $core.String? templateId,
    $core.String? note,
  }) {
    final result = create();
    if (userId != null) result.userId = userId;
    if (templateId != null) result.templateId = templateId;
    if (note != null) result.note = note;
    return result;
  }

  SuggestWorkoutRequest._();

  factory SuggestWorkoutRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SuggestWorkoutRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SuggestWorkoutRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'userId')
    ..aOS(2, _omitFieldNames ? '' : 'templateId')
    ..aOS(3, _omitFieldNames ? '' : 'note')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SuggestWorkoutRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SuggestWorkoutRequest copyWith(
          void Function(SuggestWorkoutRequest) updates) =>
      super.copyWith((message) => updates(message as SuggestWorkoutRequest))
          as SuggestWorkoutRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SuggestWorkoutRequest create() => SuggestWorkoutRequest._();
  @$core.override
  SuggestWorkoutRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SuggestWorkoutRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SuggestWorkoutRequest>(create);
  static SuggestWorkoutRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get userId => $_getSZ(0);
  @$pb.TagNumber(1)
  set userId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasUserId() => $_has(0);
  @$pb.TagNumber(1)
  void clearUserId() => $_clearField(1);

  /// One of the caller's own workouts.
  @$pb.TagNumber(2)
  $core.String get templateId => $_getSZ(1);
  @$pb.TagNumber(2)
  set templateId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasTemplateId() => $_has(1);
  @$pb.TagNumber(2)
  void clearTemplateId() => $_clearField(2);

  /// One line to them on why.
  @$pb.TagNumber(3)
  $core.String get note => $_getSZ(2);
  @$pb.TagNumber(3)
  set note($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasNote() => $_has(2);
  @$pb.TagNumber(3)
  void clearNote() => $_clearField(3);
}

class SuggestWorkoutResponse extends $pb.GeneratedMessage {
  factory SuggestWorkoutResponse() => create();

  SuggestWorkoutResponse._();

  factory SuggestWorkoutResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SuggestWorkoutResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SuggestWorkoutResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SuggestWorkoutResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SuggestWorkoutResponse copyWith(
          void Function(SuggestWorkoutResponse) updates) =>
      super.copyWith((message) => updates(message as SuggestWorkoutResponse))
          as SuggestWorkoutResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SuggestWorkoutResponse create() => SuggestWorkoutResponse._();
  @$core.override
  SuggestWorkoutResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SuggestWorkoutResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SuggestWorkoutResponse>(create);
  static SuggestWorkoutResponse? _defaultInstance;
}

class JoinViaInviteRequest extends $pb.GeneratedMessage {
  factory JoinViaInviteRequest({
    $core.String? inviteToken,
  }) {
    final result = create();
    if (inviteToken != null) result.inviteToken = inviteToken;
    return result;
  }

  JoinViaInviteRequest._();

  factory JoinViaInviteRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory JoinViaInviteRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'JoinViaInviteRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'inviteToken')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  JoinViaInviteRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  JoinViaInviteRequest copyWith(void Function(JoinViaInviteRequest) updates) =>
      super.copyWith((message) => updates(message as JoinViaInviteRequest))
          as JoinViaInviteRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static JoinViaInviteRequest create() => JoinViaInviteRequest._();
  @$core.override
  JoinViaInviteRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static JoinViaInviteRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<JoinViaInviteRequest>(create);
  static JoinViaInviteRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get inviteToken => $_getSZ(0);
  @$pb.TagNumber(1)
  set inviteToken($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasInviteToken() => $_has(0);
  @$pb.TagNumber(1)
  void clearInviteToken() => $_clearField(1);
}

class JoinViaInviteResponse extends $pb.GeneratedMessage {
  factory JoinViaInviteResponse({
    $core.String? sessionId,
  }) {
    final result = create();
    if (sessionId != null) result.sessionId = sessionId;
    return result;
  }

  JoinViaInviteResponse._();

  factory JoinViaInviteResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory JoinViaInviteResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'JoinViaInviteResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'sessionId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  JoinViaInviteResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  JoinViaInviteResponse copyWith(
          void Function(JoinViaInviteResponse) updates) =>
      super.copyWith((message) => updates(message as JoinViaInviteResponse))
          as JoinViaInviteResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static JoinViaInviteResponse create() => JoinViaInviteResponse._();
  @$core.override
  JoinViaInviteResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static JoinViaInviteResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<JoinViaInviteResponse>(create);
  static JoinViaInviteResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get sessionId => $_getSZ(0);
  @$pb.TagNumber(1)
  set sessionId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSessionId() => $_has(0);
  @$pb.TagNumber(1)
  void clearSessionId() => $_clearField(1);
}

class GetMyInviteTokenRequest extends $pb.GeneratedMessage {
  factory GetMyInviteTokenRequest() => create();

  GetMyInviteTokenRequest._();

  factory GetMyInviteTokenRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetMyInviteTokenRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetMyInviteTokenRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetMyInviteTokenRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetMyInviteTokenRequest copyWith(
          void Function(GetMyInviteTokenRequest) updates) =>
      super.copyWith((message) => updates(message as GetMyInviteTokenRequest))
          as GetMyInviteTokenRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetMyInviteTokenRequest create() => GetMyInviteTokenRequest._();
  @$core.override
  GetMyInviteTokenRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetMyInviteTokenRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetMyInviteTokenRequest>(create);
  static GetMyInviteTokenRequest? _defaultInstance;
}

class GetMyInviteTokenResponse extends $pb.GeneratedMessage {
  factory GetMyInviteTokenResponse({
    $core.String? inviteToken,
  }) {
    final result = create();
    if (inviteToken != null) result.inviteToken = inviteToken;
    return result;
  }

  GetMyInviteTokenResponse._();

  factory GetMyInviteTokenResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetMyInviteTokenResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetMyInviteTokenResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'inviteToken')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetMyInviteTokenResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetMyInviteTokenResponse copyWith(
          void Function(GetMyInviteTokenResponse) updates) =>
      super.copyWith((message) => updates(message as GetMyInviteTokenResponse))
          as GetMyInviteTokenResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetMyInviteTokenResponse create() => GetMyInviteTokenResponse._();
  @$core.override
  GetMyInviteTokenResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetMyInviteTokenResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetMyInviteTokenResponse>(create);
  static GetMyInviteTokenResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get inviteToken => $_getSZ(0);
  @$pb.TagNumber(1)
  set inviteToken($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasInviteToken() => $_has(0);
  @$pb.TagNumber(1)
  void clearInviteToken() => $_clearField(1);
}

class LeaveCurrentSessionRequest extends $pb.GeneratedMessage {
  factory LeaveCurrentSessionRequest() => create();

  LeaveCurrentSessionRequest._();

  factory LeaveCurrentSessionRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory LeaveCurrentSessionRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'LeaveCurrentSessionRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LeaveCurrentSessionRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LeaveCurrentSessionRequest copyWith(
          void Function(LeaveCurrentSessionRequest) updates) =>
      super.copyWith(
              (message) => updates(message as LeaveCurrentSessionRequest))
          as LeaveCurrentSessionRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static LeaveCurrentSessionRequest create() => LeaveCurrentSessionRequest._();
  @$core.override
  LeaveCurrentSessionRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static LeaveCurrentSessionRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<LeaveCurrentSessionRequest>(create);
  static LeaveCurrentSessionRequest? _defaultInstance;
}

class LeaveCurrentSessionResponse extends $pb.GeneratedMessage {
  factory LeaveCurrentSessionResponse() => create();

  LeaveCurrentSessionResponse._();

  factory LeaveCurrentSessionResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory LeaveCurrentSessionResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'LeaveCurrentSessionResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LeaveCurrentSessionResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LeaveCurrentSessionResponse copyWith(
          void Function(LeaveCurrentSessionResponse) updates) =>
      super.copyWith(
              (message) => updates(message as LeaveCurrentSessionResponse))
          as LeaveCurrentSessionResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static LeaveCurrentSessionResponse create() =>
      LeaveCurrentSessionResponse._();
  @$core.override
  LeaveCurrentSessionResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static LeaveCurrentSessionResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<LeaveCurrentSessionResponse>(create);
  static LeaveCurrentSessionResponse? _defaultInstance;
}

class GetSessionRostersRequest extends $pb.GeneratedMessage {
  factory GetSessionRostersRequest({
    $core.Iterable<$core.String>? sessionIds,
  }) {
    final result = create();
    if (sessionIds != null) result.sessionIds.addAll(sessionIds);
    return result;
  }

  GetSessionRostersRequest._();

  factory GetSessionRostersRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetSessionRostersRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetSessionRostersRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPS(1, _omitFieldNames ? '' : 'sessionIds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetSessionRostersRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetSessionRostersRequest copyWith(
          void Function(GetSessionRostersRequest) updates) =>
      super.copyWith((message) => updates(message as GetSessionRostersRequest))
          as GetSessionRostersRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetSessionRostersRequest create() => GetSessionRostersRequest._();
  @$core.override
  GetSessionRostersRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetSessionRostersRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetSessionRostersRequest>(create);
  static GetSessionRostersRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<$core.String> get sessionIds => $_getList(0);
}

/// One roster per asked session the caller was in, in the order asked; a
/// session the caller was not in is left out.
class GetSessionRostersResponse extends $pb.GeneratedMessage {
  factory GetSessionRostersResponse({
    $core.Iterable<SessionRoster>? rosters,
  }) {
    final result = create();
    if (rosters != null) result.rosters.addAll(rosters);
    return result;
  }

  GetSessionRostersResponse._();

  factory GetSessionRostersResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetSessionRostersResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetSessionRostersResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<SessionRoster>(1, _omitFieldNames ? '' : 'rosters',
        subBuilder: SessionRoster.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetSessionRostersResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetSessionRostersResponse copyWith(
          void Function(GetSessionRostersResponse) updates) =>
      super.copyWith((message) => updates(message as GetSessionRostersResponse))
          as GetSessionRostersResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetSessionRostersResponse create() => GetSessionRostersResponse._();
  @$core.override
  GetSessionRostersResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetSessionRostersResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetSessionRostersResponse>(create);
  static GetSessionRostersResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<SessionRoster> get rosters => $_getList(0);
}

/// The phone keeping rosters the server sent (asked of its own file):
/// `rosters` for those of `session_ids` the caller was in, and an empty one
/// for each other asked.
class KeepSessionRostersRequest extends $pb.GeneratedMessage {
  factory KeepSessionRostersRequest({
    $core.Iterable<$core.String>? sessionIds,
    $core.Iterable<SessionRoster>? rosters,
  }) {
    final result = create();
    if (sessionIds != null) result.sessionIds.addAll(sessionIds);
    if (rosters != null) result.rosters.addAll(rosters);
    return result;
  }

  KeepSessionRostersRequest._();

  factory KeepSessionRostersRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory KeepSessionRostersRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'KeepSessionRostersRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPS(1, _omitFieldNames ? '' : 'sessionIds')
    ..pPM<SessionRoster>(2, _omitFieldNames ? '' : 'rosters',
        subBuilder: SessionRoster.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  KeepSessionRostersRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  KeepSessionRostersRequest copyWith(
          void Function(KeepSessionRostersRequest) updates) =>
      super.copyWith((message) => updates(message as KeepSessionRostersRequest))
          as KeepSessionRostersRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static KeepSessionRostersRequest create() => KeepSessionRostersRequest._();
  @$core.override
  KeepSessionRostersRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static KeepSessionRostersRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<KeepSessionRostersRequest>(create);
  static KeepSessionRostersRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<$core.String> get sessionIds => $_getList(0);

  @$pb.TagNumber(2)
  $pb.PbList<SessionRoster> get rosters => $_getList(1);
}

class KeepSessionRostersResponse extends $pb.GeneratedMessage {
  factory KeepSessionRostersResponse() => create();

  KeepSessionRostersResponse._();

  factory KeepSessionRostersResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory KeepSessionRostersResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'KeepSessionRostersResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  KeepSessionRostersResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  KeepSessionRostersResponse copyWith(
          void Function(KeepSessionRostersResponse) updates) =>
      super.copyWith(
              (message) => updates(message as KeepSessionRostersResponse))
          as KeepSessionRostersResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static KeepSessionRostersResponse create() => KeepSessionRostersResponse._();
  @$core.override
  KeepSessionRostersResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static KeepSessionRostersResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<KeepSessionRostersResponse>(create);
  static KeepSessionRostersResponse? _defaultInstance;
}

/// Everyone but the caller who was ever in a session, in the order they
/// joined. It survives everyone leaving.
class SessionRoster extends $pb.GeneratedMessage {
  factory SessionRoster({
    $core.String? sessionId,
    $core.Iterable<$1.User>? partners,
  }) {
    final result = create();
    if (sessionId != null) result.sessionId = sessionId;
    if (partners != null) result.partners.addAll(partners);
    return result;
  }

  SessionRoster._();

  factory SessionRoster.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SessionRoster.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SessionRoster',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'sessionId')
    ..pPM<$1.User>(2, _omitFieldNames ? '' : 'partners',
        subBuilder: $1.User.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SessionRoster clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SessionRoster copyWith(void Function(SessionRoster) updates) =>
      super.copyWith((message) => updates(message as SessionRoster))
          as SessionRoster;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SessionRoster create() => SessionRoster._();
  @$core.override
  SessionRoster createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SessionRoster getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SessionRoster>(create);
  static SessionRoster? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get sessionId => $_getSZ(0);
  @$pb.TagNumber(1)
  set sessionId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSessionId() => $_has(0);
  @$pb.TagNumber(1)
  void clearSessionId() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<$1.User> get partners => $_getList(1);
}

/// The caller's session as the server knows it: who else is in it. Where
/// each is up to is not here: their workout's events come down the Sync
/// stream (PartnerEvents, account.proto) and the phone folds them. Empty
/// session_id when the caller is in none.
class Session extends $pb.GeneratedMessage {
  factory Session({
    $core.String? sessionId,
    $core.Iterable<SessionMember>? members,
  }) {
    final result = create();
    if (sessionId != null) result.sessionId = sessionId;
    if (members != null) result.members.addAll(members);
    return result;
  }

  Session._();

  factory Session.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory Session.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Session',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'sessionId')
    ..pPM<SessionMember>(2, _omitFieldNames ? '' : 'members',
        subBuilder: SessionMember.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Session clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Session copyWith(void Function(Session) updates) =>
      super.copyWith((message) => updates(message as Session)) as Session;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static Session create() => Session._();
  @$core.override
  Session createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static Session getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<Session>(create);
  static Session? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get sessionId => $_getSZ(0);
  @$pb.TagNumber(1)
  set sessionId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSessionId() => $_has(0);
  @$pb.TagNumber(1)
  void clearSessionId() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<SessionMember> get members => $_getList(1);
}

class SessionMember extends $pb.GeneratedMessage {
  factory SessionMember({
    $1.User? user,
    $fixnum.Int64? joinedAtMs,
    $fixnum.Int64? endedAtMs,
  }) {
    final result = create();
    if (user != null) result.user = user;
    if (joinedAtMs != null) result.joinedAtMs = joinedAtMs;
    if (endedAtMs != null) result.endedAtMs = endedAtMs;
    return result;
  }

  SessionMember._();

  factory SessionMember.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory SessionMember.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SessionMember',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<$1.User>(1, _omitFieldNames ? '' : 'user', subBuilder: $1.User.create)
    ..aInt64(2, _omitFieldNames ? '' : 'joinedAtMs')
    ..aInt64(3, _omitFieldNames ? '' : 'endedAtMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SessionMember clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SessionMember copyWith(void Function(SessionMember) updates) =>
      super.copyWith((message) => updates(message as SessionMember))
          as SessionMember;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SessionMember create() => SessionMember._();
  @$core.override
  SessionMember createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static SessionMember getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SessionMember>(create);
  static SessionMember? _defaultInstance;

  @$pb.TagNumber(1)
  $1.User get user => $_getN(0);
  @$pb.TagNumber(1)
  set user($1.User value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasUser() => $_has(0);
  @$pb.TagNumber(1)
  void clearUser() => $_clearField(1);
  @$pb.TagNumber(1)
  $1.User ensureUser() => $_ensure(0);

  @$pb.TagNumber(2)
  $fixnum.Int64 get joinedAtMs => $_getI64(1);
  @$pb.TagNumber(2)
  set joinedAtMs($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasJoinedAtMs() => $_has(1);
  @$pb.TagNumber(2)
  void clearJoinedAtMs() => $_clearField(2);

  /// When they ended their workout, which took them out of the session; 0
  /// while they're in it. A finished workout stays on show a while.
  @$pb.TagNumber(3)
  $fixnum.Int64 get endedAtMs => $_getI64(2);
  @$pb.TagNumber(3)
  set endedAtMs($fixnum.Int64 value) => $_setInt64(2, value);
  @$pb.TagNumber(3)
  $core.bool hasEndedAtMs() => $_has(2);
  @$pb.TagNumber(3)
  void clearEndedAtMs() => $_clearField(3);
}

/// A session partner's workout as the caller's own core folds it from their
/// events: the workout under way, or the last one to end since they joined.
class ParticipantStatus extends $pb.GeneratedMessage {
  factory ParticipantStatus({
    $1.User? user,
    $core.String? activeWorkoutId,
    $1.Workout? activeWorkout,
    $core.Iterable<$1.ProposedSet>? proposedSets,
    $core.Iterable<$1.CompletedSet>? completedSets,
    $1.ProposedSet? nextUpSet,
    $1.WorkoutStateSnapshot? stateSnapshot,
    $core.Iterable<$core.String>? passedWarmupIds,
    $core.Iterable<$core.String>? firstTimeSetIds,
    $core.Iterable<$1.ExerciseInfo>? exercises,
  }) {
    final result = create();
    if (user != null) result.user = user;
    if (activeWorkoutId != null) result.activeWorkoutId = activeWorkoutId;
    if (activeWorkout != null) result.activeWorkout = activeWorkout;
    if (proposedSets != null) result.proposedSets.addAll(proposedSets);
    if (completedSets != null) result.completedSets.addAll(completedSets);
    if (nextUpSet != null) result.nextUpSet = nextUpSet;
    if (stateSnapshot != null) result.stateSnapshot = stateSnapshot;
    if (passedWarmupIds != null) result.passedWarmupIds.addAll(passedWarmupIds);
    if (firstTimeSetIds != null) result.firstTimeSetIds.addAll(firstTimeSetIds);
    if (exercises != null) result.exercises.addAll(exercises);
    return result;
  }

  ParticipantStatus._();

  factory ParticipantStatus.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory ParticipantStatus.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ParticipantStatus',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<$1.User>(1, _omitFieldNames ? '' : 'user', subBuilder: $1.User.create)
    ..aOS(2, _omitFieldNames ? '' : 'activeWorkoutId')
    ..aOM<$1.Workout>(3, _omitFieldNames ? '' : 'activeWorkout',
        subBuilder: $1.Workout.create)
    ..pPM<$1.ProposedSet>(5, _omitFieldNames ? '' : 'proposedSets',
        subBuilder: $1.ProposedSet.create)
    ..pPM<$1.CompletedSet>(6, _omitFieldNames ? '' : 'completedSets',
        subBuilder: $1.CompletedSet.create)
    ..aOM<$1.ProposedSet>(7, _omitFieldNames ? '' : 'nextUpSet',
        subBuilder: $1.ProposedSet.create)
    ..aOM<$1.WorkoutStateSnapshot>(10, _omitFieldNames ? '' : 'stateSnapshot',
        subBuilder: $1.WorkoutStateSnapshot.create)
    ..pPS(11, _omitFieldNames ? '' : 'passedWarmupIds')
    ..pPS(12, _omitFieldNames ? '' : 'firstTimeSetIds')
    ..pPM<$1.ExerciseInfo>(13, _omitFieldNames ? '' : 'exercises',
        subBuilder: $1.ExerciseInfo.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ParticipantStatus clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ParticipantStatus copyWith(void Function(ParticipantStatus) updates) =>
      super.copyWith((message) => updates(message as ParticipantStatus))
          as ParticipantStatus;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ParticipantStatus create() => ParticipantStatus._();
  @$core.override
  ParticipantStatus createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static ParticipantStatus getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ParticipantStatus>(create);
  static ParticipantStatus? _defaultInstance;

  @$pb.TagNumber(1)
  $1.User get user => $_getN(0);
  @$pb.TagNumber(1)
  set user($1.User value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasUser() => $_has(0);
  @$pb.TagNumber(1)
  void clearUser() => $_clearField(1);
  @$pb.TagNumber(1)
  $1.User ensureUser() => $_ensure(0);

  @$pb.TagNumber(2)
  $core.String get activeWorkoutId => $_getSZ(1);
  @$pb.TagNumber(2)
  set activeWorkoutId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasActiveWorkoutId() => $_has(1);
  @$pb.TagNumber(2)
  void clearActiveWorkoutId() => $_clearField(2);

  @$pb.TagNumber(3)
  $1.Workout get activeWorkout => $_getN(2);
  @$pb.TagNumber(3)
  set activeWorkout($1.Workout value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasActiveWorkout() => $_has(2);
  @$pb.TagNumber(3)
  void clearActiveWorkout() => $_clearField(3);
  @$pb.TagNumber(3)
  $1.Workout ensureActiveWorkout() => $_ensure(2);

  @$pb.TagNumber(5)
  $pb.PbList<$1.ProposedSet> get proposedSets => $_getList(3);

  @$pb.TagNumber(6)
  $pb.PbList<$1.CompletedSet> get completedSets => $_getList(4);

  @$pb.TagNumber(7)
  $1.ProposedSet get nextUpSet => $_getN(5);
  @$pb.TagNumber(7)
  set nextUpSet($1.ProposedSet value) => $_setField(7, value);
  @$pb.TagNumber(7)
  $core.bool hasNextUpSet() => $_has(5);
  @$pb.TagNumber(7)
  void clearNextUpSet() => $_clearField(7);
  @$pb.TagNumber(7)
  $1.ProposedSet ensureNextUpSet() => $_ensure(5);

  /// Their workout's state, exactly as their own phone sees it: lifting,
  /// resting, yapping, ready or all done, with the timestamps the timers run
  /// from.
  @$pb.TagNumber(10)
  $1.WorkoutStateSnapshot get stateSnapshot => $_getN(6);
  @$pb.TagNumber(10)
  set stateSnapshot($1.WorkoutStateSnapshot value) => $_setField(10, value);
  @$pb.TagNumber(10)
  $core.bool hasStateSnapshot() => $_has(6);
  @$pb.TagNumber(10)
  void clearStateSnapshot() => $_clearField(10);
  @$pb.TagNumber(10)
  $1.WorkoutStateSnapshot ensureStateSnapshot() => $_ensure(6);

  /// As GetWorkoutResponse.passed_warmup_ids.
  @$pb.TagNumber(11)
  $pb.PbList<$core.String> get passedWarmupIds => $_getList(7);

  /// As GetWorkoutResponse.first_time_set_ids.
  @$pb.TagNumber(12)
  $pb.PbList<$core.String> get firstTimeSetIds => $_getList(8);

  /// As GetWorkoutResponse.exercises: their lifts as their program defines
  /// them, so a lift of their own has its name here too.
  @$pb.TagNumber(13)
  $pb.PbList<$1.ExerciseInfo> get exercises => $_getList(9);
}

/// A friend of the caller's: someone they have shared a session with.
class TrainingPartner extends $pb.GeneratedMessage {
  factory TrainingPartner({
    $1.User? user,
    $core.int? sessionsTogether,
    $fixnum.Int64? lastTrainedAtMs,
    $core.Iterable<FriendAlert>? alerts,
    $core.Iterable<$core.String>? sharedTemplateIds,
  }) {
    final result = create();
    if (user != null) result.user = user;
    if (sessionsTogether != null) result.sessionsTogether = sessionsTogether;
    if (lastTrainedAtMs != null) result.lastTrainedAtMs = lastTrainedAtMs;
    if (alerts != null) result.alerts.addAll(alerts);
    if (sharedTemplateIds != null)
      result.sharedTemplateIds.addAll(sharedTemplateIds);
    return result;
  }

  TrainingPartner._();

  factory TrainingPartner.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory TrainingPartner.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'TrainingPartner',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<$1.User>(1, _omitFieldNames ? '' : 'user', subBuilder: $1.User.create)
    ..aI(2, _omitFieldNames ? '' : 'sessionsTogether')
    ..aInt64(3, _omitFieldNames ? '' : 'lastTrainedAtMs')
    ..pc<FriendAlert>(6, _omitFieldNames ? '' : 'alerts', $pb.PbFieldType.KE,
        valueOf: FriendAlert.valueOf,
        enumValues: FriendAlert.values,
        defaultEnumValue: FriendAlert.FRIEND_ALERT_UNSPECIFIED)
    ..pPS(7, _omitFieldNames ? '' : 'sharedTemplateIds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TrainingPartner clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TrainingPartner copyWith(void Function(TrainingPartner) updates) =>
      super.copyWith((message) => updates(message as TrainingPartner))
          as TrainingPartner;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static TrainingPartner create() => TrainingPartner._();
  @$core.override
  TrainingPartner createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static TrainingPartner getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<TrainingPartner>(create);
  static TrainingPartner? _defaultInstance;

  @$pb.TagNumber(1)
  $1.User get user => $_getN(0);
  @$pb.TagNumber(1)
  set user($1.User value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasUser() => $_has(0);
  @$pb.TagNumber(1)
  void clearUser() => $_clearField(1);
  @$pb.TagNumber(1)
  $1.User ensureUser() => $_ensure(0);

  @$pb.TagNumber(2)
  $core.int get sessionsTogether => $_getIZ(1);
  @$pb.TagNumber(2)
  set sessionsTogether($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSessionsTogether() => $_has(1);
  @$pb.TagNumber(2)
  void clearSessionsTogether() => $_clearField(2);

  @$pb.TagNumber(3)
  $fixnum.Int64 get lastTrainedAtMs => $_getI64(2);
  @$pb.TagNumber(3)
  set lastTrainedAtMs($fixnum.Int64 value) => $_setInt64(2, value);
  @$pb.TagNumber(3)
  $core.bool hasLastTrainedAtMs() => $_has(2);
  @$pb.TagNumber(3)
  void clearLastTrainedAtMs() => $_clearField(3);

  /// What the caller is told of them.
  @$pb.TagNumber(6)
  $pb.PbList<FriendAlert> get alerts => $_getList(3);

  /// The caller's workouts already shared with them: each goes once.
  @$pb.TagNumber(7)
  $pb.PbList<$core.String> get sharedTemplateIds => $_getList(4);
}

class GetTrainingPartnersRequest extends $pb.GeneratedMessage {
  factory GetTrainingPartnersRequest() => create();

  GetTrainingPartnersRequest._();

  factory GetTrainingPartnersRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetTrainingPartnersRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetTrainingPartnersRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetTrainingPartnersRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetTrainingPartnersRequest copyWith(
          void Function(GetTrainingPartnersRequest) updates) =>
      super.copyWith(
              (message) => updates(message as GetTrainingPartnersRequest))
          as GetTrainingPartnersRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetTrainingPartnersRequest create() => GetTrainingPartnersRequest._();
  @$core.override
  GetTrainingPartnersRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetTrainingPartnersRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetTrainingPartnersRequest>(create);
  static GetTrainingPartnersRequest? _defaultInstance;
}

class GetTrainingPartnersResponse extends $pb.GeneratedMessage {
  factory GetTrainingPartnersResponse({
    $core.Iterable<TrainingPartner>? partners,
  }) {
    final result = create();
    if (partners != null) result.partners.addAll(partners);
    return result;
  }

  GetTrainingPartnersResponse._();

  factory GetTrainingPartnersResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetTrainingPartnersResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetTrainingPartnersResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<TrainingPartner>(1, _omitFieldNames ? '' : 'partners',
        subBuilder: TrainingPartner.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetTrainingPartnersResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetTrainingPartnersResponse copyWith(
          void Function(GetTrainingPartnersResponse) updates) =>
      super.copyWith(
              (message) => updates(message as GetTrainingPartnersResponse))
          as GetTrainingPartnersResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetTrainingPartnersResponse create() =>
      GetTrainingPartnersResponse._();
  @$core.override
  GetTrainingPartnersResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetTrainingPartnersResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetTrainingPartnersResponse>(create);
  static GetTrainingPartnersResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<TrainingPartner> get partners => $_getList(0);
}

class RequestJoinPartnerRequest extends $pb.GeneratedMessage {
  factory RequestJoinPartnerRequest({
    $core.String? partnerUserId,
  }) {
    final result = create();
    if (partnerUserId != null) result.partnerUserId = partnerUserId;
    return result;
  }

  RequestJoinPartnerRequest._();

  factory RequestJoinPartnerRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RequestJoinPartnerRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RequestJoinPartnerRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'partnerUserId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RequestJoinPartnerRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RequestJoinPartnerRequest copyWith(
          void Function(RequestJoinPartnerRequest) updates) =>
      super.copyWith((message) => updates(message as RequestJoinPartnerRequest))
          as RequestJoinPartnerRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RequestJoinPartnerRequest create() => RequestJoinPartnerRequest._();
  @$core.override
  RequestJoinPartnerRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RequestJoinPartnerRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RequestJoinPartnerRequest>(create);
  static RequestJoinPartnerRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get partnerUserId => $_getSZ(0);
  @$pb.TagNumber(1)
  set partnerUserId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasPartnerUserId() => $_has(0);
  @$pb.TagNumber(1)
  void clearPartnerUserId() => $_clearField(1);
}

class RequestJoinPartnerResponse extends $pb.GeneratedMessage {
  factory RequestJoinPartnerResponse({
    $core.String? requestId,
  }) {
    final result = create();
    if (requestId != null) result.requestId = requestId;
    return result;
  }

  RequestJoinPartnerResponse._();

  factory RequestJoinPartnerResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RequestJoinPartnerResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RequestJoinPartnerResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RequestJoinPartnerResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RequestJoinPartnerResponse copyWith(
          void Function(RequestJoinPartnerResponse) updates) =>
      super.copyWith(
              (message) => updates(message as RequestJoinPartnerResponse))
          as RequestJoinPartnerResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RequestJoinPartnerResponse create() => RequestJoinPartnerResponse._();
  @$core.override
  RequestJoinPartnerResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RequestJoinPartnerResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RequestJoinPartnerResponse>(create);
  static RequestJoinPartnerResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => $_clearField(1);
}

/// A pending "train together" request, shown to the recipient.
class JoinRequest extends $pb.GeneratedMessage {
  factory JoinRequest({
    $core.String? requestId,
    $1.User? fromUser,
    $fixnum.Int64? createdAtMs,
  }) {
    final result = create();
    if (requestId != null) result.requestId = requestId;
    if (fromUser != null) result.fromUser = fromUser;
    if (createdAtMs != null) result.createdAtMs = createdAtMs;
    return result;
  }

  JoinRequest._();

  factory JoinRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory JoinRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'JoinRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..aOM<$1.User>(2, _omitFieldNames ? '' : 'fromUser',
        subBuilder: $1.User.create)
    ..aInt64(3, _omitFieldNames ? '' : 'createdAtMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  JoinRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  JoinRequest copyWith(void Function(JoinRequest) updates) =>
      super.copyWith((message) => updates(message as JoinRequest))
          as JoinRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static JoinRequest create() => JoinRequest._();
  @$core.override
  JoinRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static JoinRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<JoinRequest>(create);
  static JoinRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => $_clearField(1);

  @$pb.TagNumber(2)
  $1.User get fromUser => $_getN(1);
  @$pb.TagNumber(2)
  set fromUser($1.User value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasFromUser() => $_has(1);
  @$pb.TagNumber(2)
  void clearFromUser() => $_clearField(2);
  @$pb.TagNumber(2)
  $1.User ensureFromUser() => $_ensure(1);

  @$pb.TagNumber(3)
  $fixnum.Int64 get createdAtMs => $_getI64(2);
  @$pb.TagNumber(3)
  set createdAtMs($fixnum.Int64 value) => $_setInt64(2, value);
  @$pb.TagNumber(3)
  $core.bool hasCreatedAtMs() => $_has(2);
  @$pb.TagNumber(3)
  void clearCreatedAtMs() => $_clearField(3);
}

class GetJoinRequestsRequest extends $pb.GeneratedMessage {
  factory GetJoinRequestsRequest() => create();

  GetJoinRequestsRequest._();

  factory GetJoinRequestsRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetJoinRequestsRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetJoinRequestsRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetJoinRequestsRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetJoinRequestsRequest copyWith(
          void Function(GetJoinRequestsRequest) updates) =>
      super.copyWith((message) => updates(message as GetJoinRequestsRequest))
          as GetJoinRequestsRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetJoinRequestsRequest create() => GetJoinRequestsRequest._();
  @$core.override
  GetJoinRequestsRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetJoinRequestsRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetJoinRequestsRequest>(create);
  static GetJoinRequestsRequest? _defaultInstance;
}

class GetJoinRequestsResponse extends $pb.GeneratedMessage {
  factory GetJoinRequestsResponse({
    $core.Iterable<JoinRequest>? requests,
  }) {
    final result = create();
    if (requests != null) result.requests.addAll(requests);
    return result;
  }

  GetJoinRequestsResponse._();

  factory GetJoinRequestsResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetJoinRequestsResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetJoinRequestsResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<JoinRequest>(1, _omitFieldNames ? '' : 'requests',
        subBuilder: JoinRequest.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetJoinRequestsResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetJoinRequestsResponse copyWith(
          void Function(GetJoinRequestsResponse) updates) =>
      super.copyWith((message) => updates(message as GetJoinRequestsResponse))
          as GetJoinRequestsResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetJoinRequestsResponse create() => GetJoinRequestsResponse._();
  @$core.override
  GetJoinRequestsResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetJoinRequestsResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetJoinRequestsResponse>(create);
  static GetJoinRequestsResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<JoinRequest> get requests => $_getList(0);
}

class RespondJoinRequestRequest extends $pb.GeneratedMessage {
  factory RespondJoinRequestRequest({
    $core.String? requestId,
    $core.bool? accept,
  }) {
    final result = create();
    if (requestId != null) result.requestId = requestId;
    if (accept != null) result.accept = accept;
    return result;
  }

  RespondJoinRequestRequest._();

  factory RespondJoinRequestRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RespondJoinRequestRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RespondJoinRequestRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..aOB(2, _omitFieldNames ? '' : 'accept')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RespondJoinRequestRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RespondJoinRequestRequest copyWith(
          void Function(RespondJoinRequestRequest) updates) =>
      super.copyWith((message) => updates(message as RespondJoinRequestRequest))
          as RespondJoinRequestRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RespondJoinRequestRequest create() => RespondJoinRequestRequest._();
  @$core.override
  RespondJoinRequestRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RespondJoinRequestRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RespondJoinRequestRequest>(create);
  static RespondJoinRequestRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.bool get accept => $_getBF(1);
  @$pb.TagNumber(2)
  set accept($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasAccept() => $_has(1);
  @$pb.TagNumber(2)
  void clearAccept() => $_clearField(2);
}

class RespondJoinRequestResponse extends $pb.GeneratedMessage {
  factory RespondJoinRequestResponse({
    $core.String? sessionId,
  }) {
    final result = create();
    if (sessionId != null) result.sessionId = sessionId;
    return result;
  }

  RespondJoinRequestResponse._();

  factory RespondJoinRequestResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory RespondJoinRequestResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RespondJoinRequestResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'sessionId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RespondJoinRequestResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RespondJoinRequestResponse copyWith(
          void Function(RespondJoinRequestResponse) updates) =>
      super.copyWith(
              (message) => updates(message as RespondJoinRequestResponse))
          as RespondJoinRequestResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RespondJoinRequestResponse create() => RespondJoinRequestResponse._();
  @$core.override
  RespondJoinRequestResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static RespondJoinRequestResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RespondJoinRequestResponse>(create);
  static RespondJoinRequestResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get sessionId => $_getSZ(0);
  @$pb.TagNumber(1)
  set sessionId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSessionId() => $_has(0);
  @$pb.TagNumber(1)
  void clearSessionId() => $_clearField(1);
}

class GetGymBroStatsRequest extends $pb.GeneratedMessage {
  factory GetGymBroStatsRequest({
    $core.Iterable<$core.String>? userIds,
    $core.int? utcOffsetSeconds,
  }) {
    final result = create();
    if (userIds != null) result.userIds.addAll(userIds);
    if (utcOffsetSeconds != null) result.utcOffsetSeconds = utcOffsetSeconds;
    return result;
  }

  GetGymBroStatsRequest._();

  factory GetGymBroStatsRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetGymBroStatsRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetGymBroStatsRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPS(1, _omitFieldNames ? '' : 'userIds')
    ..aI(2, _omitFieldNames ? '' : 'utcOffsetSeconds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetGymBroStatsRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetGymBroStatsRequest copyWith(
          void Function(GetGymBroStatsRequest) updates) =>
      super.copyWith((message) => updates(message as GetGymBroStatsRequest))
          as GetGymBroStatsRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetGymBroStatsRequest create() => GetGymBroStatsRequest._();
  @$core.override
  GetGymBroStatsRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetGymBroStatsRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetGymBroStatsRequest>(create);
  static GetGymBroStatsRequest? _defaultInstance;

  /// Only these gym bros, or the caller (at most 50), each with all their page shows;
  /// none: every one, with what the leaderboard ranks.
  @$pb.TagNumber(1)
  $pb.PbList<$core.String> get userIds => $_getList(0);

  /// The caller's clock, seconds east of UTC: weeks start on its Mondays and
  /// months on its firsts, for everyone.
  @$pb.TagNumber(2)
  $core.int get utcOffsetSeconds => $_getIZ(1);
  @$pb.TagNumber(2)
  set utcOffsetSeconds($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasUtcOffsetSeconds() => $_has(1);
  @$pb.TagNumber(2)
  void clearUtcOffsetSeconds() => $_clearField(2);
}

class GetGymBroStatsResponse extends $pb.GeneratedMessage {
  factory GetGymBroStatsResponse({
    GymStats? mine,
    $core.Iterable<GymBroStats>? bros,
  }) {
    final result = create();
    if (mine != null) result.mine = mine;
    if (bros != null) result.bros.addAll(bros);
    return result;
  }

  GetGymBroStatsResponse._();

  factory GetGymBroStatsResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetGymBroStatsResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetGymBroStatsResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<GymStats>(1, _omitFieldNames ? '' : 'mine',
        subBuilder: GymStats.create)
    ..pPM<GymBroStats>(2, _omitFieldNames ? '' : 'bros',
        subBuilder: GymBroStats.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetGymBroStatsResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetGymBroStatsResponse copyWith(
          void Function(GetGymBroStatsResponse) updates) =>
      super.copyWith((message) => updates(message as GetGymBroStatsResponse))
          as GetGymBroStatsResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetGymBroStatsResponse create() => GetGymBroStatsResponse._();
  @$core.override
  GetGymBroStatsResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetGymBroStatsResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetGymBroStatsResponse>(create);
  static GetGymBroStatsResponse? _defaultInstance;

  /// The caller's own, for the leaderboard; all their own page shows when
  /// they asked for themselves by id.
  @$pb.TagNumber(1)
  GymStats get mine => $_getN(0);
  @$pb.TagNumber(1)
  set mine(GymStats value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasMine() => $_has(0);
  @$pb.TagNumber(1)
  void clearMine() => $_clearField(1);
  @$pb.TagNumber(1)
  GymStats ensureMine() => $_ensure(0);

  /// Those asked for that are the caller's gym bros, most recently trained
  /// with first.
  @$pb.TagNumber(2)
  $pb.PbList<GymBroStats> get bros => $_getList(1);
}

/// A gym bro's page: their training, and the caller's with them.
class GymBroStats extends $pb.GeneratedMessage {
  factory GymBroStats({
    $1.User? user,
    GymStats? stats,
    TogetherStats? together,
    $core.bool? training,
    $core.String? workoutName,
    $core.int? motivateInSeconds,
  }) {
    final result = create();
    if (user != null) result.user = user;
    if (stats != null) result.stats = stats;
    if (together != null) result.together = together;
    if (training != null) result.training = training;
    if (workoutName != null) result.workoutName = workoutName;
    if (motivateInSeconds != null) result.motivateInSeconds = motivateInSeconds;
    return result;
  }

  GymBroStats._();

  factory GymBroStats.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GymBroStats.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GymBroStats',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOM<$1.User>(1, _omitFieldNames ? '' : 'user', subBuilder: $1.User.create)
    ..aOM<GymStats>(2, _omitFieldNames ? '' : 'stats',
        subBuilder: GymStats.create)
    ..aOM<TogetherStats>(3, _omitFieldNames ? '' : 'together',
        subBuilder: TogetherStats.create)
    ..aOB(4, _omitFieldNames ? '' : 'training')
    ..aOS(5, _omitFieldNames ? '' : 'workoutName')
    ..aI(6, _omitFieldNames ? '' : 'motivateInSeconds',
        fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GymBroStats clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GymBroStats copyWith(void Function(GymBroStats) updates) =>
      super.copyWith((message) => updates(message as GymBroStats))
          as GymBroStats;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GymBroStats create() => GymBroStats._();
  @$core.override
  GymBroStats createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GymBroStats getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GymBroStats>(create);
  static GymBroStats? _defaultInstance;

  @$pb.TagNumber(1)
  $1.User get user => $_getN(0);
  @$pb.TagNumber(1)
  set user($1.User value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasUser() => $_has(0);
  @$pb.TagNumber(1)
  void clearUser() => $_clearField(1);
  @$pb.TagNumber(1)
  $1.User ensureUser() => $_ensure(0);

  @$pb.TagNumber(2)
  GymStats get stats => $_getN(1);
  @$pb.TagNumber(2)
  set stats(GymStats value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasStats() => $_has(1);
  @$pb.TagNumber(2)
  void clearStats() => $_clearField(2);
  @$pb.TagNumber(2)
  GymStats ensureStats() => $_ensure(1);

  /// Set when they were asked for by id.
  @$pb.TagNumber(3)
  TogetherStats get together => $_getN(2);
  @$pb.TagNumber(3)
  set together(TogetherStats value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasTogether() => $_has(2);
  @$pb.TagNumber(3)
  void clearTogether() => $_clearField(3);
  @$pb.TagNumber(3)
  TogetherStats ensureTogether() => $_ensure(2);

  /// They are training right now.
  @$pb.TagNumber(4)
  $core.bool get training => $_getBF(3);
  @$pb.TagNumber(4)
  set training($core.bool value) => $_setBool(3, value);
  @$pb.TagNumber(4)
  $core.bool hasTraining() => $_has(3);
  @$pb.TagNumber(4)
  void clearTraining() => $_clearField(4);

  /// What, while they are: the workout's name ("" for one started empty).
  @$pb.TagNumber(5)
  $core.String get workoutName => $_getSZ(4);
  @$pb.TagNumber(5)
  set workoutName($core.String value) => $_setString(4, value);
  @$pb.TagNumber(5)
  $core.bool hasWorkoutName() => $_has(4);
  @$pb.TagNumber(5)
  void clearWorkoutName() => $_clearField(5);

  /// How long until the caller can motivate them again: 0 when they can now.
  @$pb.TagNumber(6)
  $core.int get motivateInSeconds => $_getIZ(5);
  @$pb.TagNumber(6)
  set motivateInSeconds($core.int value) => $_setUnsignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasMotivateInSeconds() => $_has(5);
  @$pb.TagNumber(6)
  void clearMotivateInSeconds() => $_clearField(6);
}

/// One person's training.
class GymStats extends $pb.GeneratedMessage {
  factory GymStats({
    $core.int? gymStreakWeeks,
    $core.int? muscleStreakWeeks,
    $core.double? hugerPercent,
    $core.double? yapPercent,
    $core.bool? warmingUp,
    $fixnum.Int64? firstTrainedAtMs,
    $core.bool? hugerSinceStart,
    $core.int? totalWorkouts,
    $core.int? totalSets,
    $core.int? totalKcal,
    $2.Food? food,
    $core.int? gymDaysThisMonth,
    $core.Iterable<$core.bool>? recentWeeks,
    $core.Iterable<$core.bool>? recentMuscleWeeks,
    $core.Iterable<LiftGain>? lifts,
    $core.Iterable<Achievement>? achievements,
    $fixnum.Int64? liftingMs,
    $fixnum.Int64? restingMs,
    $fixnum.Int64? yappingMs,
    $fixnum.Int64? totalMs,
  }) {
    final result = create();
    if (gymStreakWeeks != null) result.gymStreakWeeks = gymStreakWeeks;
    if (muscleStreakWeeks != null) result.muscleStreakWeeks = muscleStreakWeeks;
    if (hugerPercent != null) result.hugerPercent = hugerPercent;
    if (yapPercent != null) result.yapPercent = yapPercent;
    if (warmingUp != null) result.warmingUp = warmingUp;
    if (firstTrainedAtMs != null) result.firstTrainedAtMs = firstTrainedAtMs;
    if (hugerSinceStart != null) result.hugerSinceStart = hugerSinceStart;
    if (totalWorkouts != null) result.totalWorkouts = totalWorkouts;
    if (totalSets != null) result.totalSets = totalSets;
    if (totalKcal != null) result.totalKcal = totalKcal;
    if (food != null) result.food = food;
    if (gymDaysThisMonth != null) result.gymDaysThisMonth = gymDaysThisMonth;
    if (recentWeeks != null) result.recentWeeks.addAll(recentWeeks);
    if (recentMuscleWeeks != null)
      result.recentMuscleWeeks.addAll(recentMuscleWeeks);
    if (lifts != null) result.lifts.addAll(lifts);
    if (achievements != null) result.achievements.addAll(achievements);
    if (liftingMs != null) result.liftingMs = liftingMs;
    if (restingMs != null) result.restingMs = restingMs;
    if (yappingMs != null) result.yappingMs = yappingMs;
    if (totalMs != null) result.totalMs = totalMs;
    return result;
  }

  GymStats._();

  factory GymStats.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GymStats.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GymStats',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aI(1, _omitFieldNames ? '' : 'gymStreakWeeks')
    ..aI(2, _omitFieldNames ? '' : 'muscleStreakWeeks')
    ..aD(3, _omitFieldNames ? '' : 'hugerPercent',
        fieldType: $pb.PbFieldType.OF)
    ..aD(4, _omitFieldNames ? '' : 'yapPercent', fieldType: $pb.PbFieldType.OF)
    ..aOB(5, _omitFieldNames ? '' : 'warmingUp')
    ..aInt64(6, _omitFieldNames ? '' : 'firstTrainedAtMs')
    ..aOB(7, _omitFieldNames ? '' : 'hugerSinceStart')
    ..aI(8, _omitFieldNames ? '' : 'totalWorkouts')
    ..aI(9, _omitFieldNames ? '' : 'totalSets')
    ..aI(10, _omitFieldNames ? '' : 'totalKcal')
    ..aOM<$2.Food>(11, _omitFieldNames ? '' : 'food',
        subBuilder: $2.Food.create)
    ..aI(12, _omitFieldNames ? '' : 'gymDaysThisMonth')
    ..p<$core.bool>(
        13, _omitFieldNames ? '' : 'recentWeeks', $pb.PbFieldType.KB)
    ..p<$core.bool>(
        14, _omitFieldNames ? '' : 'recentMuscleWeeks', $pb.PbFieldType.KB)
    ..pPM<LiftGain>(15, _omitFieldNames ? '' : 'lifts',
        subBuilder: LiftGain.create)
    ..pPM<Achievement>(16, _omitFieldNames ? '' : 'achievements',
        subBuilder: Achievement.create)
    ..aInt64(17, _omitFieldNames ? '' : 'liftingMs')
    ..aInt64(18, _omitFieldNames ? '' : 'restingMs')
    ..aInt64(19, _omitFieldNames ? '' : 'yappingMs')
    ..aInt64(20, _omitFieldNames ? '' : 'totalMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GymStats clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GymStats copyWith(void Function(GymStats) updates) =>
      super.copyWith((message) => updates(message as GymStats)) as GymStats;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GymStats create() => GymStats._();
  @$core.override
  GymStats createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GymStats getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<GymStats>(create);
  static GymStats? _defaultInstance;

  /// Calendar weeks in a row, Monday first, in which they did as many
  /// workouts as their programme planned a week. This week counts once it is
  /// done; until then the streak runs to last week.
  @$pb.TagNumber(1)
  $core.int get gymStreakWeeks => $_getIZ(0);
  @$pb.TagNumber(1)
  set gymStreakWeeks($core.int value) => $_setSignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasGymStreakWeeks() => $_has(0);
  @$pb.TagNumber(1)
  void clearGymStreakWeeks() => $_clearField(1);

  /// Calendar weeks in a row in which every muscle their programme tracked
  /// got the low end of its weekly band of sets (as the body chart counts
  /// them). This week counts once it has.
  @$pb.TagNumber(2)
  $core.int get muscleStreakWeeks => $_getIZ(1);
  @$pb.TagNumber(2)
  set muscleStreakWeeks($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasMuscleStreakWeeks() => $_has(1);
  @$pb.TagNumber(2)
  void clearMuscleStreakWeeks() => $_clearField(2);

  /// The change in their estimated one-rep maxes, in percent: the middle of
  /// the lifts with a weight done enough at both ends of the last six
  /// months, from where it stood then (or, for a lift newer than that, its
  /// first few sessions) to now. Unset when no lift was.
  @$pb.TagNumber(3)
  $core.double get hugerPercent => $_getN(2);
  @$pb.TagNumber(3)
  set hugerPercent($core.double value) => $_setFloat(2, value);
  @$pb.TagNumber(3)
  $core.bool hasHugerPercent() => $_has(2);
  @$pb.TagNumber(3)
  void clearHugerPercent() => $_clearField(3);

  /// How much longer than prescribed they rest between sets, in percent:
  /// the median over their workouts of the last six months. Unset with
  /// under three such workouts.
  @$pb.TagNumber(4)
  $core.double get yapPercent => $_getN(3);
  @$pb.TagNumber(4)
  set yapPercent($core.double value) => $_setFloat(3, value);
  @$pb.TagNumber(4)
  $core.bool hasYapPercent() => $_has(3);
  @$pb.TagNumber(4)
  void clearYapPercent() => $_clearField(4);

  /// Under four weeks since their first workout (or none yet): too soon to
  /// be ranked.
  @$pb.TagNumber(5)
  $core.bool get warmingUp => $_getBF(4);
  @$pb.TagNumber(5)
  set warmingUp($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasWarmingUp() => $_has(4);
  @$pb.TagNumber(5)
  void clearWarmingUp() => $_clearField(5);

  /// When their first workout started; 0 before it.
  @$pb.TagNumber(6)
  $fixnum.Int64 get firstTrainedAtMs => $_getI64(5);
  @$pb.TagNumber(6)
  set firstTrainedAtMs($fixnum.Int64 value) => $_setInt64(5, value);
  @$pb.TagNumber(6)
  $core.bool hasFirstTrainedAtMs() => $_has(5);
  @$pb.TagNumber(6)
  void clearFirstTrainedAtMs() => $_clearField(6);

  /// They started under six months ago: huger_percent and the lifts are
  /// since then.
  @$pb.TagNumber(7)
  $core.bool get hugerSinceStart => $_getBF(6);
  @$pb.TagNumber(7)
  set hugerSinceStart($core.bool value) => $_setBool(6, value);
  @$pb.TagNumber(7)
  $core.bool hasHugerSinceStart() => $_has(6);
  @$pb.TagNumber(7)
  void clearHugerSinceStart() => $_clearField(7);

  /// Workouts and working sets done, ever, and the calories every finished
  /// workout burned, with the food they count them in.
  @$pb.TagNumber(8)
  $core.int get totalWorkouts => $_getIZ(7);
  @$pb.TagNumber(8)
  set totalWorkouts($core.int value) => $_setSignedInt32(7, value);
  @$pb.TagNumber(8)
  $core.bool hasTotalWorkouts() => $_has(7);
  @$pb.TagNumber(8)
  void clearTotalWorkouts() => $_clearField(8);

  @$pb.TagNumber(9)
  $core.int get totalSets => $_getIZ(8);
  @$pb.TagNumber(9)
  set totalSets($core.int value) => $_setSignedInt32(8, value);
  @$pb.TagNumber(9)
  $core.bool hasTotalSets() => $_has(8);
  @$pb.TagNumber(9)
  void clearTotalSets() => $_clearField(9);

  @$pb.TagNumber(10)
  $core.int get totalKcal => $_getIZ(9);
  @$pb.TagNumber(10)
  set totalKcal($core.int value) => $_setSignedInt32(9, value);
  @$pb.TagNumber(10)
  $core.bool hasTotalKcal() => $_has(9);
  @$pb.TagNumber(10)
  void clearTotalKcal() => $_clearField(10);

  @$pb.TagNumber(11)
  $2.Food get food => $_getN(10);
  @$pb.TagNumber(11)
  set food($2.Food value) => $_setField(11, value);
  @$pb.TagNumber(11)
  $core.bool hasFood() => $_has(10);
  @$pb.TagNumber(11)
  void clearFood() => $_clearField(11);
  @$pb.TagNumber(11)
  $2.Food ensureFood() => $_ensure(10);

  /// Days of this calendar month they trained on.
  @$pb.TagNumber(12)
  $core.int get gymDaysThisMonth => $_getIZ(11);
  @$pb.TagNumber(12)
  set gymDaysThisMonth($core.int value) => $_setSignedInt32(11, value);
  @$pb.TagNumber(12)
  $core.bool hasGymDaysThisMonth() => $_has(11);
  @$pb.TagNumber(12)
  void clearGymDaysThisMonth() => $_clearField(12);

  /// The last ten weeks, oldest first and this one last: whether each
  /// counted for the gym streak, and for the muscle streak.
  @$pb.TagNumber(13)
  $pb.PbList<$core.bool> get recentWeeks => $_getList(12);

  @$pb.TagNumber(14)
  $pb.PbList<$core.bool> get recentMuscleWeeks => $_getList(13);

  /// Their most done lifts of the last six months, most done first.
  @$pb.TagNumber(15)
  $pb.PbList<LiftGain> get lifts => $_getList(14);

  /// Every achievement there is, those earned first, latest first. A secret
  /// one not earned has no key.
  @$pb.TagNumber(16)
  $pb.PbList<Achievement> get achievements => $_getList(15);

  /// How long they lifted, rested and yapped over every finished workout.
  @$pb.TagNumber(17)
  $fixnum.Int64 get liftingMs => $_getI64(16);
  @$pb.TagNumber(17)
  set liftingMs($fixnum.Int64 value) => $_setInt64(16, value);
  @$pb.TagNumber(17)
  $core.bool hasLiftingMs() => $_has(16);
  @$pb.TagNumber(17)
  void clearLiftingMs() => $_clearField(17);

  @$pb.TagNumber(18)
  $fixnum.Int64 get restingMs => $_getI64(17);
  @$pb.TagNumber(18)
  set restingMs($fixnum.Int64 value) => $_setInt64(17, value);
  @$pb.TagNumber(18)
  $core.bool hasRestingMs() => $_has(17);
  @$pb.TagNumber(18)
  void clearRestingMs() => $_clearField(18);

  @$pb.TagNumber(19)
  $fixnum.Int64 get yappingMs => $_getI64(18);
  @$pb.TagNumber(19)
  set yappingMs($fixnum.Int64 value) => $_setInt64(18, value);
  @$pb.TagNumber(19)
  $core.bool hasYappingMs() => $_has(18);
  @$pb.TagNumber(19)
  void clearYappingMs() => $_clearField(19);

  /// How long those workouts took, start to end: more than the three, which
  /// leave out the time before the first set and after the last.
  @$pb.TagNumber(20)
  $fixnum.Int64 get totalMs => $_getI64(19);
  @$pb.TagNumber(20)
  set totalMs($fixnum.Int64 value) => $_setInt64(19, value);
  @$pb.TagNumber(20)
  $core.bool hasTotalMs() => $_has(19);
  @$pb.TagNumber(20)
  void clearTotalMs() => $_clearField(20);
}

/// Something earned by training: a weight plate of its own on their page.
class Achievement extends $pb.GeneratedMessage {
  factory Achievement({
    $core.String? key,
    $fixnum.Int64? earnedAtMs,
    $core.int? have,
    $core.int? need,
    $core.String? workoutId,
  }) {
    final result = create();
    if (key != null) result.key = key;
    if (earnedAtMs != null) result.earnedAtMs = earnedAtMs;
    if (have != null) result.have = have;
    if (need != null) result.need = need;
    if (workoutId != null) result.workoutId = workoutId;
    return result;
  }

  Achievement._();

  factory Achievement.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory Achievement.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Achievement',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'key')
    ..aInt64(2, _omitFieldNames ? '' : 'earnedAtMs')
    ..aI(3, _omitFieldNames ? '' : 'have')
    ..aI(4, _omitFieldNames ? '' : 'need')
    ..aOS(5, _omitFieldNames ? '' : 'workoutId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Achievement clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Achievement copyWith(void Function(Achievement) updates) =>
      super.copyWith((message) => updates(message as Achievement))
          as Achievement;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static Achievement create() => Achievement._();
  @$core.override
  Achievement createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static Achievement getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Achievement>(create);
  static Achievement? _defaultInstance;

  /// Its name for good: the app's words and its plate's look go by it.
  @$pb.TagNumber(1)
  $core.String get key => $_getSZ(0);
  @$pb.TagNumber(1)
  set key($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasKey() => $_has(0);
  @$pb.TagNumber(1)
  void clearKey() => $_clearField(1);

  /// When the workout (or week) that earned it was; 0 until then.
  @$pb.TagNumber(2)
  $fixnum.Int64 get earnedAtMs => $_getI64(1);
  @$pb.TagNumber(2)
  set earnedAtMs($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasEarnedAtMs() => $_has(1);
  @$pb.TagNumber(2)
  void clearEarnedAtMs() => $_clearField(2);

  /// How far along it is, of how much; both 0 for one that just happens.
  @$pb.TagNumber(3)
  $core.int get have => $_getIZ(2);
  @$pb.TagNumber(3)
  set have($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasHave() => $_has(2);
  @$pb.TagNumber(3)
  void clearHave() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get need => $_getIZ(3);
  @$pb.TagNumber(4)
  set need($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasNeed() => $_has(3);
  @$pb.TagNumber(4)
  void clearNeed() => $_clearField(4);

  /// The workout that earned it; "" for one earned outside a workout.
  @$pb.TagNumber(5)
  $core.String get workoutId => $_getSZ(4);
  @$pb.TagNumber(5)
  set workoutId($core.String value) => $_setString(4, value);
  @$pb.TagNumber(5)
  $core.bool hasWorkoutId() => $_has(4);
  @$pb.TagNumber(5)
  void clearWorkoutId() => $_clearField(5);
}

class GetAchievementsWonRequest extends $pb.GeneratedMessage {
  factory GetAchievementsWonRequest({
    $core.String? workoutId,
    AppMoment? moment,
    $core.int? utcOffsetSeconds,
  }) {
    final result = create();
    if (workoutId != null) result.workoutId = workoutId;
    if (moment != null) result.moment = moment;
    if (utcOffsetSeconds != null) result.utcOffsetSeconds = utcOffsetSeconds;
    return result;
  }

  GetAchievementsWonRequest._();

  factory GetAchievementsWonRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetAchievementsWonRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetAchievementsWonRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'workoutId')
    ..aE<AppMoment>(2, _omitFieldNames ? '' : 'moment',
        enumValues: AppMoment.values)
    ..aI(3, _omitFieldNames ? '' : 'utcOffsetSeconds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetAchievementsWonRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetAchievementsWonRequest copyWith(
          void Function(GetAchievementsWonRequest) updates) =>
      super.copyWith((message) => updates(message as GetAchievementsWonRequest))
          as GetAchievementsWonRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetAchievementsWonRequest create() => GetAchievementsWonRequest._();
  @$core.override
  GetAchievementsWonRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetAchievementsWonRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetAchievementsWonRequest>(create);
  static GetAchievementsWonRequest? _defaultInstance;

  /// One of the two: a workout of the caller's that has ended,
  @$pb.TagNumber(1)
  $core.String get workoutId => $_getSZ(0);
  @$pb.TagNumber(1)
  set workoutId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkoutId() => $_clearField(1);

  /// or what they just did, which is kept and counted.
  @$pb.TagNumber(2)
  AppMoment get moment => $_getN(1);
  @$pb.TagNumber(2)
  set moment(AppMoment value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasMoment() => $_has(1);
  @$pb.TagNumber(2)
  void clearMoment() => $_clearField(2);

  /// The caller's clock, seconds east of UTC, for weeks.
  @$pb.TagNumber(3)
  $core.int get utcOffsetSeconds => $_getIZ(2);
  @$pb.TagNumber(3)
  set utcOffsetSeconds($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasUtcOffsetSeconds() => $_has(2);
  @$pb.TagNumber(3)
  void clearUtcOffsetSeconds() => $_clearField(3);
}

class GetAchievementsWonResponse extends $pb.GeneratedMessage {
  factory GetAchievementsWonResponse({
    $core.Iterable<Achievement>? achievements,
  }) {
    final result = create();
    if (achievements != null) result.achievements.addAll(achievements);
    return result;
  }

  GetAchievementsWonResponse._();

  factory GetAchievementsWonResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetAchievementsWonResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetAchievementsWonResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..pPM<Achievement>(1, _omitFieldNames ? '' : 'achievements',
        subBuilder: Achievement.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetAchievementsWonResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetAchievementsWonResponse copyWith(
          void Function(GetAchievementsWonResponse) updates) =>
      super.copyWith(
              (message) => updates(message as GetAchievementsWonResponse))
          as GetAchievementsWonResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetAchievementsWonResponse create() => GetAchievementsWonResponse._();
  @$core.override
  GetAchievementsWonResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetAchievementsWonResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetAchievementsWonResponse>(create);
  static GetAchievementsWonResponse? _defaultInstance;

  /// What that earned, if anything.
  @$pb.TagNumber(1)
  $pb.PbList<Achievement> get achievements => $_getList(0);
}

/// A person's year (or any stretch) of training, for the pages that look back
/// on it. Asked of the phone's own core: no server call has it.
class GetYearRequest extends $pb.GeneratedMessage {
  factory GetYearRequest({
    $fixnum.Int64? fromMs,
    $fixnum.Int64? toMs,
    $core.int? utcOffsetSeconds,
  }) {
    final result = create();
    if (fromMs != null) result.fromMs = fromMs;
    if (toMs != null) result.toMs = toMs;
    if (utcOffsetSeconds != null) result.utcOffsetSeconds = utcOffsetSeconds;
    return result;
  }

  GetYearRequest._();

  factory GetYearRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetYearRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetYearRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aInt64(1, _omitFieldNames ? '' : 'fromMs')
    ..aInt64(2, _omitFieldNames ? '' : 'toMs')
    ..aI(3, _omitFieldNames ? '' : 'utcOffsetSeconds')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetYearRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetYearRequest copyWith(void Function(GetYearRequest) updates) =>
      super.copyWith((message) => updates(message as GetYearRequest))
          as GetYearRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetYearRequest create() => GetYearRequest._();
  @$core.override
  GetYearRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetYearRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetYearRequest>(create);
  static GetYearRequest? _defaultInstance;

  /// The workouts started from `from_ms` until before `to_ms` (unix ms).
  @$pb.TagNumber(1)
  $fixnum.Int64 get fromMs => $_getI64(0);
  @$pb.TagNumber(1)
  set fromMs($fixnum.Int64 value) => $_setInt64(0, value);
  @$pb.TagNumber(1)
  $core.bool hasFromMs() => $_has(0);
  @$pb.TagNumber(1)
  void clearFromMs() => $_clearField(1);

  @$pb.TagNumber(2)
  $fixnum.Int64 get toMs => $_getI64(1);
  @$pb.TagNumber(2)
  set toMs($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasToMs() => $_has(1);
  @$pb.TagNumber(2)
  void clearToMs() => $_clearField(2);

  /// The caller's clock, seconds east of UTC, for achievements' weeks.
  @$pb.TagNumber(3)
  $core.int get utcOffsetSeconds => $_getIZ(2);
  @$pb.TagNumber(3)
  set utcOffsetSeconds($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasUtcOffsetSeconds() => $_has(2);
  @$pb.TagNumber(3)
  void clearUtcOffsetSeconds() => $_clearField(3);
}

/// Weights are pounds. What there was too little training to say is unset, 0
/// or empty.
class GetYearResponse extends $pb.GeneratedMessage {
  factory GetYearResponse({
    $core.Iterable<$fixnum.Int64>? startedAtMs,
    $core.int? sets,
    $core.double? volume,
    $fixnum.Int64? gymMs,
    $fixnum.Int64? liftingMs,
    $fixnum.Int64? yappedMs,
    $fixnum.Int64? longestRestMs,
    $fixnum.Int64? longestRestAtMs,
    YearLift? mostDone,
    YearGrowth? grew,
    $core.Iterable<YearSet>? bests,
    $core.Iterable<$core.String>? sessionIds,
    $core.Iterable<Achievement>? achievements,
  }) {
    final result = create();
    if (startedAtMs != null) result.startedAtMs.addAll(startedAtMs);
    if (sets != null) result.sets = sets;
    if (volume != null) result.volume = volume;
    if (gymMs != null) result.gymMs = gymMs;
    if (liftingMs != null) result.liftingMs = liftingMs;
    if (yappedMs != null) result.yappedMs = yappedMs;
    if (longestRestMs != null) result.longestRestMs = longestRestMs;
    if (longestRestAtMs != null) result.longestRestAtMs = longestRestAtMs;
    if (mostDone != null) result.mostDone = mostDone;
    if (grew != null) result.grew = grew;
    if (bests != null) result.bests.addAll(bests);
    if (sessionIds != null) result.sessionIds.addAll(sessionIds);
    if (achievements != null) result.achievements.addAll(achievements);
    return result;
  }

  GetYearResponse._();

  factory GetYearResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory GetYearResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GetYearResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..p<$fixnum.Int64>(
        1, _omitFieldNames ? '' : 'startedAtMs', $pb.PbFieldType.K6)
    ..aI(2, _omitFieldNames ? '' : 'sets')
    ..aD(3, _omitFieldNames ? '' : 'volume')
    ..aInt64(4, _omitFieldNames ? '' : 'gymMs')
    ..aInt64(5, _omitFieldNames ? '' : 'liftingMs')
    ..aInt64(6, _omitFieldNames ? '' : 'yappedMs')
    ..aInt64(7, _omitFieldNames ? '' : 'longestRestMs')
    ..aInt64(8, _omitFieldNames ? '' : 'longestRestAtMs')
    ..aOM<YearLift>(9, _omitFieldNames ? '' : 'mostDone',
        subBuilder: YearLift.create)
    ..aOM<YearGrowth>(10, _omitFieldNames ? '' : 'grew',
        subBuilder: YearGrowth.create)
    ..pPM<YearSet>(11, _omitFieldNames ? '' : 'bests',
        subBuilder: YearSet.create)
    ..pPS(12, _omitFieldNames ? '' : 'sessionIds')
    ..pPM<Achievement>(13, _omitFieldNames ? '' : 'achievements',
        subBuilder: Achievement.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetYearResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GetYearResponse copyWith(void Function(GetYearResponse) updates) =>
      super.copyWith((message) => updates(message as GetYearResponse))
          as GetYearResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GetYearResponse create() => GetYearResponse._();
  @$core.override
  GetYearResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static GetYearResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<GetYearResponse>(create);
  static GetYearResponse? _defaultInstance;

  /// When each finished workout with a set done started, oldest first.
  @$pb.TagNumber(1)
  $pb.PbList<$fixnum.Int64> get startedAtMs => $_getList(0);

  /// Every set done, warmups too, and what they weighed in all.
  @$pb.TagNumber(2)
  $core.int get sets => $_getIZ(1);
  @$pb.TagNumber(2)
  set sets($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSets() => $_has(1);
  @$pb.TagNumber(2)
  void clearSets() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.double get volume => $_getN(2);
  @$pb.TagNumber(3)
  set volume($core.double value) => $_setDouble(2, value);
  @$pb.TagNumber(3)
  $core.bool hasVolume() => $_has(2);
  @$pb.TagNumber(3)
  void clearVolume() => $_clearField(3);

  /// From each workout's first set to its last, leaving out any gap of an
  /// hour or more (they went home), and how much of it was lifting.
  @$pb.TagNumber(4)
  $fixnum.Int64 get gymMs => $_getI64(3);
  @$pb.TagNumber(4)
  set gymMs($fixnum.Int64 value) => $_setInt64(3, value);
  @$pb.TagNumber(4)
  $core.bool hasGymMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearGymMs() => $_clearField(4);

  @$pb.TagNumber(5)
  $fixnum.Int64 get liftingMs => $_getI64(4);
  @$pb.TagNumber(5)
  set liftingMs($fixnum.Int64 value) => $_setInt64(4, value);
  @$pb.TagNumber(5)
  $core.bool hasLiftingMs() => $_has(4);
  @$pb.TagNumber(5)
  void clearLiftingMs() => $_clearField(5);

  /// Rest past what was prescribed, and the longest one rest ran (all of
  /// it), with when it began.
  @$pb.TagNumber(6)
  $fixnum.Int64 get yappedMs => $_getI64(5);
  @$pb.TagNumber(6)
  set yappedMs($fixnum.Int64 value) => $_setInt64(5, value);
  @$pb.TagNumber(6)
  $core.bool hasYappedMs() => $_has(5);
  @$pb.TagNumber(6)
  void clearYappedMs() => $_clearField(6);

  @$pb.TagNumber(7)
  $fixnum.Int64 get longestRestMs => $_getI64(6);
  @$pb.TagNumber(7)
  set longestRestMs($fixnum.Int64 value) => $_setInt64(6, value);
  @$pb.TagNumber(7)
  $core.bool hasLongestRestMs() => $_has(6);
  @$pb.TagNumber(7)
  void clearLongestRestMs() => $_clearField(7);

  @$pb.TagNumber(8)
  $fixnum.Int64 get longestRestAtMs => $_getI64(7);
  @$pb.TagNumber(8)
  set longestRestAtMs($fixnum.Int64 value) => $_setInt64(7, value);
  @$pb.TagNumber(8)
  $core.bool hasLongestRestAtMs() => $_has(7);
  @$pb.TagNumber(8)
  void clearLongestRestAtMs() => $_clearField(8);

  /// The lift done in the most workouts, and in how many.
  @$pb.TagNumber(9)
  YearLift get mostDone => $_getN(8);
  @$pb.TagNumber(9)
  set mostDone(YearLift value) => $_setField(9, value);
  @$pb.TagNumber(9)
  $core.bool hasMostDone() => $_has(8);
  @$pb.TagNumber(9)
  void clearMostDone() => $_clearField(9);
  @$pb.TagNumber(9)
  YearLift ensureMostDone() => $_ensure(8);

  /// The lift with a weight whose estimated max grew the most.
  @$pb.TagNumber(10)
  YearGrowth get grew => $_getN(9);
  @$pb.TagNumber(10)
  set grew(YearGrowth value) => $_setField(10, value);
  @$pb.TagNumber(10)
  $core.bool hasGrew() => $_has(9);
  @$pb.TagNumber(10)
  void clearGrew() => $_clearField(10);
  @$pb.TagNumber(10)
  YearGrowth ensureGrew() => $_ensure(9);

  /// The heaviest set of each lift with a weight, most done first.
  @$pb.TagNumber(11)
  $pb.PbList<YearSet> get bests => $_getList(10);

  /// The sessions their workouts were in, each once.
  @$pb.TagNumber(12)
  $pb.PbList<$core.String> get sessionIds => $_getList(11);

  /// Achievements earned then, latest first, as far as the phone knows (not
  /// what takes others or a release).
  @$pb.TagNumber(13)
  $pb.PbList<Achievement> get achievements => $_getList(12);
}

class YearLift extends $pb.GeneratedMessage {
  factory YearLift({
    $core.String? exercise,
    $core.String? name,
    $core.int? workouts,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    if (name != null) result.name = name;
    if (workouts != null) result.workouts = workouts;
    return result;
  }

  YearLift._();

  factory YearLift.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory YearLift.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'YearLift',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'exercise')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aI(3, _omitFieldNames ? '' : 'workouts')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  YearLift clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  YearLift copyWith(void Function(YearLift) updates) =>
      super.copyWith((message) => updates(message as YearLift)) as YearLift;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static YearLift create() => YearLift._();
  @$core.override
  YearLift createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static YearLift getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<YearLift>(create);
  static YearLift? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get exercise => $_getSZ(0);
  @$pb.TagNumber(1)
  set exercise($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasExercise() => $_has(0);
  @$pb.TagNumber(1)
  void clearExercise() => $_clearField(1);

  /// As their programme names it.
  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get workouts => $_getIZ(2);
  @$pb.TagNumber(3)
  set workouts($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasWorkouts() => $_has(2);
  @$pb.TagNumber(3)
  void clearWorkouts() => $_clearField(3);
}

class YearSet extends $pb.GeneratedMessage {
  factory YearSet({
    $core.String? exercise,
    $core.String? name,
    $core.double? weight,
    $core.int? reps,
    $fixnum.Int64? atMs,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    if (name != null) result.name = name;
    if (weight != null) result.weight = weight;
    if (reps != null) result.reps = reps;
    if (atMs != null) result.atMs = atMs;
    return result;
  }

  YearSet._();

  factory YearSet.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory YearSet.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'YearSet',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'exercise')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aD(3, _omitFieldNames ? '' : 'weight')
    ..aI(4, _omitFieldNames ? '' : 'reps')
    ..aInt64(5, _omitFieldNames ? '' : 'atMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  YearSet clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  YearSet copyWith(void Function(YearSet) updates) =>
      super.copyWith((message) => updates(message as YearSet)) as YearSet;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static YearSet create() => YearSet._();
  @$core.override
  YearSet createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static YearSet getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<YearSet>(create);
  static YearSet? _defaultInstance;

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
  $core.double get weight => $_getN(2);
  @$pb.TagNumber(3)
  set weight($core.double value) => $_setDouble(2, value);
  @$pb.TagNumber(3)
  $core.bool hasWeight() => $_has(2);
  @$pb.TagNumber(3)
  void clearWeight() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get reps => $_getIZ(3);
  @$pb.TagNumber(4)
  set reps($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasReps() => $_has(3);
  @$pb.TagNumber(4)
  void clearReps() => $_clearField(4);

  /// When its workout started.
  @$pb.TagNumber(5)
  $fixnum.Int64 get atMs => $_getI64(4);
  @$pb.TagNumber(5)
  set atMs($fixnum.Int64 value) => $_setInt64(4, value);
  @$pb.TagNumber(5)
  $core.bool hasAtMs() => $_has(4);
  @$pb.TagNumber(5)
  void clearAtMs() => $_clearField(5);
}

class YearGrowth extends $pb.GeneratedMessage {
  factory YearGrowth({
    $core.double? percent,
    YearSet? from,
    YearSet? to,
    $core.Iterable<$core.double>? weights,
    $core.int? newBests,
  }) {
    final result = create();
    if (percent != null) result.percent = percent;
    if (from != null) result.from = from;
    if (to != null) result.to = to;
    if (weights != null) result.weights.addAll(weights);
    if (newBests != null) result.newBests = newBests;
    return result;
  }

  YearGrowth._();

  factory YearGrowth.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory YearGrowth.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'YearGrowth',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aD(1, _omitFieldNames ? '' : 'percent', fieldType: $pb.PbFieldType.OF)
    ..aOM<YearSet>(2, _omitFieldNames ? '' : 'from', subBuilder: YearSet.create)
    ..aOM<YearSet>(3, _omitFieldNames ? '' : 'to', subBuilder: YearSet.create)
    ..p<$core.double>(4, _omitFieldNames ? '' : 'weights', $pb.PbFieldType.KD)
    ..aI(5, _omitFieldNames ? '' : 'newBests')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  YearGrowth clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  YearGrowth copyWith(void Function(YearGrowth) updates) =>
      super.copyWith((message) => updates(message as YearGrowth)) as YearGrowth;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static YearGrowth create() => YearGrowth._();
  @$core.override
  YearGrowth createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static YearGrowth getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<YearGrowth>(create);
  static YearGrowth? _defaultInstance;

  /// The estimated max's change, and the top set of the session at each end.
  @$pb.TagNumber(1)
  $core.double get percent => $_getN(0);
  @$pb.TagNumber(1)
  set percent($core.double value) => $_setFloat(0, value);
  @$pb.TagNumber(1)
  $core.bool hasPercent() => $_has(0);
  @$pb.TagNumber(1)
  void clearPercent() => $_clearField(1);

  @$pb.TagNumber(2)
  YearSet get from => $_getN(1);
  @$pb.TagNumber(2)
  set from(YearSet value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasFrom() => $_has(1);
  @$pb.TagNumber(2)
  void clearFrom() => $_clearField(2);
  @$pb.TagNumber(2)
  YearSet ensureFrom() => $_ensure(1);

  @$pb.TagNumber(3)
  YearSet get to => $_getN(2);
  @$pb.TagNumber(3)
  set to(YearSet value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasTo() => $_has(2);
  @$pb.TagNumber(3)
  void clearTo() => $_clearField(3);
  @$pb.TagNumber(3)
  YearSet ensureTo() => $_ensure(2);

  /// The top set's weight in each session from the one to the other.
  @$pb.TagNumber(4)
  $pb.PbList<$core.double> get weights => $_getList(3);

  /// How many times it set a new best on the way.
  @$pb.TagNumber(5)
  $core.int get newBests => $_getIZ(4);
  @$pb.TagNumber(5)
  set newBests($core.int value) => $_setSignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasNewBests() => $_has(4);
  @$pb.TagNumber(5)
  void clearNewBests() => $_clearField(5);
}

/// How much huger one lift got: its estimated one-rep max's change.
class LiftGain extends $pb.GeneratedMessage {
  factory LiftGain({
    $core.String? exercise,
    $core.String? name,
    $core.double? percent,
    $core.double? fromMax,
    $core.double? max,
    $core.bool? bodyweight,
    $1.Measure? measure,
    $core.Iterable<$core.double>? trend,
  }) {
    final result = create();
    if (exercise != null) result.exercise = exercise;
    if (name != null) result.name = name;
    if (percent != null) result.percent = percent;
    if (fromMax != null) result.fromMax = fromMax;
    if (max != null) result.max = max;
    if (bodyweight != null) result.bodyweight = bodyweight;
    if (measure != null) result.measure = measure;
    if (trend != null) result.trend.addAll(trend);
    return result;
  }

  LiftGain._();

  factory LiftGain.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory LiftGain.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'LiftGain',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'exercise')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aD(3, _omitFieldNames ? '' : 'percent', fieldType: $pb.PbFieldType.OF)
    ..aD(4, _omitFieldNames ? '' : 'fromMax', fieldType: $pb.PbFieldType.OF)
    ..aD(5, _omitFieldNames ? '' : 'max', fieldType: $pb.PbFieldType.OF)
    ..aOB(6, _omitFieldNames ? '' : 'bodyweight')
    ..aE<$1.Measure>(7, _omitFieldNames ? '' : 'measure',
        enumValues: $1.Measure.values)
    ..p<$core.double>(8, _omitFieldNames ? '' : 'trend', $pb.PbFieldType.KF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiftGain clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  LiftGain copyWith(void Function(LiftGain) updates) =>
      super.copyWith((message) => updates(message as LiftGain)) as LiftGain;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static LiftGain create() => LiftGain._();
  @$core.override
  LiftGain createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static LiftGain getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<LiftGain>(create);
  static LiftGain? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get exercise => $_getSZ(0);
  @$pb.TagNumber(1)
  set exercise($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasExercise() => $_has(0);
  @$pb.TagNumber(1)
  void clearExercise() => $_clearField(1);

  /// As their programme names it.
  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.double get percent => $_getN(2);
  @$pb.TagNumber(3)
  set percent($core.double value) => $_setFloat(2, value);
  @$pb.TagNumber(3)
  $core.bool hasPercent() => $_has(2);
  @$pb.TagNumber(3)
  void clearPercent() => $_clearField(3);

  /// The two maxes the percent is between, each the middle of a few
  /// sessions: pounds, or for a lift without weight its reps, seconds or
  /// metres (`measure`, `bodyweight`).
  @$pb.TagNumber(4)
  $core.double get fromMax => $_getN(3);
  @$pb.TagNumber(4)
  set fromMax($core.double value) => $_setFloat(3, value);
  @$pb.TagNumber(4)
  $core.bool hasFromMax() => $_has(3);
  @$pb.TagNumber(4)
  void clearFromMax() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.double get max => $_getN(4);
  @$pb.TagNumber(5)
  set max($core.double value) => $_setFloat(4, value);
  @$pb.TagNumber(5)
  $core.bool hasMax() => $_has(4);
  @$pb.TagNumber(5)
  void clearMax() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.bool get bodyweight => $_getBF(5);
  @$pb.TagNumber(6)
  set bodyweight($core.bool value) => $_setBool(5, value);
  @$pb.TagNumber(6)
  $core.bool hasBodyweight() => $_has(5);
  @$pb.TagNumber(6)
  void clearBodyweight() => $_clearField(6);

  @$pb.TagNumber(7)
  $1.Measure get measure => $_getN(6);
  @$pb.TagNumber(7)
  set measure($1.Measure value) => $_setField(7, value);
  @$pb.TagNumber(7)
  $core.bool hasMeasure() => $_has(6);
  @$pb.TagNumber(7)
  void clearMeasure() => $_clearField(7);

  /// The max each session from the one to the other showed, oldest first.
  @$pb.TagNumber(8)
  $pb.PbList<$core.double> get trend => $_getList(7);
}

/// The caller and one gym bro, and what each does with the other there.
class TogetherStats extends $pb.GeneratedMessage {
  factory TogetherStats({
    $core.int? workouts,
    TogetherSide? mine,
    TogetherSide? theirs,
  }) {
    final result = create();
    if (workouts != null) result.workouts = workouts;
    if (mine != null) result.mine = mine;
    if (theirs != null) result.theirs = theirs;
    return result;
  }

  TogetherStats._();

  factory TogetherStats.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory TogetherStats.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'TogetherStats',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aI(1, _omitFieldNames ? '' : 'workouts')
    ..aOM<TogetherSide>(2, _omitFieldNames ? '' : 'mine',
        subBuilder: TogetherSide.create)
    ..aOM<TogetherSide>(3, _omitFieldNames ? '' : 'theirs',
        subBuilder: TogetherSide.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TogetherStats clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TogetherStats copyWith(void Function(TogetherStats) updates) =>
      super.copyWith((message) => updates(message as TogetherStats))
          as TogetherStats;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static TogetherStats create() => TogetherStats._();
  @$core.override
  TogetherStats createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static TogetherStats getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<TogetherStats>(create);
  static TogetherStats? _defaultInstance;

  /// The caller's finished workouts with them.
  @$pb.TagNumber(1)
  $core.int get workouts => $_getIZ(0);
  @$pb.TagNumber(1)
  set workouts($core.int value) => $_setSignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWorkouts() => $_has(0);
  @$pb.TagNumber(1)
  void clearWorkouts() => $_clearField(1);

  @$pb.TagNumber(2)
  TogetherSide get mine => $_getN(1);
  @$pb.TagNumber(2)
  set mine(TogetherSide value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasMine() => $_has(1);
  @$pb.TagNumber(2)
  void clearMine() => $_clearField(2);
  @$pb.TagNumber(2)
  TogetherSide ensureMine() => $_ensure(1);

  @$pb.TagNumber(3)
  TogetherSide get theirs => $_getN(2);
  @$pb.TagNumber(3)
  set theirs(TogetherSide value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasTheirs() => $_has(2);
  @$pb.TagNumber(3)
  void clearTheirs() => $_clearField(3);
  @$pb.TagNumber(3)
  TogetherSide ensureTheirs() => $_ensure(2);
}

/// One of the two, with the other and without.
class TogetherSide extends $pb.GeneratedMessage {
  factory TogetherSide({
    $core.int? sets,
    $fixnum.Int64? yappedMs,
    $core.int? plannedRestSeconds,
    WorkoutAverages? together,
    WorkoutAverages? apart,
  }) {
    final result = create();
    if (sets != null) result.sets = sets;
    if (yappedMs != null) result.yappedMs = yappedMs;
    if (plannedRestSeconds != null)
      result.plannedRestSeconds = plannedRestSeconds;
    if (together != null) result.together = together;
    if (apart != null) result.apart = apart;
    return result;
  }

  TogetherSide._();

  factory TogetherSide.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory TogetherSide.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'TogetherSide',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aI(1, _omitFieldNames ? '' : 'sets')
    ..aInt64(2, _omitFieldNames ? '' : 'yappedMs')
    ..aI(3, _omitFieldNames ? '' : 'plannedRestSeconds')
    ..aOM<WorkoutAverages>(4, _omitFieldNames ? '' : 'together',
        subBuilder: WorkoutAverages.create)
    ..aOM<WorkoutAverages>(5, _omitFieldNames ? '' : 'apart',
        subBuilder: WorkoutAverages.create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TogetherSide clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TogetherSide copyWith(void Function(TogetherSide) updates) =>
      super.copyWith((message) => updates(message as TogetherSide))
          as TogetherSide;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static TogetherSide create() => TogetherSide._();
  @$core.override
  TogetherSide createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static TogetherSide getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<TogetherSide>(create);
  static TogetherSide? _defaultInstance;

  /// Working sets done in the workouts they shared.
  @$pb.TagNumber(1)
  $core.int get sets => $_getIZ(0);
  @$pb.TagNumber(1)
  set sets($core.int value) => $_setSignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSets() => $_has(0);
  @$pb.TagNumber(1)
  void clearSets() => $_clearField(1);

  /// How long they rested past what was prescribed in those, in all. A gap
  /// of an hour or more isn't a rest.
  @$pb.TagNumber(2)
  $fixnum.Int64 get yappedMs => $_getI64(1);
  @$pb.TagNumber(2)
  set yappedMs($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasYappedMs() => $_has(1);
  @$pb.TagNumber(2)
  void clearYappedMs() => $_clearField(2);

  /// The rest a set of theirs is prescribed, on average.
  @$pb.TagNumber(3)
  $core.int get plannedRestSeconds => $_getIZ(2);
  @$pb.TagNumber(3)
  set plannedRestSeconds($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasPlannedRestSeconds() => $_has(2);
  @$pb.TagNumber(3)
  void clearPlannedRestSeconds() => $_clearField(3);

  /// Unset with under three finished workouts of either kind: too few to
  /// compare.
  @$pb.TagNumber(4)
  WorkoutAverages get together => $_getN(3);
  @$pb.TagNumber(4)
  set together(WorkoutAverages value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasTogether() => $_has(3);
  @$pb.TagNumber(4)
  void clearTogether() => $_clearField(4);
  @$pb.TagNumber(4)
  WorkoutAverages ensureTogether() => $_ensure(3);

  @$pb.TagNumber(5)
  WorkoutAverages get apart => $_getN(4);
  @$pb.TagNumber(5)
  set apart(WorkoutAverages value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasApart() => $_has(4);
  @$pb.TagNumber(5)
  void clearApart() => $_clearField(5);
  @$pb.TagNumber(5)
  WorkoutAverages ensureApart() => $_ensure(4);
}

class WorkoutAverages extends $pb.GeneratedMessage {
  factory WorkoutAverages({
    $core.int? restSeconds,
    $core.double? repsDonePercent,
    $core.double? sets,
    $core.double? recordsInTen,
  }) {
    final result = create();
    if (restSeconds != null) result.restSeconds = restSeconds;
    if (repsDonePercent != null) result.repsDonePercent = repsDonePercent;
    if (sets != null) result.sets = sets;
    if (recordsInTen != null) result.recordsInTen = recordsInTen;
    return result;
  }

  WorkoutAverages._();

  factory WorkoutAverages.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory WorkoutAverages.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'WorkoutAverages',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aI(1, _omitFieldNames ? '' : 'restSeconds')
    ..aD(2, _omitFieldNames ? '' : 'repsDonePercent',
        fieldType: $pb.PbFieldType.OF)
    ..aD(3, _omitFieldNames ? '' : 'sets', fieldType: $pb.PbFieldType.OF)
    ..aD(4, _omitFieldNames ? '' : 'recordsInTen',
        fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutAverages clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  WorkoutAverages copyWith(void Function(WorkoutAverages) updates) =>
      super.copyWith((message) => updates(message as WorkoutAverages))
          as WorkoutAverages;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static WorkoutAverages create() => WorkoutAverages._();
  @$core.override
  WorkoutAverages createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static WorkoutAverages getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<WorkoutAverages>(create);
  static WorkoutAverages? _defaultInstance;

  /// planned_rest_seconds as they really rested it; 0 when unknown.
  @$pb.TagNumber(1)
  $core.int get restSeconds => $_getIZ(0);
  @$pb.TagNumber(1)
  set restSeconds($core.int value) => $_setSignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRestSeconds() => $_has(0);
  @$pb.TagNumber(1)
  void clearRestSeconds() => $_clearField(1);

  /// Of the working reps planned, how many were done, in percent; unset
  /// with none planned (every lift timed, say).
  @$pb.TagNumber(2)
  $core.double get repsDonePercent => $_getN(1);
  @$pb.TagNumber(2)
  set repsDonePercent($core.double value) => $_setFloat(1, value);
  @$pb.TagNumber(2)
  $core.bool hasRepsDonePercent() => $_has(1);
  @$pb.TagNumber(2)
  void clearRepsDonePercent() => $_clearField(2);

  /// Working sets a workout.
  @$pb.TagNumber(3)
  $core.double get sets => $_getN(2);
  @$pb.TagNumber(3)
  set sets($core.double value) => $_setFloat(2, value);
  @$pb.TagNumber(3)
  $core.bool hasSets() => $_has(2);
  @$pb.TagNumber(3)
  void clearSets() => $_clearField(3);

  /// New best estimated maxes in ten workouts.
  @$pb.TagNumber(4)
  $core.double get recordsInTen => $_getN(3);
  @$pb.TagNumber(4)
  set recordsInTen($core.double value) => $_setFloat(3, value);
  @$pb.TagNumber(4)
  $core.bool hasRecordsInTen() => $_has(3);
  @$pb.TagNumber(4)
  void clearRecordsInTen() => $_clearField(4);
}

class MotivateRequest extends $pb.GeneratedMessage {
  factory MotivateRequest({
    $core.String? userId,
    $core.String? text,
  }) {
    final result = create();
    if (userId != null) result.userId = userId;
    if (text != null) result.text = text;
    return result;
  }

  MotivateRequest._();

  factory MotivateRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory MotivateRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MotivateRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'userId')
    ..aOS(2, _omitFieldNames ? '' : 'text')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MotivateRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MotivateRequest copyWith(void Function(MotivateRequest) updates) =>
      super.copyWith((message) => updates(message as MotivateRequest))
          as MotivateRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static MotivateRequest create() => MotivateRequest._();
  @$core.override
  MotivateRequest createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static MotivateRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MotivateRequest>(create);
  static MotivateRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get userId => $_getSZ(0);
  @$pb.TagNumber(1)
  set userId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasUserId() => $_has(0);
  @$pb.TagNumber(1)
  void clearUserId() => $_clearField(1);

  /// At most 140 characters.
  @$pb.TagNumber(2)
  $core.String get text => $_getSZ(1);
  @$pb.TagNumber(2)
  set text($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasText() => $_has(1);
  @$pb.TagNumber(2)
  void clearText() => $_clearField(2);
}

class MotivateResponse extends $pb.GeneratedMessage {
  factory MotivateResponse() => create();

  MotivateResponse._();

  factory MotivateResponse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory MotivateResponse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MotivateResponse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MotivateResponse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MotivateResponse copyWith(void Function(MotivateResponse) updates) =>
      super.copyWith((message) => updates(message as MotivateResponse))
          as MotivateResponse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static MotivateResponse create() => MotivateResponse._();
  @$core.override
  MotivateResponse createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static MotivateResponse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MotivateResponse>(create);
  static MotivateResponse? _defaultInstance;
}

/// Words from a gym bro while you train (Motivate): shown over the app, with
/// their emoji dancing, until you say thanks.
class Motivation extends $pb.GeneratedMessage {
  factory Motivation({
    $core.String? id,
    $1.User? from,
    $core.String? text,
    $fixnum.Int64? sentAtMs,
  }) {
    final result = create();
    if (id != null) result.id = id;
    if (from != null) result.from = from;
    if (text != null) result.text = text;
    if (sentAtMs != null) result.sentAtMs = sentAtMs;
    return result;
  }

  Motivation._();

  factory Motivation.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromBuffer(data, registry);
  factory Motivation.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      create()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Motivation',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'workout.v1'),
      createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aOM<$1.User>(2, _omitFieldNames ? '' : 'from', subBuilder: $1.User.create)
    ..aOS(3, _omitFieldNames ? '' : 'text')
    ..aInt64(4, _omitFieldNames ? '' : 'sentAtMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Motivation clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Motivation copyWith(void Function(Motivation) updates) =>
      super.copyWith((message) => updates(message as Motivation)) as Motivation;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static Motivation create() => Motivation._();
  @$core.override
  Motivation createEmptyInstance() => create();
  @$core.pragma('dart2js:noInline')
  static Motivation getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Motivation>(create);
  static Motivation? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $1.User get from => $_getN(1);
  @$pb.TagNumber(2)
  set from($1.User value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasFrom() => $_has(1);
  @$pb.TagNumber(2)
  void clearFrom() => $_clearField(2);
  @$pb.TagNumber(2)
  $1.User ensureFrom() => $_ensure(1);

  @$pb.TagNumber(3)
  $core.String get text => $_getSZ(2);
  @$pb.TagNumber(3)
  set text($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasText() => $_has(2);
  @$pb.TagNumber(3)
  void clearText() => $_clearField(3);

  @$pb.TagNumber(4)
  $fixnum.Int64 get sentAtMs => $_getI64(3);
  @$pb.TagNumber(4)
  set sentAtMs($fixnum.Int64 value) => $_setInt64(3, value);
  @$pb.TagNumber(4)
  $core.bool hasSentAtMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearSentAtMs() => $_clearField(4);
}

const $core.bool _omitFieldNames =
    $core.bool.fromEnvironment('protobuf.omit_field_names');
const $core.bool _omitMessageNames =
    $core.bool.fromEnvironment('protobuf.omit_message_names');
