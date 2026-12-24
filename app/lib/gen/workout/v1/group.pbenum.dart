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

import 'package:protobuf/protobuf.dart' as $pb;

/// What a person can be told of a friend.
class FriendAlert extends $pb.ProtobufEnum {
  static const FriendAlert FRIEND_ALERT_UNSPECIFIED =
      FriendAlert._(0, _omitEnumNames ? '' : 'FRIEND_ALERT_UNSPECIFIED');

  /// They start a workout.
  static const FriendAlert FRIEND_ALERT_STARTED =
      FriendAlert._(1, _omitEnumNames ? '' : 'FRIEND_ALERT_STARTED');

  static const $core.List<FriendAlert> values = <FriendAlert>[
    FRIEND_ALERT_UNSPECIFIED,
    FRIEND_ALERT_STARTED,
  ];

  static final $core.List<FriendAlert?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 1);
  static FriendAlert? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const FriendAlert._(super.value, super.name);
}

/// Something done in the app outside a workout that achievements count.
class AppMoment extends $pb.ProtobufEnum {
  static const AppMoment APP_MOMENT_UNSPECIFIED =
      AppMoment._(0, _omitEnumNames ? '' : 'APP_MOMENT_UNSPECIFIED');

  /// The app was opened: the call's x-app-version says which release.
  static const AppMoment APP_MOMENT_OPENED =
      AppMoment._(1, _omitEnumNames ? '' : 'APP_MOMENT_OPENED');
  static const AppMoment APP_MOMENT_READ_RELEASE_NOTES =
      AppMoment._(2, _omitEnumNames ? '' : 'APP_MOMENT_READ_RELEASE_NOTES');
  static const AppMoment APP_MOMENT_CHANGED_EMOJI =
      AppMoment._(3, _omitEnumNames ? '' : 'APP_MOMENT_CHANGED_EMOJI');
  static const AppMoment APP_MOMENT_SENT_MOTIVATION =
      AppMoment._(4, _omitEnumNames ? '' : 'APP_MOMENT_SENT_MOTIVATION');

  /// They saw that a motivational quote of theirs was accepted.
  static const AppMoment APP_MOMENT_SAW_QUOTE_ACCEPTED =
      AppMoment._(5, _omitEnumNames ? '' : 'APP_MOMENT_SAW_QUOTE_ACCEPTED');

  /// They saved something made to share: a sticker, or the video.
  static const AppMoment APP_MOMENT_SAVED_SHARE =
      AppMoment._(6, _omitEnumNames ? '' : 'APP_MOMENT_SAVED_SHARE');

  static const $core.List<AppMoment> values = <AppMoment>[
    APP_MOMENT_UNSPECIFIED,
    APP_MOMENT_OPENED,
    APP_MOMENT_READ_RELEASE_NOTES,
    APP_MOMENT_CHANGED_EMOJI,
    APP_MOMENT_SENT_MOTIVATION,
    APP_MOMENT_SAW_QUOTE_ACCEPTED,
    APP_MOMENT_SAVED_SHARE,
  ];

  static final $core.List<AppMoment?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 6);
  static AppMoment? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const AppMoment._(super.value, super.name);
}

const $core.bool _omitEnumNames =
    $core.bool.fromEnvironment('protobuf.omit_enum_names');
