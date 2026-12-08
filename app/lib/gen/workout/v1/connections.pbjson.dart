// This is a generated file - do not edit.
//
// Generated from workout/v1/connections.proto.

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

@$core.Deprecated('Use connectedServiceDescriptor instead')
const ConnectedService$json = {
  '1': 'ConnectedService',
  '2': [
    {'1': 'CONNECTED_SERVICE_UNSPECIFIED', '2': 0},
    {'1': 'CONNECTED_SERVICE_STRAVA', '2': 1},
    {'1': 'CONNECTED_SERVICE_INTERVALS', '2': 2},
  ],
};

/// Descriptor for `ConnectedService`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List connectedServiceDescriptor = $convert.base64Decode(
    'ChBDb25uZWN0ZWRTZXJ2aWNlEiEKHUNPTk5FQ1RFRF9TRVJWSUNFX1VOU1BFQ0lGSUVEEAASHA'
    'oYQ09OTkVDVEVEX1NFUlZJQ0VfU1RSQVZBEAESHwobQ09OTkVDVEVEX1NFUlZJQ0VfSU5URVJW'
    'QUxTEAI=');

@$core.Deprecated('Use connectionDescriptor instead')
const Connection$json = {
  '1': 'Connection',
  '2': [
    {
      '1': 'service',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.workout.v1.ConnectedService',
      '10': 'service'
    },
    {'1': 'available', '3': 2, '4': 1, '5': 8, '10': 'available'},
    {'1': 'connected', '3': 3, '4': 1, '5': 8, '10': 'connected'},
    {'1': 'account_name', '3': 4, '4': 1, '5': 9, '10': 'accountName'},
    {'1': 'connected_at_ms', '3': 5, '4': 1, '5': 3, '10': 'connectedAtMs'},
    {'1': 'last_sent_at_ms', '3': 6, '4': 1, '5': 3, '10': 'lastSentAtMs'},
    {'1': 'last_error', '3': 7, '4': 1, '5': 9, '10': 'lastError'},
    {'1': 'by_key', '3': 8, '4': 1, '5': 8, '10': 'byKey'},
  ],
};

/// Descriptor for `Connection`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List connectionDescriptor = $convert.base64Decode(
    'CgpDb25uZWN0aW9uEjYKB3NlcnZpY2UYASABKA4yHC53b3Jrb3V0LnYxLkNvbm5lY3RlZFNlcn'
    'ZpY2VSB3NlcnZpY2USHAoJYXZhaWxhYmxlGAIgASgIUglhdmFpbGFibGUSHAoJY29ubmVjdGVk'
    'GAMgASgIUgljb25uZWN0ZWQSIQoMYWNjb3VudF9uYW1lGAQgASgJUgthY2NvdW50TmFtZRImCg'
    '9jb25uZWN0ZWRfYXRfbXMYBSABKANSDWNvbm5lY3RlZEF0TXMSJQoPbGFzdF9zZW50X2F0X21z'
    'GAYgASgDUgxsYXN0U2VudEF0TXMSHQoKbGFzdF9lcnJvchgHIAEoCVIJbGFzdEVycm9yEhUKBm'
    'J5X2tleRgIIAEoCFIFYnlLZXk=');

@$core.Deprecated('Use listConnectionsRequestDescriptor instead')
const ListConnectionsRequest$json = {
  '1': 'ListConnectionsRequest',
};

/// Descriptor for `ListConnectionsRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List listConnectionsRequestDescriptor =
    $convert.base64Decode('ChZMaXN0Q29ubmVjdGlvbnNSZXF1ZXN0');

@$core.Deprecated('Use listConnectionsResponseDescriptor instead')
const ListConnectionsResponse$json = {
  '1': 'ListConnectionsResponse',
  '2': [
    {
      '1': 'connections',
      '3': 1,
      '4': 3,
      '5': 11,
      '6': '.workout.v1.Connection',
      '10': 'connections'
    },
  ],
};

/// Descriptor for `ListConnectionsResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List listConnectionsResponseDescriptor =
    $convert.base64Decode(
        'ChdMaXN0Q29ubmVjdGlvbnNSZXNwb25zZRI4Cgtjb25uZWN0aW9ucxgBIAMoCzIWLndvcmtvdX'
        'QudjEuQ29ubmVjdGlvblILY29ubmVjdGlvbnM=');

@$core.Deprecated('Use startConnectionRequestDescriptor instead')
const StartConnectionRequest$json = {
  '1': 'StartConnectionRequest',
  '2': [
    {
      '1': 'service',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.workout.v1.ConnectedService',
      '10': 'service'
    },
  ],
};

/// Descriptor for `StartConnectionRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List startConnectionRequestDescriptor =
    $convert.base64Decode(
        'ChZTdGFydENvbm5lY3Rpb25SZXF1ZXN0EjYKB3NlcnZpY2UYASABKA4yHC53b3Jrb3V0LnYxLk'
        'Nvbm5lY3RlZFNlcnZpY2VSB3NlcnZpY2U=');

@$core.Deprecated('Use startConnectionResponseDescriptor instead')
const StartConnectionResponse$json = {
  '1': 'StartConnectionResponse',
  '2': [
    {'1': 'url', '3': 1, '4': 1, '5': 9, '10': 'url'},
  ],
};

/// Descriptor for `StartConnectionResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List startConnectionResponseDescriptor =
    $convert.base64Decode(
        'ChdTdGFydENvbm5lY3Rpb25SZXNwb25zZRIQCgN1cmwYASABKAlSA3VybA==');

@$core.Deprecated('Use connectWithKeyRequestDescriptor instead')
const ConnectWithKeyRequest$json = {
  '1': 'ConnectWithKeyRequest',
  '2': [
    {
      '1': 'service',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.workout.v1.ConnectedService',
      '10': 'service'
    },
    {'1': 'account_id', '3': 2, '4': 1, '5': 9, '10': 'accountId'},
    {'1': 'key', '3': 3, '4': 1, '5': 9, '10': 'key'},
  ],
};

/// Descriptor for `ConnectWithKeyRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List connectWithKeyRequestDescriptor = $convert.base64Decode(
    'ChVDb25uZWN0V2l0aEtleVJlcXVlc3QSNgoHc2VydmljZRgBIAEoDjIcLndvcmtvdXQudjEuQ2'
    '9ubmVjdGVkU2VydmljZVIHc2VydmljZRIdCgphY2NvdW50X2lkGAIgASgJUglhY2NvdW50SWQS'
    'EAoDa2V5GAMgASgJUgNrZXk=');

@$core.Deprecated('Use connectWithKeyResponseDescriptor instead')
const ConnectWithKeyResponse$json = {
  '1': 'ConnectWithKeyResponse',
  '2': [
    {
      '1': 'connection',
      '3': 1,
      '4': 1,
      '5': 11,
      '6': '.workout.v1.Connection',
      '10': 'connection'
    },
  ],
};

/// Descriptor for `ConnectWithKeyResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List connectWithKeyResponseDescriptor =
    $convert.base64Decode(
        'ChZDb25uZWN0V2l0aEtleVJlc3BvbnNlEjYKCmNvbm5lY3Rpb24YASABKAsyFi53b3Jrb3V0Ln'
        'YxLkNvbm5lY3Rpb25SCmNvbm5lY3Rpb24=');

@$core.Deprecated('Use disconnectRequestDescriptor instead')
const DisconnectRequest$json = {
  '1': 'DisconnectRequest',
  '2': [
    {
      '1': 'service',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.workout.v1.ConnectedService',
      '10': 'service'
    },
  ],
};

/// Descriptor for `DisconnectRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List disconnectRequestDescriptor = $convert.base64Decode(
    'ChFEaXNjb25uZWN0UmVxdWVzdBI2CgdzZXJ2aWNlGAEgASgOMhwud29ya291dC52MS5Db25uZW'
    'N0ZWRTZXJ2aWNlUgdzZXJ2aWNl');

@$core.Deprecated('Use disconnectResponseDescriptor instead')
const DisconnectResponse$json = {
  '1': 'DisconnectResponse',
};

/// Descriptor for `DisconnectResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List disconnectResponseDescriptor =
    $convert.base64Decode('ChJEaXNjb25uZWN0UmVzcG9uc2U=');
