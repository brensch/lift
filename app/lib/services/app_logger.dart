import 'dart:async';
import 'dart:collection';
import 'dart:developer' as developer;
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path_provider/path_provider.dart';

import '../gen/native/api/logs.dart' as native;
import 'failure_reporter.dart';
import 'local_core.dart';
import '../logic/clock.dart';
import '../logic/failure.dart';

enum LogLevel { debug, info, warn, error }

class LogEntry {
  /// Its place in the log file; 0 for one only in memory.
  final int id;
  final DateTime timestamp;
  final LogLevel level;
  final String tag;
  final String message;
  final Map<String, dynamic>? fields;

  LogEntry({
    this.id = 0,
    required this.timestamp,
    required this.level,
    required this.tag,
    required this.message,
    this.fields,
  });

  String get levelName => level.name.toUpperCase();

  String toStructuredString() {
    final buf = StringBuffer();
    final ts = timestamp.toIso8601String();
    buf.write('$ts [$levelName] $tag: $message');
    if (fields != null && fields!.isNotEmpty) {
      buf.write(' ');
      buf.write(AppLogger._encode(fields!));
    }
    return buf.toString();
  }

  @override
  String toString() => toStructuredString();
}

/// The app's log. Each entry goes to the debugger at once and, once
/// [attach] has opened the log file (logs.sqlite beside the accounts), into
/// it within a second: a warning or error straight away. The file keeps
/// warnings and errors for good and the latest megabyte of debug and info
/// (see app/native/src/logs.rs). Until it's open (and in tests, where it
/// never is) the latest [maxEntries] are kept in memory; from then on what is
/// read is read from the file, and memory holds only what isn't written yet.
///
/// Warnings and errors are also sent to the server (`failure_reporter.dart`),
/// each counted with others of its tag, message and kind of error. So a
/// message is constant words saying what couldn't be done; what varies goes
/// in the error and the fields. None of it may be a secret ([keepOut]).
class AppLogger {
  static final AppLogger _instance = AppLogger._();
  static AppLogger get instance => _instance;

  static const int maxEntries = 2000;

  /// How long an info or debug entry waits to be written with others.
  static const _flushAfter = Duration(seconds: 1);

  /// What is read until the file is open.
  final _entries = ListQueue<LogEntry>();

  @visibleForTesting
  int get inMemory => _entries.length + _pending.length;

  /// Logged and not yet in the file.
  final _pending = <LogEntry>[];
  bool _attached = false;
  Timer? _flushTimer;
  Future<void>? _flushing;

  AppLogger._();

  /// What must never be in a warning or an error, whatever an error quotes:
  /// this phone's session and push tokens, and invite tokens.
  final _secrets = <String>{};

  /// Leave [secret] out of every warning and error from now on.
  void keepOut(String? secret) {
    // Shorter is no token, and would blank ordinary words.
    if (secret != null && secret.length >= 8) _secrets.add(secret);
  }

  static final _inviteLink = RegExp(r'\bjoin=[^&\s"]+');

  String _withoutSecrets(String text) {
    var out = text.replaceAll(_inviteLink, 'join=[removed]');
    for (final secret in _secrets) {
      out = out.replaceAll(secret, '[removed]');
    }
    return out;
  }

  bool get persisted => _attached;

  /// Open the log file and write what was logged before it was open.
  Future<void> attach() async {
    if (_attached) return;
    try {
      await LocalCore.init();
      final dir = await getApplicationSupportDirectory();
      await native.openLogs(path: '${dir.path}/logs.sqlite');
      _attached = true;
      _entries.clear();
      await flush();
    } catch (e) {
      developer.log('log file not opened: $e', name: 'Schlift/Logs');
    }
  }

  void _add(
    LogLevel level,
    String tag,
    String message, [
    Map<String, dynamic>? fields,
  ]) => _keep(
    LogEntry(
      timestamp: Clock.now(),
      level: level,
      tag: tag,
      message: message,
      fields: fields,
    ),
  );

  void _keep(LogEntry entry) {
    final level = entry.level;
    developer.log(
      entry.toStructuredString(),
      name: 'Schlift/${entry.tag}',
      level: switch (level) {
        LogLevel.debug => 500,
        LogLevel.info => 800,
        LogLevel.warn => 900,
        LogLevel.error => 1000,
      },
    );
    _pending.add(entry);
    if (!_attached) {
      _entries.addLast(entry);
      if (_entries.length > maxEntries) _entries.removeFirst();
      if (_pending.length > maxEntries) _pending.removeAt(0);
      return;
    }
    if (level.index >= LogLevel.warn.index) {
      unawaited(flush());
    } else {
      _flushTimer ??= Timer(_flushAfter, () => unawaited(flush()));
    }
  }

  /// Write what's waiting to the file now (as the app goes to the
  /// background, say).
  Future<void> flush() async {
    _flushTimer?.cancel();
    _flushTimer = null;
    if (!_attached) return;
    await _flushing;
    if (_pending.isEmpty) return;
    final batch = List<LogEntry>.of(_pending);
    _pending.clear();
    final done = native
        .appendLogs(
          lines: [
            for (final e in batch)
              native.LogLine(
                atMs: e.timestamp.millisecondsSinceEpoch,
                level: e.level.index,
                tag: e.tag,
                message: e.message,
                fields: e.fields == null || e.fields!.isEmpty
                    ? ''
                    : _encode(e.fields!),
              ),
          ],
        )
        .catchError((Object e) {
          developer.log('log write failed: $e', name: 'Schlift/Logs');
        });
    _flushing = done;
    await done;
  }

  static String _encode(Map<String, dynamic> fields) =>
      json.encode(fields, toEncodable: (v) => v.toString());

  /// Up to [limit] entries at [minLevel] or above, newest first, older than
  /// the one numbered [before] (0 for the newest), with [tag] and containing
  /// [text] when given.
  Future<List<LogEntry>> read({
    LogLevel minLevel = LogLevel.debug,
    String? tag,
    String text = '',
    int before = 0,
    int limit = 200,
  }) async {
    if (!_attached) {
      final needle = text.toLowerCase();
      return _entries
          .toList()
          .reversed
          .where(
            (e) =>
                e.level.index >= minLevel.index &&
                (tag == null || e.tag == tag) &&
                (needle.isEmpty ||
                    e.toStructuredString().toLowerCase().contains(needle)),
          )
          .take(limit)
          .toList();
    }
    await flush();
    final rows = await native.readLogs(
      minLevel: minLevel.index,
      tag: tag ?? '',
      text: text,
      before: before,
      limit: limit,
    );
    return [
      for (final r in rows)
        LogEntry(
          id: r.id,
          timestamp: DateTime.fromMillisecondsSinceEpoch(r.atMs),
          level: LogLevel.values[r.level.clamp(0, LogLevel.values.length - 1)],
          tag: r.tag,
          message: r.message,
          fields: r.fields.isEmpty
              ? null
              : json.decode(r.fields) as Map<String, dynamic>,
        ),
    ];
  }

  Future<void> clear() async {
    _entries.clear();
    _pending.clear();
    if (_attached) await native.clearLogs();
  }

  /// Every entry at [minLevel] or above, oldest first, one per line.
  Future<String> export({LogLevel minLevel = LogLevel.debug}) async {
    final all = <LogEntry>[];
    var before = 0;
    while (true) {
      final page = await read(minLevel: minLevel, before: before, limit: 1000);
      all.addAll(page);
      if (page.length < 1000 || !_attached) break;
      before = page.last.id;
    }
    return all.reversed.map((e) => e.toStructuredString()).join('\n');
  }

  /// Every entry logged in the last [window], oldest first, one per line:
  /// what a bug report sends.
  Future<String> since(Duration window) async {
    final cutoff = Clock.now().subtract(window);
    final recent = <LogEntry>[];
    var before = 0;
    while (true) {
      final page = await read(before: before, limit: 500);
      recent.addAll(page.takeWhile((e) => !e.timestamp.isBefore(cutoff)));
      final reachedCutoff = page.any((e) => e.timestamp.isBefore(cutoff));
      if (reachedCutoff || page.length < 500 || !_attached) break;
      before = page.last.id;
    }
    return recent.reversed.map((e) => e.toStructuredString()).join('\n');
  }

  void debug(String tag, String message, [Map<String, dynamic>? fields]) =>
      _add(LogLevel.debug, tag, message, fields);

  void info(String tag, String message, [Map<String, dynamic>? fields]) =>
      _add(LogLevel.info, tag, message, fields);

  void warn(
    String tag,
    String message, {
    Object? error,
    Map<String, dynamic>? fields,
  }) => _failed(LogLevel.warn, tag, message, error, fields);

  void error(
    String tag,
    String message, {
    Object? error,
    Map<String, dynamic>? fields,
  }) => _failed(LogLevel.error, tag, message, error, fields);

  void _failed(
    LogLevel level,
    String tag,
    String message,
    Object? error,
    Map<String, dynamic>? fields,
  ) {
    final entry = _failure(level, tag, message, error, fields);
    _keep(entry);
    FailureReporter.instance.add(entry, error: error);
  }

  LogEntry _failure(
    LogLevel level,
    String tag,
    String message,
    Object? error,
    Map<String, dynamic>? fields,
  ) => LogEntry(
    timestamp: Clock.now(),
    level: level,
    tag: tag,
    message: message,
    fields: {
      if (error != null) 'error': _withoutSecrets(failureText(error)),
      for (final MapEntry(:key, :value) in (fields ?? const {}).entries)
        key: value is String ? _withoutSecrets(value) : value,
    },
  );

  /// How often each error nothing caught has been written to the log.
  final _uncaught = <(String, String, int), int>{};
  static const _maxUncaughtWritten = 10;

  /// Those written that often: where each came from, by its kind and words,
  /// and when its stack was last read.
  final _repeating =
      <(String kind, String said), ({(String, int) at, DateTime read})>{};
  static const _maxRepeating = 20;

  /// How long one of the same kind and words is taken to be the same again.
  static const _repeatsFor = Duration(seconds: 1);

  /// An error nothing caught (`uncaught_errors.dart`). One thrown over and over
  /// (every frame, say) is written the first [_maxUncaughtWritten] times;
  /// all are counted. Turning a stack into text is slow, so from then on it
  /// is done once a second, not each time.
  void uncaught(Object error, StackTrace? stack) {
    const tag = 'App', message = 'uncaught';
    final kind = failureKind(error);
    final now = Clock.now();
    final said = failureText(error);
    if (_repeating[(kind, said)] case final r?
        when now.difference(r.read).abs() < _repeatsFor &&
            FailureReporter.instance.again(tag, message, kind, r.at)) {
      return;
    }
    final text = stack?.toString();
    final at = ownFrame(text);
    final times = _uncaught.update(
      (kind, at.$1, at.$2),
      (n) => n + 1,
      ifAbsent: () => 1,
    );
    final entry = _failure(LogLevel.error, tag, message, error, {
      'stack': ?text,
    });
    if (times <= _maxUncaughtWritten) {
      _keep(entry);
    } else {
      if (_repeating.length >= _maxRepeating) _repeating.clear();
      _repeating[(kind, said)] = (at: at, read: now);
    }
    FailureReporter.instance.add(entry, error: error, at: at);
  }
}
