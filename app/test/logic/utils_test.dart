import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:grpc/grpc.dart' show GrpcError, StatusCode;
import 'package:passkeys/exceptions.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/logic/utils.dart';
import 'package:schlift/logic/say_error.dart';
import 'package:schlift/services/local_core.dart' show CoreException;
import 'package:schlift/providers/auth_provider.dart' show formatAuthError;

void main() {
  test('a date axis never says a date twice', () {
    // A day: the ends differ, the middle is one of them.
    expect(
      spanAxisLabels(
        DateTime(2026, 12, 4, 18),
        DateTime(2026, 12, 5, 18),
        withYear: false,
      ),
      ['Dec 4', null, 'Dec 5'],
    );
    // Two days: all three.
    expect(
      spanAxisLabels(
        DateTime(2026, 12, 3, 18),
        DateTime(2026, 12, 5, 18),
        withYear: false,
      ),
      ['Dec 3', 'Dec 4', 'Dec 5'],
    );
    // Hours, inside a day: the one date.
    expect(
      spanAxisLabels(
        DateTime(2026, 12, 5, 8),
        DateTime(2026, 12, 5, 18),
        withYear: false,
      ),
      ['Dec 5', null, null],
    );
    // Over a year: months, none repeated.
    expect(
      spanAxisLabels(
        DateTime(2025, 1, 10),
        DateTime(2026, 12, 5),
        withYear: true,
      ),
      ["Jan '25", "Dec '25", "Dec '26"],
    );
  });

  test('a passkey error never shows the platform\'s words', () {
    expect(
      formatPasskeyError(DomainNotAssociatedException('rpId not associated')),
      copy.passkeyErrors.failed,
    );
  });

  test('no error shows words that are not ours', () {
    const raw = 'rpc error: table users is locked';
    for (final e in <Object>[
      for (var code = 1; code <= 16; code++) GrpcError.custom(code, raw),
      const GrpcError.custom(StatusCode.notFound, raw, null, null, {
        'x-reason': 'a_reason_from_a_newer_server',
      }),
      const CoreException('storage', raw),
      const CoreException('invalid_argument', raw),
      const CoreException('a_new_code', raw),
      PlatformException(code: 'x', message: raw),
      Exception(raw),
      StateError(raw),
    ]) {
      expect(sayError(e), isNot(contains('rpc')), reason: '$e');
      expect(sayError(e), isNot(contains('locked')), reason: '$e');
      expect(formatAuthError(e), isNot(contains('locked')), reason: '$e');
    }
  });

  test('a reason the server names picks its words', () {
    expect(
      sayError(
        const GrpcError.custom(
          StatusCode.resourceExhausted,
          'asked again too soon',
          null,
          null,
          {'x-reason': 'asked_recently'},
        ),
      ),
      copy.errors.askedRecently,
    );
  });

  test('no connection, our fault and a taken name are said plainly', () {
    expect(
      formatAuthError(const GrpcError.unavailable('Error connecting: …')),
      copy.errors.offline,
    );
    expect(
      formatAuthError(const GrpcError.internal('database is locked')),
      copy.errors.broken,
    );
    expect(
      formatAuthError(
        const GrpcError.custom(
          StatusCode.alreadyExists,
          'User already exists',
          null,
          null,
          {'x-reason': 'name_taken'},
        ),
      ),
      copy.login.usernameTaken,
    );
  });

  test('a refused sign-in is said in the app\'s words where it knows why', () {
    final e = copy.passkeyErrors;
    // The passkey is no account's; the passkey manager didn't verify.
    expect(
      formatAuthError(const GrpcError.notFound('server words')),
      e.unknown,
    );
    expect(
      formatAuthError(const GrpcError.failedPrecondition('server words')),
      e.notVerified,
    );
    // The passkey manager already holds one of the account's passkeys.
    expect(
      formatAuthError(ExcludeCredentialsCanNotBeRegisteredException()),
      e.alreadyHeld,
    );
    // A replacement passkey nobody has approved yet.
    expect(
      formatAuthError(
        const GrpcError.custom(
          StatusCode.permissionDenied,
          'server words',
          null,
          null,
          {'x-recovery-request': 'r1'},
        ),
      ),
      e.notApproved,
    );
    // A refusal of that kind for any other reason is said generally.
    expect(
      formatAuthError(const GrpcError.permissionDenied('not for you')),
      copy.errors.refused,
    );
    // A sign-in refused is the passkey's fault, not a lapsed session.
    expect(
      formatAuthError(const GrpcError.unauthenticated('Try again.')),
      copy.passkeyErrors.failed,
    );
  });

  group('calendarDaysBetween', () {
    test('counts dates, not elapsed time', () {
      expect(
        calendarDaysBetween(DateTime(2026, 3, 1, 23, 59), DateTime(2026, 3, 2)),
        1,
      );
      expect(
        calendarDaysBetween(DateTime(2026, 3, 2, 8), DateTime(2026, 3, 2, 20)),
        0,
      );
      expect(
        calendarDaysBetween(DateTime(2026, 3, 9), DateTime(2026, 3, 2)),
        -7,
      );
    });
    // Across a daylight-saving change: dst_test.dart.
  });

  test('shortMonth and monthYear', () {
    expect(shortMonth(DateTime(2026, 9, 3)), 'Sep');
    expect(monthYear(DateTime(2026, 9, 3)), 'September 2026');
  });
}
