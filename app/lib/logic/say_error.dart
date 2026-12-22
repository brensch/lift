import 'package:flutter/services.dart' show PlatformException;
import 'package:grpc/grpc.dart' show GrpcError, StatusCode;

import '../gen/copy.dart';
import '../services/app_logger.dart';
import '../services/local_core.dart' show CoreException;

/// An error that already knows its words, from copy.yaml.
abstract class SaidError implements Exception {
  const SaidError();
  String get words;
  @override
  String toString() => words;
}

/// The trailer a server refusal names its reason in (`refused` in
/// src/server/support.rs).
const reasonHeader = 'x-reason';

/// What went wrong, as the person reads it: always the owner's words from
/// copy.yaml, never the server's, the core's or the platform's. Those go to
/// the log, which a bug report carries. Every error shown goes through here
/// (scripts/check_app_text.py).
String sayError(Object error) {
  if (error is SaidError) return error.words;
  AppLogger.instance.warn('Error', 'said in other words', {
    'error': error is GrpcError
        ? '${error.codeName}: ${error.message}'
        : '$error',
  });
  final t = copy.errors;
  return switch (error) {
    GrpcError() =>
      _sayReason(error.trailers?[reasonHeader]) ?? _sayStatus(error),
    CoreException() => switch (error.code) {
      'file_not_ours' => t.fileNotOurs,
      'file_old' => t.fileOld,
      'file_damaged' => t.fileDamaged,
      'file_other_account' => t.importOtherAccount,
      'account_changed' => t.accountChanged,
      'not_found' => t.gone,
      'invalid_argument' || 'failed_precondition' => t.refused,
      _ => t.phone,
    },
    PlatformException() => t.phone,
    _ => t.broken,
  };
}

/// A reason this app has words for, or null: a newer server may name one it
/// doesn't.
String? _sayReason(String? reason) {
  final t = copy.errors;
  return switch (reason) {
    'name_taken' => copy.login.usernameTaken,
    'bad_username' => copy.login.badUsername,
    'last_passkey' => copy.passkeyErrors.last,
    'unknown_invite' => copy.invite.invalid,
    'own_invite' => t.ownInvite,
    'not_trained_together' => t.notTrainedTogether,
    'not_let_in' => t.notLetIn,
    'already_asked' => t.alreadyAsked,
    'asked_recently' => t.askedRecently,
    'too_many_reports' => t.tooManyReports,
    'too_many_quotes' => t.tooManyQuotes,
    'not_friends' => t.notLetIn,
    'not_training' => t.notTraining,
    'motivated_recently' => t.motivatedRecently,
    _ => null,
  };
}

String _sayStatus(GrpcError error) {
  final t = copy.errors;
  return switch (error.code) {
    StatusCode.unavailable || StatusCode.deadlineExceeded => t.offline,
    StatusCode.resourceExhausted => t.tooMany,
    StatusCode.unauthenticated => t.signedOut,
    StatusCode.notFound => t.gone,
    StatusCode.invalidArgument ||
    StatusCode.failedPrecondition ||
    StatusCode.permissionDenied ||
    StatusCode.alreadyExists => t.refused,
    _ => t.broken,
  };
}
