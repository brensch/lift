// This is a generated file - do not edit.
//
// Generated from workout/v1/connections.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports

import 'dart:core' as $core;

import 'package:protobuf/protobuf.dart' as $pb;

class ConnectedService extends $pb.ProtobufEnum {
  static const ConnectedService CONNECTED_SERVICE_UNSPECIFIED =
      ConnectedService._(
          0, _omitEnumNames ? '' : 'CONNECTED_SERVICE_UNSPECIFIED');
  static const ConnectedService CONNECTED_SERVICE_STRAVA =
      ConnectedService._(1, _omitEnumNames ? '' : 'CONNECTED_SERVICE_STRAVA');
  static const ConnectedService CONNECTED_SERVICE_INTERVALS =
      ConnectedService._(
          2, _omitEnumNames ? '' : 'CONNECTED_SERVICE_INTERVALS');

  static const $core.List<ConnectedService> values = <ConnectedService>[
    CONNECTED_SERVICE_UNSPECIFIED,
    CONNECTED_SERVICE_STRAVA,
    CONNECTED_SERVICE_INTERVALS,
  ];

  static final $core.List<ConnectedService?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 2);
  static ConnectedService? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const ConnectedService._(super.value, super.name);
}

const $core.bool _omitEnumNames =
    $core.bool.fromEnvironment('protobuf.omit_enum_names');
