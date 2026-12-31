import 'dart:async';
import 'dart:io';

import 'package:fixnum/fixnum.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grpc/grpc.dart';
import 'package:schlift/gen/workout/v1/account.pbgrpc.dart';
import 'package:schlift/gen/workout/v1/group.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/services/account_sync.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/workout_service.dart';

import '../support/packed.dart';
import '../support/provider_harness.dart';

/// A server that turns every Sync away as too old an app.
class _TooOld extends SyncServiceBase {
  int calls = 0;

  @override
  Stream<SyncResponse> sync(ServiceCall call, Stream<SyncRequest> request) {
    calls++;
    return Stream.error(GrpcError.failedPrecondition('app_update_required'));
  }
}

/// A server whose Sync streams the test writes to and closes, one per call.
class _Scripted extends SyncServiceBase {
  final streams = <StreamController<SyncResponse>>[];

  /// Called with each request the phone sends up.
  void Function(SyncRequest)? onRequest;

  /// Heartbeats answered (as the server does) or not (a link that died
  /// without a word: what goes up reaches no one).
  bool answerHeartbeats = true;

  /// Heartbeats that came up, on any stream.
  int heartbeats = 0;

  @override
  Stream<SyncResponse> sync(ServiceCall call, Stream<SyncRequest> request) {
    final down = StreamController<SyncResponse>();
    streams.add(down);
    request.listen((r) {
      onRequest?.call(r);
      if (r.hasHeartbeat()) {
        heartbeats++;
        if (answerHeartbeats && !down.isClosed) {
          down.add(SyncResponse(head: Int64(0)));
        }
      }
    }, onError: (_) {});
    return down.stream;
  }
}

SyncResponse _joinRequest(String id) => SyncResponse(
  joinRequests: GetJoinRequestsResponse(requests: [JoinRequest(requestId: id)]),
);

/// The server's history in pieces of [per], as a restore sends it. The
/// facts are of a kind this app doesn't know, which fold as nothing.
List<SyncResponse> _restore(int pieces, {int per = 3}) {
  final head = pieces * per;
  return [
    for (var piece = 0; piece < pieces; piece++)
      SyncResponse(
        events: Events(
          head: Int64(head),
          packed: packed([
            for (var i = 1; i <= per; i++)
              later(piece * per + i, 'e${piece * per + i}'),
          ]),
        ),
      ),
  ];
}

Future<void> _until(bool Function() done) async {
  final deadline = DateTime.now().add(const Duration(seconds: 10));
  while (!done()) {
    if (DateTime.now().isAfter(deadline)) fail('timed out');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  Server? server;

  Future<AccountSync> serve(
    SyncServiceBase service, {
    Duration probeTimeout = const Duration(seconds: 5),
    Duration firstSyncPatience = const Duration(seconds: 10),
  }) async {
    final s = Server.create(services: [service]);
    await s.serve(address: 'localhost', port: 0);
    server = s;
    return AccountSync(
      GrpcClient(host: 'localhost', port: s.port!),
      probeTimeout: probeTimeout,
      firstSyncPatience: firstSyncPatience,
    );
  }

  /// To the background and back, as the app goes: hidden, paused, then on
  /// screen again.
  void awayAndBack(AccountSync sync) {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      sync.didChangeAppLifecycleState(state);
    }
  }

  /// Signed in on [service], with the server's first events taken.
  Future<AccountSync> connected(
    _Scripted service, {
    Duration probeTimeout = const Duration(milliseconds: 400),
  }) async {
    final sync = await serve(service, probeTimeout: probeTimeout);
    await sync.signIn('u1', 'Me');
    await _until(() => service.streams.length == 1);
    service.streams.first.add(SyncResponse(events: Events(head: Int64(0))));
    await _until(() => sync.connected);
    return sync;
  }

  setUp(() async {
    await loadCore();
    dir = await Directory.systemTemp.createTemp('account_sync_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => dir.path,
        );
  });

  tearDown(() async {
    await server?.shutdown();
    server = null;
    await dir.delete(recursive: true);
  });

  test('an app the server says is too old stops dialling', () async {
    final service = _TooOld();
    final sync = await serve(service);
    await sync.signIn('u1', 'Me');

    await _until(() => sync.updateRequired);
    expect(service.calls, 1);

    // Past the first backoff (1 s), and asked to dial again: still once.
    sync.redial();
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    expect(service.calls, 1);
    expect(sync.connected, isFalse);

    // Only covered (a shade, a dialog): not asked again.
    sync.didChangeAppLifecycleState(AppLifecycleState.inactive);
    sync.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(service.calls, 1);

    // Back from the background the server is asked again, once.
    awayAndBack(sync);
    await _until(() => service.calls == 2 && sync.updateRequired);
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    expect(service.calls, 2);

    // Signing out forgets it: the next sign-in asks the server again.
    await sync.signOut();
    expect(sync.updateRequired, isFalse);
    await sync.signIn('u1', 'Me');
    await _until(() => service.calls == 3 && sync.updateRequired);

    await sync.signOut();
  });

  test('with nothing to dial with, nothing is dialled until redial', () async {
    final service = _Scripted();
    final sync = await serve(service);
    var canDial = false;
    sync.canDial = () => canDial;
    await sync.signIn('u1', 'Me');
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(service.streams, isEmpty);

    canDial = true;
    sync.redial();
    await _until(() => service.streams.length == 1);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(service.streams, hasLength(1));

    await sync.signOut();
  });

  test('an account not on this phone, and a server that says nothing: out '
      'of reach, until it answers', () async {
    final service = _Scripted()..answerHeartbeats = false;
    final sync = await serve(
      service,
      firstSyncPatience: const Duration(milliseconds: 300),
    );
    await sync.signIn('u1', 'Me');
    expect(sync.outOfReach, isFalse);
    await _until(() => sync.outOfReach);
    expect(sync.isReady, isFalse);

    // Asked again: on a new stream, with the wait starting over.
    final before = service.streams.length;
    sync.retryFirstSync();
    expect(sync.outOfReach, isFalse);
    await _until(() => service.streams.length > before);
    service.streams.last.add(SyncResponse(events: Events(head: Int64(0))));
    await _until(() => sync.isReady);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(sync.outOfReach, isFalse);

    // On this phone now: a server gone quiet is nothing to wait for.
    sync.retryFirstSync();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(sync.outOfReach, isFalse);

    await sync.signOut();
  });

  test('a message is handled before the end of the stream after it', () async {
    final service = _Scripted();
    final sync = await serve(service);
    await sync.signIn('u1', 'Me');
    await _until(() => service.streams.length == 1);
    // A fresh file: usable once the server's history is in.
    expect(sync.isReady, isFalse);

    // Each time the stream is seen to drop: whether the history was in. Its
    // handler awaits the core before it takes effect, so the end of the
    // stream right behind it must wait its turn.
    final readyWhenLost = <bool>[];
    var wasConnected = false;
    sync.addListener(() {
      if (sync.connected) wasConnected = true;
      if (wasConnected && !sync.connected) {
        wasConnected = false;
        readyWhenLost.add(sync.isReady);
      }
    });
    service.streams.first
      ..add(SyncResponse(events: Events(head: Int64(0))))
      ..close();

    await _until(() => readyWhenLost.isNotEmpty);
    expect(readyWhenLost, [true]);
    // Lost, so dialled again after the backoff.
    await _until(() => service.streams.length == 2);

    await sync.signOut();
  });

  test('signing out as the stream opens leaves nothing running', () async {
    final service = _Scripted();
    final sync = await serve(service);
    // The stream opens with what the core holds, read from the core:
    // signed out the moment the opening arrives, the file closes under any
    // read still running.
    Future<void>? signedOut;
    service.onRequest = (r) {
      if (r.hasOpen()) signedOut ??= sync.signOut();
    };
    for (var i = 1; i <= 5; i++) {
      signedOut = null;
      await sync.signIn('u1', 'Me');
      await _until(() => signedOut != null);
      await signedOut;
    }
    // Any read that failed on the closed file would have failed the test.
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });

  test(
    'disposed while signed in, it tells no one and closes the file',
    () async {
      final service = _Scripted();
      final sync = await serve(service);
      await sync.signIn('u1', 'Me');
      await _until(() => service.streams.length == 1);
      _restore(1).forEach(service.streams.first.add);
      await _until(() => sync.isReady && sync.connected);
      final core = sync.core!;
      var notified = 0;
      sync.addListener(() => notified++);

      // The sign-out it starts runs on after it: a notice then would be a
      // used-after-dispose error, uncaught, failing the test.
      sync.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(notified, 0);
      expect(sync.core, isNull);
      await expectLater(core.confirmed(), throwsA(anything));
    },
  );

  test('a hung-up stream changes nothing; the new one does', () async {
    final service = _Scripted();
    final sync = await serve(service);
    await sync.signIn('u1', 'Me');
    await _until(() => service.streams.length == 1);

    sync.redial();
    await _until(() => service.streams.length == 2);
    service.streams.last.add(_joinRequest('new'));
    await _until(() => sync.joinRequests.requests.isNotEmpty);
    expect(sync.joinRequests.requests.single.requestId, 'new');
    expect(sync.connected, isTrue);

    // The old call's cancellation comes in late: not taken for the new one.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(sync.connected, isTrue);
    expect(service.streams, hasLength(2));

    await sync.signOut();
  });

  test('an account that would not open opens on the next sign-in', () async {
    final sync = await serve(_Scripted());
    sync.canDial = () => false;
    // A directory where the file goes: it can't be opened.
    final blocked = Directory('${dir.path}/accounts/u1.sqlite');
    await blocked.create(recursive: true);
    await expectLater(sync.signIn('u1', 'Me'), throwsA(anything));
    expect(sync.core, isNull);

    await blocked.delete();
    await sync.signIn('u1', 'Me');
    expect(sync.core, isNotNull);

    await sync.signOut();
  });
  test(
    'a restore in many pieces reads the account again at most twice',
    () async {
      final service = _Scripted();
      final sync = await serve(service);
      // As the app does: each notice reads the account, which waits until
      // the account is usable and then takes a while (GetHome).
      var reloads = 0;
      sync.onCaughtUp = () async {
        await sync.ready;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        reloads++;
      };
      await sync.signIn('u1', 'Me');
      await _until(() => service.streams.length == 1);
      for (final piece in _restore(20)) {
        service.streams.first.add(piece);
      }
      await _until(() => sync.isReady);
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(await sync.core!.confirmed(), 60);
      // The last read is of the whole history.
      expect(reloads, inInclusiveRange(1, 2));

      await sync.signOut();
    },
  );

  test('a damaged import is turned away and the account stays open', () async {
    final service = _Scripted();
    final sync = await serve(service);
    // An id the server made: it names the account's file.
    const me = '0b7d5c3e-6f1a-4c2b-9d8e-2a4f6b1c3d5e';
    await sync.signIn(me, 'Me');
    await _until(() => service.streams.length == 1);
    _restore(1).forEach(service.streams.first.add);
    await _until(() => sync.isReady);
    await sync.core!.call(
      'StartWorkout',
      StartWorkoutRequest(name: 'Test', exercises: ['squat']),
      StartWorkoutResponse.fromBuffer,
    );
    final pending = await sync.core!.pendingCount();

    // The export, unzipped, with its events' page (the fourth, after the
    // schema and meta) written over: whose it is still reads, but the
    // account in it doesn't.
    final whole = gzip.decode(await (await sync.export('Me')).readAsBytes());
    final damaged = File('${dir.path}/damaged.sqlite')
      ..writeAsBytesSync([...whole]..fillRange(3 * 4096, 4 * 4096, 7));
    final garbage = File('${dir.path}/garbage.sqlite')
      ..writeAsBytesSync(List.filled(4096, 7));

    for (final file in [damaged, garbage]) {
      await expectLater(sync.importFile(file.path), throwsA(anything));
      expect(sync.core, isNotNull);
      expect(await sync.core!.confirmed(), 3);
      expect(await sync.core!.pendingCount(), pending);
    }

    // A whole export still goes in: it holds nothing this phone lacks.
    final good = File('${dir.path}/good.sqlite')..writeAsBytesSync(whole);
    expect(await sync.importFile(good.path), (me, 'Me'));
    expect(await sync.core!.confirmed(), 3);
    expect(await sync.core!.pendingCount(), pending);

    await sync.signOut();
  });

  test('an import only adds, and the same file again adds nothing', () async {
    final service = _Scripted();
    final sync = await serve(service);
    const me = '0b7d5c3e-6f1a-4c2b-9d8e-2a4f6b1c3d5e';
    await sync.signIn(me, 'Me');
    await _until(() => service.streams.length == 1);
    _restore(1).forEach(service.streams.first.add);
    await _until(() => sync.isReady);
    final older = await (await sync.export('Me')).copy('${dir.path}/older.gz');
    await sync.core!.call(
      'StartWorkout',
      StartWorkoutRequest(name: 'Test', exercises: ['squat']),
      StartWorkoutResponse.fromBuffer,
    );
    final pending = await sync.core!.pendingCount();
    final newer = await (await sync.export('Me')).copy('${dir.path}/newer.gz');

    // Its own exports, again, and the older after the newer: nothing to add
    // and nothing removed.
    for (final file in [newer, newer, older]) {
      expect(await sync.importFile(file.path), (me, 'Me'));
      expect(await sync.core!.confirmed(), 3);
      expect(await sync.core!.pendingCount(), pending);
    }

    // A phone that lost its copy, signed out: the older, then the newer,
    // twice. What the server placed keeps its places, and only what the
    // export had waiting waits, each once.
    await sync.signOut();
    await File('${dir.path}/accounts/$me.sqlite').delete();
    for (final file in [older, newer, newer]) {
      expect(await sync.importFile(file.path), (me, 'Me'));
    }
    // (Each import on an open account dialled a stream of its own.)
    final before = service.streams.length;
    await sync.signIn(me, 'Me');
    expect(sync.isReady, isTrue, reason: 'usable at once, with no server');
    expect(await sync.core!.confirmed(), 3);
    expect(await sync.core!.pendingCount(), pending);

    // The server holds the first three in the same places: nothing more
    // goes up than what it lacked.
    await _until(() => service.streams.length == before + 1);
    _restore(1).forEach(service.streams.last.add);
    await _until(() => sync.connected);
    expect(await sync.core!.confirmed(), 3);
    expect(await sync.core!.pendingCount(), pending);
    // What waits is the workout under way: the server places it when it
    // ends, so it isn't unsynced.
    expect(sync.unsynced, 0);

    await sync.signOut();
  });

  test('after an import the server is asked which events it holds', () async {
    final service = _Scripted();
    final opens = <SyncOpen>[];
    service.onRequest = (r) {
      if (r.hasOpen()) opens.add(r.open);
    };
    final sync = await serve(service);
    const me = '0b7d5c3e-6f1a-4c2b-9d8e-2a4f6b1c3d5e';
    await sync.signIn(me, 'Me');
    await _until(() => service.streams.length == 1);
    _restore(1).forEach(service.streams.first.add);
    await _until(() => sync.isReady);
    await sync.core!.call(
      'StartWorkout',
      StartWorkoutRequest(name: 'Test', exercises: ['squat']),
      StartWorkoutResponse.fromBuffer,
    );
    final waiting = await sync.core!.pendingIds();
    final export = await (await sync.export('Me')).copy('${dir.path}/old.gz');
    await sync.signOut();
    await File('${dir.path}/accounts/$me.sqlite').delete();

    // A new phone, caught up, brings it in: a new stream opens from nothing,
    // naming what the file brought.
    await sync.signIn(me, 'Me');
    await _until(() => service.streams.length == 2);
    _restore(1).forEach(service.streams.last.add);
    await _until(() => sync.isReady);
    await sync.importFile(export.path);
    await _until(() => opens.length == 3);
    expect(opens.last.afterSeq.toInt(), 0);
    expect(opens.last.pendingIds, waiting);

    // Told the account again, it opens from where it is from then on: once
    // the phone has written that down, which is after it is heard.
    _restore(1).forEach(service.streams.last.add);
    var opensAfter = 0;
    await _until(() {
      unawaited(sync.core!.opensAfter().then((seq) => opensAfter = seq));
      return opensAfter == 3;
    });
    sync.redial();
    await _until(() => opens.length == 4);
    expect(opens.last.afterSeq.toInt(), 3);
    await sync.signOut();
  });

  test('accepted with the server gone, it goes up once when it is back, the '
      'app started again between', () async {
    final before = _Scripted();
    var sync = await serve(before);
    await sync.signIn('u1', 'Me');
    await _until(() => before.streams.length == 1);
    final proposed = event(1, 'c1', DateTime.now().millisecondsSinceEpoch, {
      'changeProposed': {
        'ops': [
          {
            'setWeight': {'exercise': 'squat', 'weight': 225.0, 'reps': 5},
          },
        ],
        'title': 'A change',
        'from': 'person:u2',
        'fromName': 'Sam',
        'via': 'Claude',
      },
    });
    before.streams.first.add(
      SyncResponse(
        events: Events(head: Int64(1), packed: packed([proposed])),
      ),
    );
    await _until(() => sync.isReady && sync.connected);

    // Gone: not only the network, the server itself, and its stream with it.
    await before.streams.single.close();
    await _until(() => !sync.connected);
    await server!.shutdown();
    final answer = await WorkoutServiceWrapper(
      sync,
    ).answerChanges(['c1'], true);
    expect(answer.problem, isEmpty);
    final waiting = await sync.core!.pendingIds();
    expect(waiting, isNotEmpty);

    // The app shut and opened again, the server still gone.
    await sync.signOut();
    sync.dispose();
    final after = _Scripted();
    final sent = <List<int>>[];
    after.onRequest = (r) {
      if (r.hasEvents()) sent.add(r.events);
    };
    sync = await serve(after);
    addTearDown(sync.dispose);
    var up = false;
    sync.canDial = () => up;
    await sync.signIn('u1', 'Me');
    await _until(() => sync.isReady);
    expect(await sync.core!.pendingIds(), waiting);
    final (held, _) = await sync.core!.outbox(0);
    Future<ChangeState> state() async {
      final now = await WorkoutServiceWrapper(sync).getChanges();
      return now.changes.singleWhere((c) => c.id == 'c1').state;
    }

    expect(await state(), ChangeState.CHANGE_STATE_ACCEPTED);

    // Back: all that waited goes up, as it was kept, and only once.
    up = true;
    sync.redial();
    await _until(() => after.streams.length == 1);
    after.streams.last.add(SyncResponse(events: Events(head: Int64(1))));
    await _until(() => sent.isNotEmpty);
    expect(sent, [held]);
    after.streams.last.add(
      SyncResponse(
        events: Events(
          head: Int64(1 + waiting.length),
          packed: packed([
            for (final (i, id) in waiting.indexed) later(2 + i, id),
          ]),
        ),
      ),
    );
    for (var i = 0; i < 100 && await sync.core!.pendingCount() > 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(await sync.core!.pendingIds(), isEmpty);
    // Dialled again, there is nothing more to send.
    sync.redial();
    await _until(() => after.streams.length == 2);
    after.streams.last.add(
      SyncResponse(events: Events(head: Int64(1 + waiting.length))),
    );
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(sent, hasLength(1));
    await sync.signOut();
  });

  test('covered for a moment, the stream carries on', () async {
    final service = _Scripted();
    final sync = await connected(service);

    // A notification shade, a dialog, a call banner: inactive, then back.
    for (var i = 0; i < 5; i++) {
      sync.didChangeAppLifecycleState(AppLifecycleState.inactive);
      sync.didChangeAppLifecycleState(AppLifecycleState.resumed);
    }
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(service.streams, hasLength(1));
    expect(service.heartbeats, 0, reason: 'nothing asked either');
    expect(sync.connected, isTrue);

    await sync.signOut();
  });

  test('back from the background, a stream that answers is kept', () async {
    final service = _Scripted();
    final sync = await connected(service);

    for (var i = 0; i < 3; i++) {
      awayAndBack(sync);
      await _until(() => service.heartbeats == i + 1);
      await Future<void>.delayed(const Duration(milliseconds: 600));
    }
    expect(service.streams, hasLength(1));
    expect(sync.connected, isTrue);

    await sync.signOut();
  });

  test('back from the background, a dead link is replaced at once', () async {
    final service = _Scripted();
    final sync = await connected(service);

    // The network dropped the connection while the app was away: what goes
    // up reaches no one, and nothing comes down.
    service.answerHeartbeats = false;
    final asked = DateTime.now();
    awayAndBack(sync);
    await _until(() => service.streams.length == 2);
    // The probe's wait, and no backoff after it.
    expect(
      DateTime.now().difference(asked),
      lessThan(const Duration(milliseconds: 1200)),
    );

    // The new stream works, and is the only one dialled.
    service.answerHeartbeats = true;
    service.streams.last.add(_joinRequest('after'));
    await _until(() => sync.joinRequests.requests.isNotEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(service.streams, hasLength(2));
    expect(sync.connected, isTrue);

    await sync.signOut();
  });

  test('away and back again before the first answer is judged, the link is '
      'asked again', () async {
    final service = _Scripted();
    final sync = await connected(service);

    awayAndBack(sync);
    await _until(() => service.heartbeats == 1);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    // Answered that time; gone by the next, moments later.
    service.answerHeartbeats = false;
    awayAndBack(sync);
    await _until(() => service.streams.length == 2);

    await sync.signOut();
  });

  test(
    'a stream that ended while the app was away is dialled again at once',
    () async {
      final service = _Scripted();
      final sync = await connected(service);
      // Asked as it comes back, and closed before it answers: the server
      // let it go while the app was frozen.
      service.answerHeartbeats = false;
      awayAndBack(sync);
      await _until(() => service.heartbeats == 1);
      final closed = DateTime.now();
      await service.streams.first.close();
      await _until(() => service.streams.length == 2);
      expect(
        DateTime.now().difference(closed),
        lessThan(const Duration(milliseconds: 400)),
        reason: 'not after a backoff',
      );

      await sync.signOut();
    },
  );

  test(
    'back from the background while waiting to redial, it dials now',
    () async {
      final service = _Scripted();
      final sync = await connected(service);
      // Dropped by the server three times over: the backoff grows to seconds.
      for (var i = 1; i <= 3; i++) {
        await service.streams.last.close();
        await _until(() => service.streams.length == i + 1);
      }
      await service.streams.last.close();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final waiting = service.streams.length;

      awayAndBack(sync);
      await _until(() => service.streams.length == waiting + 1);
      // Taken up at once (well inside the backoff), and only once.
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(service.streams, hasLength(waiting + 1));

      await sync.signOut();
    },
  );

  test('a stream lost on its own is dialled again after a backoff', () async {
    final service = _Scripted();
    final sync = await connected(service);
    final closed = DateTime.now();
    await service.streams.first.close();
    await _until(() => service.streams.length == 2);
    // Half to all of the first second: not in the same instant as every
    // other phone the server let go.
    expect(
      DateTime.now().difference(closed),
      greaterThanOrEqualTo(const Duration(milliseconds: 450)),
    );

    await sync.signOut();
  });
}
