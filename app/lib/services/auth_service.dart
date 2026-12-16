import 'dart:async' show unawaited;
import 'dart:convert';
import 'dart:io' show Platform;
import 'package:credential_manager/credential_manager.dart' as cm;
import 'package:grpc/grpc.dart' show CallOptions, GrpcError, StatusCode;
import 'package:passkeys/authenticator.dart';
import 'package:passkeys/types.dart';
import '../gen/workout/v1/auth.pbgrpc.dart';
import 'app_logger.dart';
import 'grpc_client.dart';

class AuthResponse {
  final String sessionToken;
  final String userId;
  final String username;

  AuthResponse({
    required this.sessionToken,
    required this.userId,
    required this.username,
  });
}

class AuthService {
  final GrpcClient grpcClient;
  final PasskeyAuthenticator _authenticator = PasskeyAuthenticator();
  final cm.CredentialManager _credentialManager = cm.CredentialManager();
  static const Duration _passkeyOpTimeout = Duration(seconds: 45);

  /// How long the device's passkey sheet may stay open. Long enough to
  /// unlock a password manager and pick a passkey; well inside the five
  /// minutes the server keeps the challenge.
  static const Duration _passkeyPromptTimeout = Duration(minutes: 2);
  bool _credentialManagerInitialized = false;

  AuthService({required this.grpcClient});

  Future<void> _ensureCredentialManager() async {
    if (!Platform.isAndroid || _credentialManagerInitialized) return;
    await _credentialManager.init(preferImmediatelyAvailableCredentials: false);
    _credentialManagerInitialized = true;
  }

  Future<AuthResponse> testLogin(String username) async {
    final response = await grpcClient.authService.testLogin(
      TestLoginRequest(username: username),
    );

    return AuthResponse(
      sessionToken: response.sessionToken,
      userId: response.userId,
      username: response.username,
    );
  }

  Future<AuthResponse> passkeyRegister(String username) async {
    AppLogger.instance.info('Auth', 'passkeyRegister', {
      'phase': 'start',
      'username': username,
    });
    // Step 1: Get registration challenge from server
    final startResponse = await grpcClient.authService
        .registerStart(RegisterStartRequest(username: username))
        .timeout(
          _passkeyOpTimeout,
          onTimeout: () => throw Exception(
            'Timed out starting passkey registration. Check your connection and try again.',
          ),
        );
    AppLogger.instance.info('Auth', 'passkeyRegister', {
      'phase': 'registerStartDone',
      'userId': startResponse.userId,
    });

    // Step 2: Create passkey credential via platform API
    // Server wraps options under "publicKey" key
    final credential = await _reportingDeviceFailure(
      startResponse.userId,
      () => _createPasskey(startResponse.optionsJson),
    );
    AppLogger.instance.info('Auth', 'passkeyRegister', {
      'phase': 'registerPromptDone',
      'credentialId': credential.id,
    });

    // Step 3: Send credential back to server
    final finishResponse = await grpcClient.authService
        .registerFinish(
          RegisterFinishRequest(
            userId: startResponse.userId,
            credentialJson: jsonEncode(credential.toJson()),
            name: 'signup key',
          ),
        )
        .timeout(
          _passkeyOpTimeout,
          onTimeout: () => throw Exception(
            'Timed out finishing passkey registration. Try again.',
          ),
        );
    AppLogger.instance.info('Auth', 'passkeyRegister', {
      'phase': 'registerFinishDone',
      'userId': finishResponse.userId,
    });

    return AuthResponse(
      sessionToken: finishResponse.sessionToken,
      userId: finishResponse.userId,
      username: finishResponse.username,
    );
  }

  /// Signs in with a passkey. With no [username] any passkey of ours may
  /// answer (it must be discoverable); with one, the server names that
  /// account's passkeys, so one that isn't discoverable answers too.
  Future<AuthResponse> passkeyLogin({String? username}) async {
    AppLogger.instance.info('Auth', 'passkeyLogin', {
      'phase': 'start',
      'named': username != null,
    });
    try {
      // Step 1: Get authentication challenge from server
      final startResponse = await grpcClient.authService
          .loginStart(LoginStartRequest(username: username))
          .timeout(
            _passkeyOpTimeout,
            onTimeout: () => throw Exception(
              'Timed out starting passkey login. Check your connection and try again.',
            ),
          );
      AppLogger.instance.info('Auth', 'passkeyLogin', {
        'phase': 'loginStartDone',
        'challengeId': startResponse.challengeId,
        'options': _authOptionsSummary(startResponse.optionsJson),
      });

      // Step 2: Get passkey credential via platform API
      // Server wraps options under "publicKey" key
      final credential = await _reportingDeviceFailure(
        startResponse.challengeId,
        () =>
            (Platform.isAndroid
                    ? _androidAuthenticate(startResponse.optionsJson)
                    : _authenticateWithPasskeys(startResponse.optionsJson))
                .timeout(
                  _passkeyPromptTimeout,
                  onTimeout: () => throw _PasskeyPromptTimeout(
                    "login timed out. if you didn't see a popup you have too many passkeys for this app, delete them all. if you did, the backend is broken.",
                  ),
                ),
      );
      AppLogger.instance.info('Auth', 'passkeyLogin', {
        'phase': 'authenticateDone',
        'credentialId': credential.id,
      });

      // Step 3: Send credential back to server
      try {
        final finishResponse = await grpcClient.authService
            .loginFinish(
              LoginFinishRequest(
                challengeId: startResponse.challengeId,
                credentialJson: jsonEncode(credential.toJson()),
              ),
            )
            .timeout(
              _passkeyOpTimeout,
              onTimeout: () => throw Exception(
                'Timed out finishing passkey login. Try again.',
              ),
            );
        AppLogger.instance.info('Auth', 'passkeyLogin', {
          'phase': 'loginFinishDone',
          'userId': finishResponse.userId,
        });

        return AuthResponse(
          sessionToken: finishResponse.sessionToken,
          userId: finishResponse.userId,
          username: finishResponse.username,
        );
      } on GrpcError catch (error) {
        // No account holds this passkey (the account or the passkey was
        // deleted, or its sign-up never finished): have the passkey manager
        // drop it, so it stops being offered.
        if (error.code == StatusCode.notFound) {
          unawaited(
            _forgetPasskey(
              _publicKeyOptions(startResponse.optionsJson)['rpId'],
              credential.id,
            ),
          );
        }
        rethrow;
      }
    } catch (error) {
      AppLogger.instance.error('Auth', 'passkeyLogin', {
        'phase': 'failed',
        'error': error.toString(),
      });
      rethrow;
    }
  }

  /// Runs the on-device half of a passkey ceremony. If it dies there, the
  /// server would only ever see a Start with no Finish, so tell it why —
  /// that is how "passkeys are broken on platform X" becomes visible. The
  /// report is best-effort and the original error always propagates.
  Future<T> _reportingDeviceFailure<T>(
    String attemptId,
    Future<T> Function() ceremony,
  ) async {
    try {
      return await ceremony();
    } catch (error) {
      final reason = _failureReason(error);
      AppLogger.instance.warn('Auth', 'deviceCeremonyFailed', {
        'reason': reason.name,
      });
      unawaited(
        grpcClient.authService
            .reportAuthFailure(
              ReportAuthFailureRequest(attemptId: attemptId, reason: reason),
            )
            .then((_) {}, onError: (_) {}),
      );
      rethrow;
    }
  }

  static AuthFailureReason _failureReason(Object error) {
    if (error is PasskeyAuthCancelledException) {
      return AuthFailureReason.AUTH_FAILURE_REASON_CANCELLED;
    }
    if (error is NoCredentialsAvailableException ||
        error is _NoPasskeyReturned) {
      return AuthFailureReason.AUTH_FAILURE_REASON_NO_CREDENTIAL;
    }
    if (error is DeviceNotSupportedException ||
        error is PasskeyUnsupportedException ||
        error is MissingGoogleSignInException ||
        error is SyncAccountNotAvailableException ||
        error is NoCreateOptionException) {
      return AuthFailureReason.AUTH_FAILURE_REASON_UNSUPPORTED;
    }
    if (error is _PasskeyPromptTimeout || error is TimeoutException) {
      return AuthFailureReason.AUTH_FAILURE_REASON_TIMEOUT;
    }
    if (error is cm.CredentialException) {
      // credential_manager's numeric codes.
      return switch (error.code) {
        201 => AuthFailureReason.AUTH_FAILURE_REASON_CANCELLED,
        202 || 203 => AuthFailureReason.AUTH_FAILURE_REASON_NO_CREDENTIAL,
        207 || 209 => AuthFailureReason.AUTH_FAILURE_REASON_UNSUPPORTED,
        _ => AuthFailureReason.AUTH_FAILURE_REASON_PLATFORM_ERROR,
      };
    }
    if (error is AuthenticatorException) {
      return AuthFailureReason.AUTH_FAILURE_REASON_PLATFORM_ERROR;
    }
    return AuthFailureReason.AUTH_FAILURE_REASON_OTHER;
  }

  Future<_CredentialJsonCarrier> _androidAuthenticate(
    String optionsJson,
  ) async {
    await _ensureCredentialManager();
    final json = _publicKeyOptions(optionsJson);
    AppLogger.instance.info('Auth', 'androidAuthenticate', {
      'phase': 'start',
      'options': {
        'rpId': json['rpId'],
        'timeout': json['timeout'],
        'userVerification': json['userVerification'],
        'allowCredentialsCount':
            (json['allowCredentials'] as List?)?.length ?? 0,
      },
    });
    final credentials = await _credentialManager.getCredentials(
      passKeyOption: cm.CredentialLoginOptions.fromJson(json),
      fetchOptions: cm.FetchOptionsAndroid(passKey: true),
    );
    final credential = credentials.publicKeyCredential;
    if (credential == null) {
      AppLogger.instance.warn('Auth', 'androidAuthenticate', {
        'phase': 'noCredential',
      });
      throw _NoPasskeyReturned('No passkey credential returned by Android.');
    }
    AppLogger.instance.info('Auth', 'androidAuthenticate', {
      'phase': 'done',
      'credentialId': credential.id,
      'hasAuthenticatorData':
          credential.response?.authenticatorData?.isNotEmpty == true,
      'hasSignature': credential.response?.signature?.isNotEmpty == true,
      'hasUserHandle': credential.response?.userHandle?.isNotEmpty == true,
    });
    return _CredentialJsonCarrier(_stripNulls(credential.toJson()));
  }

  Future<_CredentialJsonCarrier> _authenticateWithPasskeys(
    String optionsJson,
  ) async {
    AppLogger.instance.info('Auth', 'iosWebAuthenticate', {
      'phase': 'start',
      'options': _authOptionsSummary(optionsJson),
    });
    final credential = await _authenticator.authenticate(
      _authenticateRequestFromOptions(optionsJson),
    );
    AppLogger.instance.info('Auth', 'iosWebAuthenticate', {
      'phase': 'done',
      'credentialId': credential.id,
    });
    return _CredentialJsonCarrier(_stripNulls(credential.toJson()));
  }

  Future<List<PasskeyInfo>> listPasskeys() async {
    final response = await grpcClient.authService.listPasskeys(
      ListPasskeysRequest(),
    );
    return response.passkeys;
  }

  Future<void> addPasskey(String name) async {
    final startResponse = await grpcClient.authService
        .addPasskeyStart(AddPasskeyStartRequest())
        .timeout(
          _passkeyOpTimeout,
          onTimeout: () => throw Exception(
            'Timed out starting add-passkey flow. Check your connection and try again.',
          ),
        );

    final credential = await _createPasskey(startResponse.optionsJson);

    await grpcClient.authService
        .addPasskeyFinish(
          AddPasskeyFinishRequest(
            credentialJson: jsonEncode(credential.toJson()),
            name: name,
          ),
        )
        .timeout(
          _passkeyOpTimeout,
          onTimeout: () => throw Exception(
            'Timed out finishing add-passkey flow. Try again.',
          ),
        );
  }

  /// The device's half of making a passkey. A sheet left open past
  /// [_passkeyPromptTimeout] is given up on; a passkey it goes on to make
  /// belongs to nothing, so the passkey manager is told to drop it.
  Future<RegisterResponseType> _createPasskey(String optionsJson) {
    final request = _registerRequestFromOptions(optionsJson);
    final prompt = _authenticator.register(request);
    return prompt.timeout(
      _passkeyPromptTimeout,
      onTimeout: () {
        unawaited(
          prompt.then<void>(
            (late) => _forgetPasskey(request.relyingParty.id, late.id),
            onError: (Object _) {},
          ),
        );
        throw _PasskeyPromptTimeout(
          'Timed out waiting for device passkey prompt. Try again.',
        );
      },
    );
  }

  /// Tell the passkey manager a passkey is no account's, so it stops
  /// offering it. A hint: only newer systems act on it, and nothing depends
  /// on it having worked.
  Future<void> _forgetPasskey(Object? rpId, String? credentialId) async {
    if (rpId is! String || credentialId == null || credentialId.isEmpty) {
      return;
    }
    try {
      await _authenticator.signalUnknownCredential(
        SignalUnknownCredentialRequestType(
          relyingPartyId: rpId,
          credentialId: credentialId,
        ),
      );
      AppLogger.instance.info('Auth', 'forgetPasskey', {'phase': 'signalled'});
    } catch (error) {
      AppLogger.instance.warn('Auth', 'forgetPasskey', {
        'error': error.toString(),
      });
    }
  }

  /// Requests, made at schlift.com/recover, to get into this account with
  /// a new passkey that are waiting for an admin.
  Future<List<PendingRecovery>> listMyRecoveries() async {
    final response = await grpcClient.authService.listMyRecoveries(
      ListMyRecoveriesRequest(),
    );
    return response.recoveries;
  }

  /// Refuse one of them: it wasn't the account's owner asking.
  Future<void> denyMyRecovery(String requestId) async {
    await grpcClient.authService.denyMyRecovery(
      DenyMyRecoveryRequest(requestId: requestId),
    );
  }

  Future<void> deletePasskey(String credentialId) async {
    await grpcClient.authService.deletePasskey(
      DeletePasskeyRequest(credentialId: credentialId),
    );
  }

  /// Ends the session [token] on the server. The phone has already
  /// forgotten it, so it's sent here rather than by the interceptor.
  Future<void> logout(String token) async {
    await grpcClient.authService.logout(
      LogoutRequest(),
      options: CallOptions(
        timeout: const Duration(seconds: 5),
        metadata: {'x-session-token': token},
      ),
    );
  }

  static RegisterRequestType _registerRequestFromOptions(String optionsJson) {
    final json = _publicKeyOptions(optionsJson);
    final rp = _requiredMap(json, 'rp');
    final user = _requiredMap(json, 'user');
    final authenticatorSelection = json['authenticatorSelection'];

    return RegisterRequestType(
      challenge: _requiredString(json, 'challenge'),
      relyingParty: RelyingPartyType(
        name: _requiredString(rp, 'name'),
        id: _requiredString(rp, 'id'),
      ),
      user: UserType(
        displayName: _requiredString(user, 'displayName'),
        name: _requiredString(user, 'name'),
        id: _requiredString(user, 'id'),
      ),
      excludeCredentials: _credentialList(json['excludeCredentials']),
      authSelectionType: authenticatorSelection is Map
          ? AuthenticatorSelectionType(
              authenticatorAttachment:
                  authenticatorSelection['authenticatorAttachment'] as String?,
              requireResidentKey:
                  authenticatorSelection['requireResidentKey'] == true,
              residentKey:
                  authenticatorSelection['residentKey'] as String? ??
                  (authenticatorSelection['requireResidentKey'] == true
                      ? 'required'
                      : 'preferred'),
              userVerification:
                  authenticatorSelection['userVerification'] as String? ??
                  'preferred',
            )
          : null,
      pubKeyCredParams: _pubKeyCredParams(json['pubKeyCredParams']),
      timeout: (json['timeout'] as num?)?.toInt(),
      attestation: json['attestation'] as String?,
    );
  }

  static AuthenticateRequestType _authenticateRequestFromOptions(
    String optionsJson,
  ) {
    final json = _publicKeyOptions(optionsJson);
    return AuthenticateRequestType(
      relyingPartyId: _requiredString(json, 'rpId'),
      challenge: _requiredString(json, 'challenge'),
      mediation: MediationType.Optional,
      // False so that iOS also offers a passkey on another device (the QR
      // code) or a security key: someone on a new phone whose passkey is
      // still on the old one can sign in. With a passkey on this phone the
      // sheet is the same.
      preferImmediatelyAvailableCredentials: false,
      timeout: (json['timeout'] as num?)?.toInt(),
      userVerification: json['userVerification'] as String?,
      allowCredentials: _nullableCredentialList(json['allowCredentials']),
    );
  }

  static Map<String, dynamic> _stripNulls(Map<String, dynamic> json) {
    final result = <String, dynamic>{};
    json.forEach((key, value) {
      if (value == null) return;
      if (value is Map) {
        final stripped = _stripNulls(Map<String, dynamic>.from(value));
        if (stripped.isNotEmpty) result[key] = stripped;
        return;
      }
      result[key] = value;
    });
    return result;
  }

  static Map<String, dynamic> _authOptionsSummary(String optionsJson) {
    final json = _publicKeyOptions(optionsJson);
    return {
      'rpId': json['rpId'],
      'timeout': json['timeout'],
      'userVerification': json['userVerification'],
      'allowCredentialsCount': (json['allowCredentials'] as List?)?.length ?? 0,
    };
  }

  static Map<String, dynamic> _publicKeyOptions(String optionsJson) {
    final decoded = jsonDecode(optionsJson);
    if (decoded is! Map) {
      throw FormatException('Expected passkey options JSON object.');
    }
    final publicKey = decoded['publicKey'] ?? decoded;
    if (publicKey is! Map) {
      throw FormatException('Expected passkey publicKey options object.');
    }
    return Map<String, dynamic>.from(publicKey);
  }

  static Map<String, dynamic> _requiredMap(
    Map<String, dynamic> json,
    String key,
  ) {
    final value = json[key];
    if (value is! Map) {
      throw FormatException('Expected "$key" to be a JSON object.');
    }
    return Map<String, dynamic>.from(value);
  }

  static String _requiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String || value.isEmpty) {
      throw FormatException('Expected "$key" to be a non-empty string.');
    }
    return value;
  }

  static List<CredentialType> _credentialList(Object? value) =>
      _nullableCredentialList(value) ?? [];

  static List<CredentialType>? _nullableCredentialList(Object? value) {
    if (value is! List || value.isEmpty) return null;
    return value.whereType<Map>().map((credential) {
      return CredentialType(
        type: credential['type'] as String? ?? 'public-key',
        id: credential['id'] as String? ?? '',
        transports:
            (credential['transports'] as List?)?.whereType<String>().toList() ??
            const [],
      );
    }).toList();
  }

  static List<PubKeyCredParamType>? _pubKeyCredParams(Object? value) {
    if (value is! List || value.isEmpty) return null;
    return value.whereType<Map>().map((param) {
      return PubKeyCredParamType(
        type: param['type'] as String? ?? 'public-key',
        alg: (param['alg'] as num).toInt(),
      );
    }).toList();
  }
}

class _CredentialJsonCarrier {
  final Map<String, dynamic> _json;

  _CredentialJsonCarrier(this._json);

  String? get id => _json['id'] as String?;

  Map<String, dynamic> toJson() => _json;
}

// Typed so a failed ceremony can be classified without matching on message
// text. Both still read as plain exceptions to the login screen.
class _PasskeyPromptTimeout implements Exception {
  _PasskeyPromptTimeout(this.message);
  final String message;
  @override
  String toString() => 'Exception: $message';
}

class _NoPasskeyReturned implements Exception {
  _NoPasskeyReturned(this.message);
  final String message;
  @override
  String toString() => 'Exception: $message';
}
