import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/gen/workout/v1/group.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart' show User;
import 'package:schlift/providers/multiplayer_provider.dart';
import 'package:schlift/services/account_sync.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/multiplayer_service.dart';

/// Counts the workouts it is asked to share.
class _Sharer extends MultiplayerServiceWrapper {
  _Sharer() : super(GrpcClient(host: '127.0.0.1', port: 1));

  int sent = 0;

  @override
  Future<void> suggestWorkout(String userId, String templateId) async => sent++;

  @override
  Future<List<TrainingPartner>> getTrainingPartners() async => [
    for (final id in ['bro', 'other'])
      TrainingPartner(
        user: User(id: id),
        // Shared before this app opened.
        sharedTemplateIds: [if (id == 'bro') 'legs'],
      ),
  ];
}

/// A stream that has brought down [requests], and no session.
class _Feed extends AccountSync {
  _Feed(this.requests) : super(GrpcClient(host: '127.0.0.1', port: 1));

  final List<JoinRequest> requests;

  @override
  GetJoinRequestsResponse get joinRequests =>
      GetJoinRequestsResponse(requests: requests);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a request goes from the banner once it can no longer be answered, '
      'with nothing more from the stream', () async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final feed = _Feed([
      // Answerable for about another second; then for a minute more.
      JoinRequest(requestId: 'old', createdAtMs: Int64(now - 119000)),
      JoinRequest(requestId: 'new', createdAtMs: Int64(now - 60000)),
      // Already past it.
      JoinRequest(requestId: 'gone', createdAtMs: Int64(now - 300000)),
    ]);
    final mp = MultiplayerProvider(
      MultiplayerServiceWrapper(GrpcClient(host: '127.0.0.1', port: 1)),
      feed: feed,
    );
    var notified = 0;
    mp.addListener(() => notified++);

    mp.startSync();
    expect(mp.incomingRequests.map((r) => r.requestId), ['old', 'new']);

    await Future<void>.delayed(const Duration(milliseconds: 2500));
    expect(mp.incomingRequests.map((r) => r.requestId), ['new']);
    expect(notified, greaterThanOrEqualTo(2));

    mp.dispose();
    feed.dispose();
  });

  test('a workout is shared with a friend once', () async {
    final service = _Sharer();
    final mp = MultiplayerProvider(service, feed: _Feed(const []));
    await mp.loadTrainingPartners();
    expect(mp.sharedWith('bro', 'legs'), isTrue);
    expect(await mp.suggestWorkout('bro', 'legs'), isNull);
    expect(service.sent, 0);
    expect(mp.sharedWith('bro', 'push'), isFalse);
    expect(await mp.suggestWorkout('bro', 'push'), isNull);
    expect(await mp.suggestWorkout('bro', 'push'), isNull);
    expect(service.sent, 1);
    expect(mp.sharedWith('bro', 'push'), isTrue);
    // Another workout, or another friend, is its own.
    await mp.suggestWorkout('bro', 'pull');
    await mp.suggestWorkout('other', 'push');
    expect(service.sent, 3);
    mp.dispose();
  });
}
