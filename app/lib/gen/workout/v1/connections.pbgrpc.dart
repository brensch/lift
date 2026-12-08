// This is a generated file - do not edit.
//
// Generated from workout/v1/connections.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports

import 'dart:async' as $async;
import 'dart:core' as $core;

import 'package:grpc/service_api.dart' as $grpc;
import 'package:protobuf/protobuf.dart' as $pb;

import 'connections.pb.dart' as $0;

export 'connections.pb.dart';

@$pb.GrpcServiceName('workout.v1.ConnectionsService')
class ConnectionsServiceClient extends $grpc.Client {
  /// The hostname for this service.
  static const $core.String defaultHost = '';

  /// OAuth scopes needed for the client.
  static const $core.List<$core.String> oauthScopes = [
    '',
  ];

  ConnectionsServiceClient(super.channel, {super.options, super.interceptors});

  $grpc.ResponseFuture<$0.ListConnectionsResponse> listConnections(
    $0.ListConnectionsRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$listConnections, request, options: options);
  }

  $grpc.ResponseFuture<$0.StartConnectionResponse> startConnection(
    $0.StartConnectionRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$startConnection, request, options: options);
  }

  $grpc.ResponseFuture<$0.ConnectWithKeyResponse> connectWithKey(
    $0.ConnectWithKeyRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$connectWithKey, request, options: options);
  }

  $grpc.ResponseFuture<$0.DisconnectResponse> disconnect(
    $0.DisconnectRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$disconnect, request, options: options);
  }

  // method descriptors

  static final _$listConnections =
      $grpc.ClientMethod<$0.ListConnectionsRequest, $0.ListConnectionsResponse>(
          '/workout.v1.ConnectionsService/ListConnections',
          ($0.ListConnectionsRequest value) => value.writeToBuffer(),
          $0.ListConnectionsResponse.fromBuffer);
  static final _$startConnection =
      $grpc.ClientMethod<$0.StartConnectionRequest, $0.StartConnectionResponse>(
          '/workout.v1.ConnectionsService/StartConnection',
          ($0.StartConnectionRequest value) => value.writeToBuffer(),
          $0.StartConnectionResponse.fromBuffer);
  static final _$connectWithKey =
      $grpc.ClientMethod<$0.ConnectWithKeyRequest, $0.ConnectWithKeyResponse>(
          '/workout.v1.ConnectionsService/ConnectWithKey',
          ($0.ConnectWithKeyRequest value) => value.writeToBuffer(),
          $0.ConnectWithKeyResponse.fromBuffer);
  static final _$disconnect =
      $grpc.ClientMethod<$0.DisconnectRequest, $0.DisconnectResponse>(
          '/workout.v1.ConnectionsService/Disconnect',
          ($0.DisconnectRequest value) => value.writeToBuffer(),
          $0.DisconnectResponse.fromBuffer);
}

@$pb.GrpcServiceName('workout.v1.ConnectionsService')
abstract class ConnectionsServiceBase extends $grpc.Service {
  $core.String get $name => 'workout.v1.ConnectionsService';

  ConnectionsServiceBase() {
    $addMethod($grpc.ServiceMethod<$0.ListConnectionsRequest,
            $0.ListConnectionsResponse>(
        'ListConnections',
        listConnections_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.ListConnectionsRequest.fromBuffer(value),
        ($0.ListConnectionsResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.StartConnectionRequest,
            $0.StartConnectionResponse>(
        'StartConnection',
        startConnection_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.StartConnectionRequest.fromBuffer(value),
        ($0.StartConnectionResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.ConnectWithKeyRequest,
            $0.ConnectWithKeyResponse>(
        'ConnectWithKey',
        connectWithKey_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.ConnectWithKeyRequest.fromBuffer(value),
        ($0.ConnectWithKeyResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.DisconnectRequest, $0.DisconnectResponse>(
        'Disconnect',
        disconnect_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.DisconnectRequest.fromBuffer(value),
        ($0.DisconnectResponse value) => value.writeToBuffer()));
  }

  $async.Future<$0.ListConnectionsResponse> listConnections_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.ListConnectionsRequest> $request) async {
    return listConnections($call, await $request);
  }

  $async.Future<$0.ListConnectionsResponse> listConnections(
      $grpc.ServiceCall call, $0.ListConnectionsRequest request);

  $async.Future<$0.StartConnectionResponse> startConnection_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.StartConnectionRequest> $request) async {
    return startConnection($call, await $request);
  }

  $async.Future<$0.StartConnectionResponse> startConnection(
      $grpc.ServiceCall call, $0.StartConnectionRequest request);

  $async.Future<$0.ConnectWithKeyResponse> connectWithKey_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.ConnectWithKeyRequest> $request) async {
    return connectWithKey($call, await $request);
  }

  $async.Future<$0.ConnectWithKeyResponse> connectWithKey(
      $grpc.ServiceCall call, $0.ConnectWithKeyRequest request);

  $async.Future<$0.DisconnectResponse> disconnect_Pre($grpc.ServiceCall $call,
      $async.Future<$0.DisconnectRequest> $request) async {
    return disconnect($call, await $request);
  }

  $async.Future<$0.DisconnectResponse> disconnect(
      $grpc.ServiceCall call, $0.DisconnectRequest request);
}
