/// The connection to the server, with one fix over the grpc package's own
/// [ClientChannel]: a keepalive ping the connection closed on fails quietly.
///
/// grpc sends its pings and awaits none, so a ping still unanswered when the
/// connection goes (bad signal) failed with nobody to catch it, and every one
/// was reported as an uncaught error. Nothing is lost by it: the calls on the
/// connection fail on their own, and are handled.
///
/// Fixed in grpc after 5.2.1 (grpc-dart issue 738). Once a release has it, go
/// back to [ClientChannel] and delete this file and the http2 dependency.
library;

import 'dart:async';
import 'dart:io';

import 'package:grpc/grpc.dart';
import 'package:http2/transport.dart';

/// A channel to [host] whose unanswered pings fail quietly.
ClientTransportConnectorChannel quietPingChannel(
  String host, {
  required int port,
  required ChannelOptions options,
}) => ClientTransportConnectorChannel(
  _SocketConnector(host, port, options),
  options: options,
);

/// Connects as grpc's own connector does (which it doesn't export), without
/// the proxy and custom certificates this app never sets.
class _SocketConnector implements ClientTransportConnector {
  final String _host;
  final int _port;
  final ChannelOptions _options;
  late Socket _socket;

  _SocketConnector(this._host, this._port, this._options);

  @override
  Future<ClientTransportConnection> connect() async {
    _socket = await Socket.connect(
      _host,
      _port,
      timeout: _options.connectTimeout,
    );
    // Don't wait for io buffers to fill up before sending requests.
    _socket.setOption(SocketOption.tcpNoDelay, true);
    final context = _options.credentials.securityContext;
    if (context != null) {
      _socket = await SecureSocket.secure(
        _socket,
        host: _host,
        context: context,
      );
    }
    return _QuietPings(ClientTransportConnection.viaSocket(_socket));
  }

  @override
  Future<void> get done => _socket.done;

  @override
  void shutdown() => _socket.destroy();

  @override
  String get authority => _port == 443 ? _host : '$_host:$_port';
}

/// [_connection], but for [ping].
class _QuietPings implements ClientTransportConnection {
  final ClientTransportConnection _connection;

  _QuietPings(this._connection);

  /// In a zone of its own, as a ping can fail in ways its future doesn't
  /// say: sent while the connection closes, it throws, and the ping http2
  /// had already noted fails again when the connection is gone.
  @override
  Future<void> ping() async {
    runZonedGuarded(() => unawaited(_connection.ping()), (_, _) {});
  }

  @override
  bool get isOpen => _connection.isOpen;

  @override
  ClientTransportStream makeRequest(
    List<Header> headers, {
    bool endStream = false,
  }) => _connection.makeRequest(headers, endStream: endStream);

  @override
  set onActiveStateChanged(ActiveStateHandler callback) =>
      _connection.onActiveStateChanged = callback;

  @override
  Future<void> get onInitialPeerSettingsReceived =>
      _connection.onInitialPeerSettingsReceived;

  @override
  Stream<int> get onPingReceived => _connection.onPingReceived;

  @override
  Stream<void> get onFrameReceived => _connection.onFrameReceived;

  @override
  Future<void> finish() => _connection.finish();

  @override
  Future<void> terminate([int? errorCode]) => _connection.terminate(errorCode);
}
