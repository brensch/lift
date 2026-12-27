/// What the app tells the server when something in it fails: which log
/// lines, never a secret, nothing over and over, and only under the account
/// it happened to.
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grpc/grpc.dart';
import 'package:passkeys/exceptions.dart' as passkeys;
import 'package:schlift/gen/workout/v1/analytics.pbgrpc.dart';
import 'package:schlift/logic/failure.dart';
import 'package:schlift/logic/say_error.dart';
import 'package:schlift/services/app_logger.dart';
import 'package:schlift/services/failure_reporter.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/uncaught_errors.dart';

/// Keeps what the app sent it; [refuse] is what it answers with instead.
class _Server extends AnalyticsServiceBase {
  final batches = <List<AppFailure>>[];
  final tokens = <String?>[];
  GrpcError? refuse;

  /// Holds the answer back until done.
  Completer<void>? answer;

  @override
  Future<RecordFailuresResponse> recordFailures(
    ServiceCall call,
    RecordFailuresRequest request,
  ) async {
    batches.add(request.failures);
    tokens.add(call.clientMetadata?['x-session-token']);
    await answer?.future;
    if (refuse case final error?) throw error;
    return RecordFailuresResponse(accepted: request.failures.length);
  }

  @override
  Future<RecordPageViewsResponse> recordPageViews(
    ServiceCall call,
    RecordPageViewsRequest request,
  ) async => RecordPageViewsResponse();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final reporter = FailureReporter.instance;
  final log = AppLogger.instance;

  setUp(reporter.resetForTest);
  tearDown(reporter.resetForTest);

  AppFailure only() => reporter.held.single;

  group('what is kept', () {
    test('a warning and an error, with their line; nothing less', () {
      log
        ..info('Food', 'read', {'n': 1})
        ..debug('Food', 'read')
        ..warn(
          'Food',
          'calories not read',
          error: StateError('no food'),
          fields: {'day': 3},
        )
        ..error('Startup', 'account open failed');

      final [warned, failed] = reporter.held;
      expect(
        (warned.tag, warned.message, warned.kind),
        ('Food', 'calories not read', 'StateError'),
      );
      expect(
        warned.log,
        endsWith(
          '[WARN] Food: calories not read '
          '{"error":"Bad state: no food","day":3}',
        ),
      );
      expect(warned.expected, isFalse);
      expect(failed.kind, '');
      expect(failed.log, endsWith('[ERROR] Startup: account open failed'));
    });

    test('the alerts refused for six days say which, and why', () async {
      // NotificationService's _bestEffort, over a phone whose build lost its
      // sounds.
      Future<void> bestEffort(
        String operation,
        Future<void> Function() run,
      ) async {
        try {
          await run();
        } catch (e) {
          log.warn('Notification', '$operation failed', error: e);
        }
      }

      await bestEffort(
        'scheduleTimer',
        () async => throw PlatformException(
          code: 'invalid_sound',
          message: 'The resource sound_bell could not be found.',
        ),
      );
      final f = only();
      expect('${f.tag}: ${f.message}', 'Notification: scheduleTimer failed');
      expect(f.kind, 'PlatformException:invalid_sound');
      expect(f.expected, isFalse);
      expect(f.log, contains('The resource sound_bell could not be found.'));
    });

    test('the same again is counted, with its latest line', () {
      for (var n = 1; n <= 10000; n++) {
        log.warn('Plate', 'not drawn', error: StateError('frame $n'));
      }
      log.warn('Plate', 'not drawn', error: ArgumentError('another kind'));
      final [same, other] = reporter.held;
      expect(same.count, 10000);
      expect(same.log, contains('frame 10000'));
      expect(same.firstAtMs <= same.lastAtMs, isTrue);
      expect(other.count, 1);
    });

    test('so many different ones, and no longer a line than that', () {
      for (var n = 0; n < 200; n++) {
        log.warn('Test', 'failure $n', error: StateError('x' * 20000));
      }
      expect(reporter.held, hasLength(FailureReporter.maxHeld));
      expect(reporter.held.first.log, hasLength(FailureReporter.maxLog));
    });
  });

  group('never a secret', () {
    test('a session, push or invite token an error quotes', () {
      log
        ..keepOut('session-abcdef')
        ..keepOut('of')
        ..warn(
          'gRPC',
          'Login',
          error: StateError('bad header session-abcdef of the call'),
          fields: {'url': 'https://schlift.com/?join=Ab3-xyz&x=1'},
        );
      expect(
        only().log,
        endsWith(
          '{"error":"Bad state: bad header [removed] of the call",'
          '"url":"https://schlift.com/?join=[removed]&x=1"}',
        ),
      );
    });

    test('the session token is one from the moment it is used', () {
      GrpcClient(host: 'localhost', port: 1).setToken('token-of-this-phone');
      log.warn('gRPC', 'Sync', error: StateError('token-of-this-phone'));
      expect(only().log, isNot(contains('token-of-this-phone')));
    });

    test('not what was being read, nor what a passkey provider added', () {
      log
        ..warn('A', 'a', error: const FormatException('bad', '{"challenge"', 2))
        ..warn(
          'B',
          'b',
          error: passkeys.UnhandledAuthenticatorException(
            'odd',
            'said why',
            '{"clientDataJSON"',
          ),
        );
      final [read, passkey] = reporter.held;
      expect(read.log, contains('FormatException: bad (at 2)'));
      expect(read.log, isNot(contains('challenge')));
      expect(passkey.log, contains('said why'));
      expect(passkey.log, isNot(contains('clientDataJSON')));
      expect(passkey.kind, 'UnhandledAuthenticatorException:odd');
    });
  });

  test('what needn\'t be fixed is marked so', () {
    const refused = GrpcError.custom(
      StatusCode.failedPrecondition,
      'taken',
      null,
      null,
      {reasonHeader: 'name_taken'},
    );
    for (final e in [
      const GrpcError.unavailable('no route'),
      const GrpcError.deadlineExceeded('slow'),
      const GrpcError.unauthenticated('signed out'),
      const GrpcError.failedPrecondition(updateRequiredMessage),
      refused,
      const SocketException('no network'),
      TimeoutException('slow'),
      PlatformException(code: 'CANCELED'),
      PlatformException(code: 'denied'),
      passkeys.PasskeyAuthCancelledException(),
      Expected.noSignal,
    ]) {
      expect(isExpectedFailure(e), isTrue, reason: '$e');
    }
    for (final e in [
      null,
      const GrpcError.internal('internal error'),
      const GrpcError.invalidArgument('bad'),
      const GrpcError.unimplemented('no such call'),
      PlatformException(code: 'invalid_sound'),
      MissingPluginException(),
      StateError('x'),
    ]) {
      expect(isExpectedFailure(e), isFalse, reason: '$e');
    }
    expect(failureKind(refused), 'GrpcError:FAILED_PRECONDITION:name_taken');
    expect(failureKind(Expected.noSignal), 'Expected:noSignal');
  });

  group('an error nothing caught', () {
    final flutters = FlutterError.onError;
    final darts = PlatformDispatcher.instance.onError;
    tearDown(() {
      FlutterError.onError = flutters;
      PlatformDispatcher.instance.onError = darts;
    });

    test('is told with our own line of it, on top of Flutter\'s handling', () {
      final presented = <Object>[];
      FlutterError.onError = (d) => presented.add(d.exception);
      logUncaughtErrors();
      final stack = StackTrace.fromString(
        '#0  List.[] (dart:core-patch/growable_array.dart:264:36)\n'
        '#1  Food.day (package:schlift/logic/food.dart:41:7)\n'
        '#2  build (package:schlift/screens/food_screen.dart:90:3)\n',
      );
      final error = StateError('no such day');
      FlutterError.onError!(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      expect(presented, [error]);
      expect(
        PlatformDispatcher.instance.onError!(error, stack),
        isFalse,
        reason: 'still Flutter\'s to print',
      );

      final f = only();
      expect((f.tag, f.message, f.kind), ('App', 'uncaught', 'StateError'));
      expect((f.file, f.line, f.count), ('logic/food.dart', 41, 2));
      expect(f.log, contains('Bad state: no such day"}\n#0  List.[]'));
      expect(f.log, contains('food_screen.dart:90'));
    });

    test(
      'every frame is counted, and written to the log a few times',
      () async {
        await log.clear();
        for (var n = 0; n < 500; n++) {
          log.uncaught(UnsupportedError('each frame'), StackTrace.empty);
        }
        expect(only().count, 500);
        expect(await log.read(text: 'each frame', limit: 1000), hasLength(10));
      },
    );
  });

  group('sending', () {
    late _Server server;
    late Server listening;
    late GrpcClient client;
    var signedIn = true;

    setUp(() async {
      signedIn = true;
      server = _Server();
      listening = Server.create(services: [server]);
      await listening.serve(address: 'localhost', port: 0);
      client = GrpcClient(host: 'localhost', port: listening.port!)
        ..setToken('the-session-token');
      reporter.attach(client, isLoggedIn: () => signedIn);
    });

    tearDown(() async {
      reporter.resetForTest();
      await client.shutdown();
      await listening.shutdown();
    });

    test('goes under the session, once', () async {
      log.warn('Food', 'not read', error: StateError('x'));
      expect(reporter.waiting, isTrue, reason: 'sent within half a minute');
      await reporter.flush();
      await reporter.flush();
      expect(server.batches.single.single.message, 'not read');
      expect(server.tokens, ['the-session-token']);
      expect(reporter.held, isEmpty);
      expect(reporter.waiting, isFalse, reason: 'nothing left to send');
    });

    test('what fails before signing in is held until then', () async {
      signedIn = false;
      log.warn('Auth', 'passkeyLogin', error: StateError('x'));
      expect(reporter.waiting, isFalse);
      await reporter.flush();
      expect(server.batches, isEmpty);
      signedIn = true;
      reporter.onLogin();
      await pumpEventQueue();
      await reporter.flush();
      while (reporter.held.isNotEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(server.batches.single.single.message, 'passkeyLogin');
    });

    test('signing out leaves nothing for the next account', () async {
      log.warn('Food', 'theirs', error: StateError('x'));
      reporter.onLogout();
      // Said late, by something of the account that left.
      log.warn('Food', 'theirs, late', error: StateError('x'));
      signedIn = false;
      expect(reporter.held, isEmpty);
      signedIn = true;
      reporter.onLogin();
      log.warn('Food', 'the next one\'s', error: StateError('x'));
      await reporter.flush();
      expect(server.batches.single.single.message, 'the next one\'s');
    });

    test('signing out while it is sent changes nothing after', () async {
      server.answer = Completer();
      log.warn('Food', 'not read', error: StateError('x'));
      final sending = reporter.flush();
      reporter
        ..onLogout()
        ..onLogin();
      log.warn('Food', 'not read', error: StateError('x'));
      server.answer!.complete();
      await sending;
      expect(only().count, 1);
    });

    test('what fails again while it is sent goes with the next', () async {
      server.answer = Completer();
      log.warn('Food', 'not read', error: StateError('1'));
      final sending = reporter.flush();
      log
        ..warn('Food', 'not read', error: StateError('2'))
        ..warn('Food', 'not read', error: StateError('3'));
      server.answer!.complete();
      await sending;
      expect(only().count, 2);
      expect(only().log, contains('3'));
      expect(reporter.waiting, isTrue);
    });

    test('its own failure is kept back, not reported', () async {
      server.refuse = const GrpcError.internal('internal error');
      log.warn('Food', 'not read', error: StateError('x'));
      await reporter.flush();
      await pumpEventQueue();
      expect(only().message, 'not read');
      expect(only().count, 1);

      server.refuse = null;
      await reporter.flush();
      expect(reporter.held, isEmpty);
    });

    test('an older server is asked once', () async {
      server.refuse = const GrpcError.unimplemented('no such call');
      log.warn('Food', 'not read', error: StateError('x'));
      await reporter.flush();
      log.warn('Food', 'not read', error: StateError('x'));
      await reporter.flush();
      expect(server.batches, hasLength(1));
      expect(reporter.waiting, isFalse);
    });

    test('the app going away sends what is held', () async {
      log.warn('Food', 'not read', error: StateError('x'));
      reporter.didChangeAppLifecycleState(AppLifecycleState.paused);
      while (reporter.held.isNotEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(server.batches, hasLength(1));
    });
  });

  testWidgets('nothing is timed until attached, or with nothing to send', (
    tester,
  ) async {
    log.warn('Food', 'not read', error: StateError('x'));
    expect(reporter.waiting, isFalse);
    reporter
      ..resetForTest()
      ..attach(GrpcClient(host: 'localhost', port: 1), isLoggedIn: () => true);
    log.info('Food', 'read');
    expect(reporter.waiting, isFalse);
    reporter.detach();
  });
}
