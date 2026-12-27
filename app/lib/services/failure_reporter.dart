/// Tells our server what goes wrong in the app: every warning and error in
/// the log, and every error nothing caught ([AppLogger] hands them over), to
/// AnalyticsService.RecordFailures and nowhere else. Logs otherwise stay on
/// the phone, where a failure on every phone goes unnoticed.
///
/// The same failure again (its tag, message, kind, and line of our code) is
/// counted, with its latest log line kept, so one repeated every frame costs
/// a map lookup and is one row of the next upload. An error logged in more
/// than one place on its way up is one failure.
library;

import 'dart:async';
import 'dart:math' show min;

import 'package:fixnum/fixnum.dart';
import 'package:flutter/widgets.dart';
import 'package:grpc/grpc.dart';

import '../gen/workout/v1/analytics.pb.dart';
import '../logic/clock.dart';
import '../logic/failure.dart';
import 'app_logger.dart';
import 'grpc_client.dart';

typedef _What = (
  String tag,
  String message,
  String kind,
  String file,
  int line,
);

/// One failure since the last upload.
class _Tally {
  _Tally(this.expected, this.first) : latest = first, lastAt = first.timestamp;

  final bool expected;
  final LogEntry first;
  LogEntry latest;

  /// When it last failed: later than [latest] when that one wasn't written.
  DateTime lastAt;
  int count = 0;
}

class FailureReporter with WidgetsBindingObserver {
  FailureReporter._();
  static final FailureReporter instance = FailureReporter._();

  static const _tag = 'FailureReporter';

  /// How long the first one waits for others to go with it.
  static const _flushAfter = Duration(seconds: 30);

  /// Between one upload and the next, however much fails.
  static const _flushEvery = Duration(minutes: 5);

  /// Different failures held; past it, only those held go on being counted.
  static const maxHeld = 50;

  /// The longest log line sent, in characters. The server cuts there too.
  static const maxLog = 6000;

  /// One error logged in two places within this is one failure.
  static const _sameFailure = Duration(seconds: 10);

  final _held = <_What, _Tally>{};

  /// What each error was counted as, and when.
  Expando<(_What, DateTime)> _countedAs = Expando();
  GrpcClient? _client;
  bool Function() _isLoggedIn = () => false;
  Timer? _flushTimer;
  bool _uploading = false;

  /// When the last upload was tried.
  DateTime? _tried;

  /// Between one account signing out and the next signing in: what fails
  /// then may still be the first one's, and mustn't go under the next.
  bool _signedOut = false;

  @visibleForTesting
  List<AppFailure> get held => [
    for (final MapEntry(:key, :value) in _held.entries) _sent(key, value),
  ];

  @visibleForTesting
  bool get waiting => _flushTimer != null;

  @visibleForTesting
  void resetForTest() {
    detach();
    _held.clear();
    _tried = null;
    _signedOut = false;
    _countedAs = Expando();
  }

  /// Until this is called failures are counted but nothing is sent and no
  /// timer started, which is what tests want.
  void attach(GrpcClient client, {required bool Function() isLoggedIn}) {
    _client = client;
    _isLoggedIn = isLoggedIn;
    WidgetsBinding.instance.addObserver(this);
  }

  void detach() {
    WidgetsBinding.instance.removeObserver(this);
    _flushTimer?.cancel();
    _flushTimer = null;
    _client = null;
  }

  /// What failed before anyone was signed in was held for this moment.
  void onLogin() {
    _signedOut = false;
    unawaited(flush());
  }

  /// What is held belongs to the account that just left; it must not be
  /// sent under the next one.
  void onLogout() {
    _held.clear();
    _signedOut = true;
  }

  /// How well a line names what went wrong. The words for the person say
  /// only that something did, and the call only which one it was; what the
  /// app was doing says most.
  static int _saysMost(String tag) => switch (tag) {
    'Error' => 0,
    'gRPC' => 1,
    _ => 2,
  };

  /// Whether [error] is counted already: a call that fails is logged as the
  /// call, by what made it, and as the words the person is told. That is one
  /// failure, under the line that says most.
  bool _alreadyCounted(_What what, Object? error, DateTime at) {
    // These are the same object every time (and can't be looked up).
    if (error == null || error is Enum || error is String) return false;
    if (error is num || error is bool || error is Record) return false;
    final before = _countedAs[error];
    if (before != null &&
        before.$1 != what &&
        at.difference(before.$2).abs() < _sameFailure) {
      if (_saysMost(what.$1) <= _saysMost(before.$1.$1)) return true;
      final tally = _held[before.$1];
      // Sent already, or on its way.
      if (tally == null || _uploading) return true;
      if (--tally.count == 0) _held.remove(before.$1);
    }
    _countedAs[error] = (what, at);
    return false;
  }

  /// Count one more of what is held, without a line of its own; false when
  /// none like it is.
  bool again(String tag, String message, String kind, (String, int) at) {
    final tally = _held[(tag, message, kind, at.$1, at.$2)];
    if (tally == null) return false;
    tally
      ..count += 1
      ..lastAt = Clock.now();
    return true;
  }

  /// Count [entry], a warning or an error, with those like it.
  void add(LogEntry entry, {Object? error, (String, int) at = ('', 0)}) {
    if (_signedOut) return;
    final what = (entry.tag, entry.message, failureKind(error), at.$1, at.$2);
    if (_alreadyCounted(what, error, entry.timestamp)) return;
    var tally = _held[what];
    if (tally == null) {
      if (_held.length >= maxHeld) return;
      tally = _held[what] = _Tally(isExpectedFailure(error), entry);
    }
    tally
      ..count += 1
      ..latest = entry
      ..lastAt = entry.timestamp;
    _scheduleFlush();
  }

  void _scheduleFlush() {
    if (_client == null || _flushTimer != null || _uploading) return;
    if (_held.isEmpty || !_isLoggedIn()) return;
    final tried = _tried;
    final rested = tried == null ? _flushEvery : Clock.now().difference(tried);
    // The clock can be set back or on: never sooner than the one, nor later
    // than the other.
    final wait = _flushEvery - rested;
    _flushTimer = Timer(
      wait < _flushAfter
          ? _flushAfter
          : wait > _flushEvery
          ? _flushEvery
          : wait,
      () {
        _flushTimer = null;
        unawaited(flush());
      },
    );
  }

  static AppFailure _sent(_What what, _Tally tally) {
    final (tag, message, kind, file, line) = what;
    return AppFailure(
      tag: tag,
      message: message,
      kind: kind,
      file: file,
      line: line,
      expected: tally.expected,
      count: tally.count,
      firstAtMs: Int64(tally.first.timestamp.millisecondsSinceEpoch),
      lastAtMs: Int64(tally.lastAt.millisecondsSinceEpoch),
      log: _line(tally.latest),
    );
  }

  /// The entry as the log exports it, its stack on lines of its own.
  static String _line(LogEntry entry) {
    final fields = {...?entry.fields};
    final stack = fields.remove('stack');
    final text = LogEntry(
      timestamp: entry.timestamp,
      level: entry.level,
      tag: entry.tag,
      message: entry.message,
      fields: fields,
    ).toStructuredString();
    final whole = stack == null ? text : '$text\n$stack';
    return whole.substring(0, min(maxLog, whole.length));
  }

  Future<void> flush() async {
    final client = _client;
    if (client == null || _uploading) return;
    if (_held.isEmpty || !_isLoggedIn()) return;
    _flushTimer?.cancel();
    _flushTimer = null;
    _uploading = true;
    _tried = Clock.now();
    try {
      final batch = {for (final t in _held.values) t: t.count};
      await client.analyticsService.recordFailures(
        RecordFailuresRequest(failures: held),
        options: CallOptions(timeout: const Duration(seconds: 10)),
      );
      // What failed again meanwhile is left. After onLogout these tallies
      // are nobody's, and taking from them changes nothing.
      batch.forEach((tally, sent) => tally.count -= sent);
      _held.removeWhere((_, tally) => tally.count == 0);
    } on GrpcError catch (e) {
      // Said at debug, here and by LoggingInterceptor: a warning would be
      // one more to send.
      AppLogger.instance.debug(_tag, 'upload failed', {'code': e.codeName});
      // A server older than this app: nothing to send until it starts next.
      if (e.code == StatusCode.unimplemented) {
        detach();
        _held.clear();
      }
    } catch (e) {
      AppLogger.instance.debug(_tag, 'upload failed', {'error': '$e'});
    } finally {
      _uploading = false;
    }
    _scheduleFlush();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The app may not come back.
    if (state == AppLifecycleState.paused) unawaited(flush());
  }
}
