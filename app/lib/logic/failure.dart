/// What a failure in the log is, for counting it with others like it
/// (`failure_reporter.dart`): its kind, whether it was to be expected, and
/// where in our code it came from.
library;

import 'dart:async' show TimeoutException;
import 'dart:io' show HttpException, SocketException, TlsException;

import 'package:credential_manager/credential_manager.dart'
    show CredentialException;
import 'package:flutter/services.dart' show PlatformException;
import 'package:grpc/grpc.dart' show GrpcError, StatusCode;
import 'package:passkeys/exceptions.dart' as passkeys;

import '../services/health_service.dart' show HealthWriteResult;
import '../services/local_core.dart' show CoreException;
import 'say_error.dart' show SaidError, reasonHeader;

/// What the server says to an app older than it takes.
const updateRequiredMessage = 'app_update_required';

/// What is only worth a line in the log, where no error says so itself:
/// given as the error, it marks the line as expected ([isExpectedFailure]).
enum Expected {
  /// The link found dead, as it is whenever the signal goes.
  noSignal,

  /// The server wants a newer app, and the person is told.
  oldApp,

  /// No Health on this phone.
  noHealth,

  /// Said to the person: what went wrong is a line of its own.
  said,
}

/// The error's type and code: "PlatformException:invalid_sound". One of our
/// own enums (why something was given up, say) is its type and name.
String failureKind(Object? error) {
  if (error == null) return '';
  final code = switch (error) {
    PlatformException() => error.code,
    GrpcError() => [
      error.codeName,
      if (error.message == updateRequiredMessage) updateRequiredMessage,
      if (_connectionLost(error)) 'connection_lost',
      ?error.trailers?[reasonHeader],
    ].join(':'),
    CoreException() => error.code,
    CredentialException() => '${error.code}',
    passkeys.UnhandledAuthenticatorException() => error.code,
    Enum() => error.name,
    _ => '',
  };
  final kind = code.isEmpty
      ? '${error.runtimeType}'
      : '${error.runtimeType}:$code';
  final plain = kind.replaceAll(RegExp(r'[^A-Za-z0-9_:.-]+'), '_');
  return plain.length > 80 ? plain.substring(0, 80) : plain;
}

/// The error as the log says it. Never what was being read when it failed
/// (a FormatException quotes it) or what a passkey provider passed along.
String failureText(Object error) {
  try {
    return switch (error) {
      GrpcError() => '${error.codeName}: ${error.message}',
      FormatException() =>
        'FormatException: ${error.message}'
            '${error.offset == null ? '' : ' (at ${error.offset})'}',
      CredentialException() =>
        'CredentialException(${error.code}, ${error.message})',
      passkeys.UnhandledAuthenticatorException() =>
        'UnhandledAuthenticatorException(${error.code}, ${error.message})',
      Enum() => error.name,
      _ => error.toString(),
    };
  } catch (_) {
    // An error that can't even be said.
    return '${error.runtimeType}';
  }
}

/// A call whose connection went from under it: grpc-dart gives what HTTP/2 or
/// the socket said as UNKNOWN, only its words telling it from a failure of the
/// server's. HTTP/2's code is 10 when the socket dropped, and 0 when it was
/// this app that ended the connection to dial again
/// (`GrpcClient.resetChannel`).
bool _connectionLost(GrpcError error) =>
    error.code == StatusCode.unknown &&
    _lostConnection.hasMatch(error.message ?? '');

final _lostConnection = RegExp(
  r'^HTTP/2 .*forcefully.*\(errorCode: (0|10)\)$|'
  r'^(Socket|Tls|Handshake|Http)Exception\b',
);

/// Codes a platform gives for a prompt closed, or something the person
/// hasn't allowed or their phone hasn't got.
const _expectedCodes = {
  'cancelled',
  'canceled',
  'denied',
  'unavailable',
  'permission_denied',
  'exact_alarms_not_permitted',
  // The phone's push token (push_service.dart).
  'no_network',
  'no_play_services',
};

/// Nothing to fix: no signal, a wait that ran out, a prompt closed, a
/// permission not given, or an answer the app has words for. The one place
/// that decides it. These are kept apart from the rest on the stats page and
/// alert nobody.
bool isExpectedFailure(Object? error) => switch (error) {
  Expected() ||
  SaidError() ||
  TimeoutException() ||
  SocketException() ||
  TlsException() ||
  HttpException() ||
  passkeys.PasskeyAuthCancelledException() ||
  passkeys.NoCredentialsAvailableException() ||
  passkeys.TimeoutException() => true,
  GrpcError() =>
    const {
          StatusCode.unavailable,
          StatusCode.deadlineExceeded,
          StatusCode.cancelled,
          StatusCode.unauthenticated,
        }.contains(error.code) ||
        error.message == updateRequiredMessage ||
        _connectionLost(error) ||
        error.trailers?[reasonHeader] != null,
  // credential_manager's: cancelled, and no passkey to offer.
  CredentialException() => const {201, 202, 203}.contains(error.code),
  // A file picked to import that can't be. Not `file_damaged`: that is said
  // of this phone's own account too.
  CoreException() => const {
    'file_not_ours',
    'file_old',
    'file_other_account',
  }.contains(error.code),
  PlatformException() => _expectedCodes.contains(error.code.toLowerCase()),
  // A finished workout Health won't take: not allowed, or there is none.
  HealthWriteResult.refused => true,
  _ => false,
};

final _ownFrame = RegExp(r'package:schlift/([A-Za-z0-9_/]+\.dart):(\d+)');

/// The first of our own code in [stack]: its file under lib/, and the line.
/// Empty and 0 when none of it is ours.
(String, int) ownFrame(String? stack) {
  final m = stack == null ? null : _ownFrame.firstMatch(stack);
  return m == null ? ('', 0) : (m[1]!, int.parse(m[2]!));
}
