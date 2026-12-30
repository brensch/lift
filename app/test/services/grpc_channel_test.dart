import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grpc/grpc.dart';
import 'package:schlift/services/grpc_channel.dart';

final _echo = ClientMethod<String, String>(
  '/test.Echo/Say',
  utf8.encode,
  utf8.decode,
);

class _Echo extends Service {
  @override
  String get $name => 'test.Echo';

  _Echo() {
    $addMethod(
      ServiceMethod<String, String>(
        'Say',
        (call, request) async => 'heard ${await request}',
        false,
        false,
        utf8.decode,
        utf8.encode,
      ),
    );
  }
}

class _EchoClient extends Client {
  _EchoClient(super.channel);

  ResponseFuture<String> say(String words) => $createUnaryCall(_echo, words);
}

ClientTransportConnectorChannel _channelTo(int port) => quietPingChannel(
  '127.0.0.1',
  port: port,
  options: const ChannelOptions(
    credentials: ChannelCredentials.insecure(),
    keepAlive: ClientKeepAliveOptions(
      pingInterval: Duration(milliseconds: 20),
      timeout: Duration(seconds: 20),
      permitWithoutCalls: true,
    ),
  ),
);

/// Whether [bytes], what a client sent from its first byte, hold a PING.
bool _hasPing(List<int> bytes) {
  // Past the client's preface: a 24 byte greeting. Each frame is a length
  // (3 bytes), a type (1), flags (1), a stream (4), then its payload.
  var at = 24;
  while (at + 9 <= bytes.length) {
    if (bytes[at + 3] == 6) return true;
    at += 9 + (bytes[at] << 16 | bytes[at + 1] << 8 | bytes[at + 2]);
  }
  return false;
}

/// Everything uncaught when a connection goes with a ping unanswered:
/// [close] it, given the channel and the server's end of the socket.
Future<List<Object>> _uncaughtOn(
  Future<void> Function(ClientTransportConnectorChannel, Socket) close,
) async {
  final uncaught = <Object>[];
  await runZonedGuarded(() async {
    // Takes connections and never answers, like a network gone quiet.
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final pinged = Completer<Socket>();
    server.listen((socket) {
      final sent = <int>[];
      unawaited(socket.done.then((_) {}, onError: (_) {}));
      socket.listen((bytes) {
        sent.addAll(bytes);
        if (!pinged.isCompleted && _hasPing(sent)) pinged.complete(socket);
      }, onError: (_) {});
    });
    final channel = _channelTo(server.port);
    final call = _EchoClient(channel).say('hello');
    final failed = expectLater(call, throwsA(isA<GrpcError>()));
    await close(channel, await pinged.future);
    await failed;
    await pumpEventQueue();
    await channel.terminate();
    await server.close();
  }, (e, _) => uncaught.add(e));
  return uncaught;
}

void main() {
  test('a call is answered', () async {
    final server = Server.create(services: [_Echo()]);
    await server.serve(address: InternetAddress.loopbackIPv4, port: 0);
    final channel = _channelTo(server.port!);
    expect(await _EchoClient(channel).say('hello'), 'heard hello');
    await channel.shutdown();
    await server.shutdown();
  });

  test('an unanswered ping is quiet when the app drops the connection, '
      'and the call on it still fails', () async {
    expect(await _uncaughtOn((channel, _) => channel.terminate()), isEmpty);
  });

  test('an unanswered ping is quiet when the network drops the connection, '
      'and the call on it still fails', () async {
    expect(await _uncaughtOn((_, socket) async => socket.destroy()), isEmpty);
  });
}
