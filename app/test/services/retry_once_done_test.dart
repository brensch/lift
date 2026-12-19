import 'package:flutter_test/flutter_test.dart';
import 'package:grpc/grpc.dart';
import 'package:schlift/services/grpc_client.dart';

void main() {
  /// Runs [replies] in turn: an error is thrown, null is an answer.
  Future<(int, int, Object?)> run(List<GrpcError?> replies) async {
    var sent = 0;
    var resets = 0;
    Object? failed;
    try {
      await retryOnceDone<void>(
        operation: 'Answer',
        resetChannel: () => resets++,
        done: null,
        rpc: () async {
          final reply = replies[sent++];
          if (reply != null) throw reply;
        },
      );
    } catch (e) {
      failed = e;
    }
    return (sent, resets, failed);
  }

  test('a dead connection is replaced and the call sent again', () async {
    final (sent, resets, failed) = await run([
      const GrpcError.deadlineExceeded(),
      null,
    ]);
    expect((sent, resets, failed), (2, 1, null));
  });

  test('not found the second time means the first one got there', () async {
    final (sent, _, failed) = await run([
      const GrpcError.unavailable(),
      const GrpcError.notFound(),
    ]);
    expect((sent, failed), (2, null));
  });

  test('not found the first time is said', () async {
    final (sent, _, failed) = await run([const GrpcError.notFound()]);
    expect(sent, 1);
    expect(failed, isA<GrpcError>());
  });
}
