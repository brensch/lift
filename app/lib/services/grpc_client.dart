import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:grpc/grpc.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../gen/workout/v1/account.pbgrpc.dart';
import '../gen/workout/v1/workout.pbgrpc.dart'
    show UserServiceClient, WorkoutServiceClient;
import '../gen/workout/v1/group.pbgrpc.dart';
import '../gen/workout/v1/auth.pbgrpc.dart';
import '../gen/workout/v1/analytics.pbgrpc.dart';
import '../gen/workout/v1/assistant.pbgrpc.dart';
import 'app_logger.dart';
import 'grpc_channel.dart';
import '../logic/busy.dart';
import '../logic/failure.dart';

class AuthInterceptor extends ClientInterceptor {
  String? _token;

  /// The running app's version, sent on every call as `x-app-version`. The
  /// server's MIN_APP_VERSION gate reads it and rejects apps that predate a
  /// breaking change with FAILED_PRECONDITION "app_update_required". Read
  /// from the phone once; each call waits for it (only the first few of a
  /// cold start ever do), so the app's start doesn't.
  static final Future<String> appVersion = _readVersion();

  static Future<String> _readVersion() async {
    try {
      return (await PackageInfo.fromPlatform()).version;
    } catch (_) {
      // Best-effort: a missing header just skips the gate.
      return '';
    }
  }

  static Future<void> _stampVersion(
    Map<String, String> metadata,
    String _,
  ) async {
    final version = await appVersion;
    if (version.isNotEmpty) metadata['x-app-version'] = version;
  }

  CallOptions _options(CallOptions options) => options.mergedWith(
    CallOptions(
      metadata: _decorated(options.metadata),
      providers: [_stampVersion],
    ),
  );

  void setToken(String? token) {
    AppLogger.instance.keepOut(token);
    _token = token;
  }

  Map<String, String> _decorated(Map<String, String> base) {
    final metadata = Map<String, String>.from(base);
    if (_token != null) {
      metadata['x-session-token'] = _token!;
    }
    // An analytics label only (page views, sign-in attempts by platform).
    metadata['x-platform'] = kIsWeb
        ? 'web'
        : defaultTargetPlatform.name.toLowerCase();
    return metadata;
  }

  @override
  ResponseFuture<R> interceptUnary<Q, R>(
    ClientMethod<Q, R> method,
    Q request,
    CallOptions options,
    ClientUnaryInvoker<Q, R> invoker,
  ) {
    return invoker(method, request, _options(options));
  }

  @override
  ResponseStream<R> interceptStreaming<Q, R>(
    ClientMethod<Q, R> method,
    Stream<Q> requests,
    CallOptions options,
    ClientStreamingInvoker<Q, R> invoker,
  ) {
    return invoker(method, requests, _options(options));
  }
}

/// Gives every unary call that doesn't name its own a deadline, so a server
/// that is slow or out of reach ends in an error the page can say, never a
/// wait with no end. Streams (Sync) have none: they watch themselves.
class DeadlineInterceptor extends ClientInterceptor {
  /// Past a slow mobile connection's handshake and a round trip or two.
  static const standard = Duration(seconds: 15);

  final Duration deadline;

  DeadlineInterceptor([this.deadline = standard]);

  @override
  ResponseFuture<R> interceptUnary<Q, R>(
    ClientMethod<Q, R> method,
    Q request,
    CallOptions options,
    ClientUnaryInvoker<Q, R> invoker,
  ) => invoker(
    method,
    request,
    options.timeout != null
        ? options
        : options.mergedWith(CallOptions(timeout: deadline)),
  );
}

bool isTransientReadConnectionError(Object error) {
  if (error is GrpcError) {
    return error.code == StatusCode.deadlineExceeded ||
        error.code == StatusCode.unavailable;
  }
  return false;
}

/// grpc-dart reconnects when the transport is known to be broken, but a
/// per-RPC deadline can fire while the channel still believes the connection is
/// ready. For short idempotent reads, force a fresh channel and retry once.
Future<T> retryReadAfterReconnect<T>({
  required String operation,
  required Future<T> Function() rpc,
  required void Function() resetChannel,
}) async {
  try {
    return await rpc();
  } catch (error) {
    if (!isTransientReadConnectionError(error)) rethrow;
    AppLogger.instance.warn(
      'gRPC',
      'read timed out, resetting channel',
      error: error,
      fields: {'operation': operation},
    );
    resetChannel();
    return await rpc();
  }
}

/// The same for a call that changes something only once: sent again on a
/// fresh channel, it's `NOT_FOUND` when the first did reach the server and
/// only its answer was lost. That is done, not failed: [done] then.
Future<T> retryOnceDone<T>({
  required String operation,
  required Future<T> Function() rpc,
  required void Function() resetChannel,
  required T done,
}) async {
  var sent = 0;
  try {
    return await retryReadAfterReconnect(
      operation: operation,
      resetChannel: resetChannel,
      rpc: () {
        sent++;
        return rpc();
      },
    );
  } on GrpcError catch (error) {
    if (sent > 1 && error.code == StatusCode.notFound) return done;
    rethrow;
  }
}

/// Logs every unary gRPC call with timing and error info.
class LoggingInterceptor extends ClientInterceptor {
  static const _tag = 'gRPC';
  // Frequent calls — log at debug to avoid noise.
  static const _debugOnlyMethods = {
    '/workout.v1.AnalyticsService/RecordPageViews',
    _reportsFailures,
  };

  /// Its own failure is no more than debug: a warning is sent, by it.
  static const _reportsFailures = '/workout.v1.AnalyticsService/RecordFailures';

  @override
  ResponseFuture<R> interceptUnary<Q, R>(
    ClientMethod<Q, R> method,
    Q request,
    CallOptions options,
    ClientUnaryInvoker<Q, R> invoker,
  ) {
    final methodName = method.path;
    final shortName = methodName.split('/').last;
    final isDebugOnly = _debugOnlyMethods.contains(methodName);
    final stopwatch = Stopwatch()..start();

    if (!isDebugOnly) {
      AppLogger.instance.info(_tag, shortName, {'phase': 'start'});
    }

    final response = invoker(method, request, options);
    // Counted while it runs: a scenario waits for none (Busy.idle).
    Busy.track(response);

    // Attach completion logging.
    unawaited(
      response
          .then((_) {
            stopwatch.stop();
            final ms = stopwatch.elapsedMilliseconds;
            if (isDebugOnly) {
              AppLogger.instance.debug(_tag, shortName, {'ms': ms});
            } else {
              AppLogger.instance.info(_tag, shortName, {
                'phase': 'done',
                'ms': ms,
              });
            }
          })
          .catchError((Object e) {
            stopwatch.stop();
            final ms = stopwatch.elapsedMilliseconds;
            if (methodName == _reportsFailures) {
              AppLogger.instance.debug(_tag, shortName, {
                'ms': ms,
                'error': failureText(e),
              });
            } else {
              // The method's name is as constant as any message.
              AppLogger.instance.error(
                _tag,
                shortName,
                error: e,
                fields: {'ms': ms},
              );
            }
          }),
    );

    return response;
  }
}

class GrpcClient {
  final String host;
  final int port;
  late final AuthInterceptor authInterceptor;
  final DeadlineInterceptor _deadline;
  late final LoggingInterceptor _loggingInterceptor;
  late ClientTransportConnectorChannel channel;
  late SyncServiceClient syncService;
  late UserServiceClient userService;
  late WorkoutServiceClient workoutService;
  late MultiplayerServiceClient multiplayerService;
  late AuthServiceClient authService;
  late AnalyticsServiceClient analyticsService;
  late AssistantServiceClient assistantService;

  GrpcClient({
    required this.host,
    required this.port,
    Duration deadline = DeadlineInterceptor.standard,
  }) : _deadline = DeadlineInterceptor(deadline) {
    authInterceptor = AuthInterceptor();
    _loggingInterceptor = LoggingInterceptor();
    _buildChannel();
  }

  List<ClientInterceptor> get _interceptors => [
    authInterceptor,
    _deadline,
    _loggingInterceptor,
  ];

  void _buildChannel() {
    // TLS to a deployed server (its own listener, or 443 for an old build
    // pointed at Caddy); plain to a local backend.
    final credentials = const {443, 8443, 8444}.contains(port)
        ? const ChannelCredentials.secure()
        : const ChannelCredentials.insecure();

    channel = quietPingChannel(
      host,
      port: port,
      options: ChannelOptions(
        credentials: credentials,
        idleTimeout: const Duration(minutes: 5),
        // How long a connection takes new calls (not how long one may take
        // to connect: that's connectTimeout). One that still works is kept:
        // each new one is a handshake, and the old one lingers as long as
        // the Sync stream on it does. A closed one is replaced regardless.
        connectionTimeout: const Duration(days: 1),
        connectTimeout: const Duration(seconds: 10),
        // The Sync stream is open for a whole workout; pings keep NATs
        // from idling it out. Its heartbeat notices a dead link, so these
        // are sparse: every phone sends them, and the server answers each.
        keepAlive: const ClientKeepAliveOptions(
          pingInterval: Duration(seconds: 60),
          timeout: Duration(seconds: 20),
          permitWithoutCalls: true,
        ),
      ),
    );
    syncService = SyncServiceClient(channel, interceptors: _interceptors);
    userService = UserServiceClient(channel, interceptors: _interceptors);
    workoutService = WorkoutServiceClient(channel, interceptors: _interceptors);
    multiplayerService = MultiplayerServiceClient(
      channel,
      interceptors: _interceptors,
    );
    authService = AuthServiceClient(channel, interceptors: _interceptors);
    analyticsService = AnalyticsServiceClient(
      channel,
      interceptors: _interceptors,
    );
    assistantService = AssistantServiceClient(
      channel,
      interceptors: _interceptors,
    );
  }

  /// Tear down the current channel and create a fresh one: for a connection
  /// that stopped answering (a network that dropped it without a word).
  /// Builds the new channel synchronously first, so callers immediately get
  /// a working one. Calls in flight on the old one finish on it, unless it's
  /// known [dead], when they fail at once (`UNAVAILABLE`) rather than wait on
  /// a socket that will never answer.
  void resetChannel({bool dead = false}) {
    AppLogger.instance.info('gRPC', 'resetChannel', {
      'host': host,
      'dead': dead,
    });
    final oldChannel = channel;
    _buildChannel();
    unawaited(
      (dead ? oldChannel.terminate() : oldChannel.shutdown()).catchError(
        (_) {},
      ),
    );
  }

  void setToken(String? token) {
    authInterceptor.setToken(token);
  }

  Future<void> shutdown() async {
    await channel.shutdown();
  }
}
