import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:grpc/grpc.dart' show GrpcError, StatusCode;
import 'package:passkeys/exceptions.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../logic/say_error.dart';
import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart' show User;
import '../logic/user_profile.dart';
import '../services/auth_service.dart';
import '../services/app_logger.dart';
import '../services/grpc_client.dart';
import '../services/health_service.dart';
import '../services/push_service.dart';
import '../services/user_service.dart';
import '../logic/utils.dart';

/// What a body-weight sync from Health came to.
sealed class BodyWeightSync {
  const BodyWeightSync();
}

/// Health's latest body weight, [kg], is the person's now.
final class BodyWeightSynced extends BodyWeightSync {
  final double kg;
  const BodyWeightSynced(this.kg);
}

/// Not taken: the weight the user has, [kg], is newer than Health's.
final class BodyWeightYoursIsNewer extends BodyWeightSync {
  final double kg;
  const BodyWeightYoursIsNewer(this.kg);
}

/// Health has no body weight.
final class BodyWeightNotInHealth extends BodyWeightSync {
  const BodyWeightNotInHealth();
}

/// Not synced: signed out of the server, another sync running, or the
/// update failed.
final class BodyWeightSyncFailed extends BodyWeightSync {
  const BodyWeightSyncFailed();
}

class AuthProvider extends ChangeNotifier {
  static const _sessionTokenKey = 'liftSessionToken';
  static const _userIdKey = 'liftUserId';
  static const _usernameKey = 'liftUsername';

  final AuthService _authService;
  final GrpcClient _grpcClient;

  String? _userId;
  String? _username;
  String? _sessionToken;
  String _profileEmoji = defaultProfileEmoji;
  String _profileColorHex = defaultProfileColorHex;
  double _bodyWeightKg = 0;

  /// When [bodyWeightKg] was set, unix ms (0: never): a weight in Health
  /// measured before it is not taken.
  int _bodyWeightSetAtMs = 0;

  /// When the account was made, unix ms (0: not known yet).
  int _createdAtMs = 0;

  /// Every passkey the person has may never be found by a sign-in.
  // Stuck passkeys: remove once none is left (docs/architecture/auth.md).
  bool _needsNewPasskey = false;
  bool? _setOptions;
  bool? _revertChanges;

  bool _isLoading = false;
  bool _sessionLoaded = false;
  Future<void>? _initialProfileLoad;
  bool _bodyWeightHealthSyncInFlight = false;
  String? _error;

  AuthProvider({
    required AuthService authService,
    required GrpcClient grpcClient,
  }) : _authService = authService,
       _grpcClient = grpcClient;

  String? get userId => _userId;
  String? get username => _username;
  String get profileEmoji => _profileEmoji;
  String get profileColorHex => _profileColorHex;

  /// The body weight the server's profile holds (0: none): what an older
  /// app on another phone set, and what it reads. The person's weight is
  /// the account's (BodyProvider).
  double get bodyWeightKg => _bodyWeightKg;
  int get bodyWeightSetAtMs => _bodyWeightSetAtMs;
  int get createdAtMs => _createdAtMs;

  /// Every passkey the person has was made before passkeys were asked to
  /// be discoverable and isn't synced, so a sign-in may never find it: the
  /// server says, and the app asks them to add a new one.
  bool get needsNewPasskey => _needsNewPasskey;

  /// Whether every app reads the newer ways of doing a set, as the server
  /// says; null until it has.
  bool? get setOptions => _setOptions;

  /// The same of a change taken back.
  bool? get revertChanges => _revertChanges;

  /// As the server's answer would, for a test with no server.
  @visibleForTesting
  set needsNewPasskey(bool needs) {
    _needsNewPasskey = needs;
    notifyListeners();
  }

  /// Done once the profile first came from the server (or there was none
  /// to fetch).
  Future<void> get profileLoaded => _initialProfileLoad ?? Future.value();
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// An account is open on this phone. Everything works from here on, with
  /// or without the server.
  bool get isLoggedIn => _userId != null;

  /// The server knows this phone (a session token): sync, multiplayer and
  /// the profile work. Without it the account is still fully usable.
  bool get hasServerSession => _sessionToken != null;

  /// False until [loadSession] has read the saved session from disk. Until
  /// then "not logged in" only means "not known yet", and the router waits
  /// for it before redirecting, so a signed-in user never sees the login
  /// screen on a cold start.
  bool get sessionLoaded => _sessionLoaded;

  Future<void> loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    _sessionToken = prefs.getString(_sessionTokenKey);
    _userId = prefs.getString(_userIdKey);
    _username = prefs.getString(_usernameKey);
    if (_sessionToken != null) {
      _grpcClient.setToken(_sessionToken);
    }
    // Publish the session as soon as it is known. The profile (emoji, colour,
    // body weight) is cosmetic, fetched over the network, and announces itself
    // when it lands; waiting for it here held every cold start on a round trip
    // — tens of seconds on a phone whose radio was asleep.
    _sessionLoaded = true;
    // Started before notifying so that listeners reacting to the login can
    // wait on it (see syncBodyWeightFromHealth).
    _initialProfileLoad = _sessionToken != null ? refreshProfile() : null;
    notifyListeners();
    await _initialProfileLoad;
  }

  Future<void> passkeyRegister(String username) async {
    if (_isLoading) return;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final response = await _authService.passkeyRegister(username);
      await _saveSession(response);
    } catch (e) {
      if (e is! PasskeyAuthCancelledException) {
        _error = _say(e);
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> testLogin(String username) async {
    if (_isLoading) return;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final response = await _authService.testLogin(username);
      await _saveSession(response);
    } catch (e) {
      _error = _say(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> passkeyLogin() async {
    if (_isLoading) return;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final response = await _authService.passkeyLogin();
      await _saveSession(response);
    } catch (e) {
      // Cancellation is user-initiated (or the OS dismissed the sheet) — clear
      // silently so the button just becomes tappable again without an error.
      if (e is! PasskeyAuthCancelledException) {
        _error = _say(e);
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// What to say of a failed sign-in or sign-up. One that got no answer may
  /// be a connection that died without a word: the next try gets a new one.
  String _say(Object error) {
    if (isTransientReadConnectionError(error)) _grpcClient.resetChannel();
    return formatAuthError(error);
  }

  /// Re-prove the passkey to mint a fresh session, as a step-up right before a
  /// sensitive action (adding a passkey). Unlike [passkeyLogin] this rethrows,
  /// so the caller can abort the action if the person cancels or it fails.
  Future<void> reauthenticate() async {
    final expected = _userId;
    // Names this account's passkeys: one made before passkeys were asked to
    // be discoverable can't answer a sign-in that names none, and adding a
    // discoverable one is how its owner replaces it.
    final response = await _authService.passkeyLogin(username: _username);
    // The step-up must be the SAME account. A passkey for a different account
    // (mis-picked, or offered by a password manager) must not quietly switch
    // who is signed in and act on the wrong account.
    if (expected != null && response.userId != expected) {
      throw _WrongAccount();
    }
    await _saveSession(response);
    notifyListeners();
  }

  /// Signs out of this phone at once; the server is told after, best
  /// effort, so a bad connection doesn't hold it up.
  Future<void> logout() async {
    // While the session still lets the server hear it.
    if (_sessionToken != null) await PushService.unregister(_grpcClient);
    final token = _sessionToken;
    _sessionToken = null;
    _userId = null;
    _username = null;
    _profileEmoji = defaultProfileEmoji;
    _profileColorHex = defaultProfileColorHex;
    _bodyWeightKg = 0;
    _bodyWeightSetAtMs = 0;
    _createdAtMs = 0;
    _needsNewPasskey = false;
    _setOptions = null;
    _revertChanges = null;
    _grpcClient.setToken(null);

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionTokenKey);
    await prefs.remove(_userIdKey);
    await prefs.remove(_usernameKey);
    notifyListeners();

    if (token != null) {
      unawaited(_authService.logout(token).catchError((Object _) {}));
    }
  }

  /// The server no longer accepts this phone's session: sign in again to
  /// sync. The account stays open and usable meanwhile.
  Future<void> expireSession({String? message}) async {
    if (_sessionToken == null) return;
    _sessionToken = null;
    _grpcClient.setToken(null);
    _isLoading = false;
    _error = message;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionTokenKey);
    notifyListeners();
  }

  Future<void> _saveSession(AuthResponse response) async {
    _sessionToken = response.sessionToken;
    _userId = response.userId;
    _username = response.username;
    _grpcClient.setToken(_sessionToken);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionTokenKey, response.sessionToken);
    await prefs.setString(_userIdKey, response.userId);
    await prefs.setString(_usernameKey, response.username);
    // Signed in: the profile (emoji, colour) announces itself when it
    // lands, rather than holding the sign-in button on another round trip.
    _initialProfileLoad = refreshProfile();
  }

  bool _profileRefreshRetryScheduled = false;
  int _profileRefreshFailures = 0;

  Future<void> refreshProfile() async {
    final userId = _userId;
    if (userId == null || userId.isEmpty || _sessionToken == null) {
      return;
    }
    try {
      final answer = await UserServiceWrapper(_grpcClient).getMe();
      // Signed out, or someone else signed in, while it was asked.
      if (_userId != userId) return;
      if (!answer.hasUser()) return;
      final user = answer.user;
      _needsNewPasskey = answer.needsNewPasskey;
      _setOptions = answer.setOptions;
      _revertChanges = answer.revertChanges;
      _profileEmoji = normalizedProfileEmoji(user.profileEmoji);
      _profileColorHex = normalizedProfileColorHex(user.profileColorHex);
      _bodyWeightKg = user.bodyWeightKg.toDouble();
      _bodyWeightSetAtMs = user.bodyWeightSetAtMs.toInt();
      // The server keeps the account's birth in seconds.
      _createdAtMs = user.createdAt.toInt() * 1000;
      _profileRefreshFailures = 0;
      notifyListeners();
    } catch (e) {
      AppLogger.instance.warn('Auth', 'refreshProfile failed, will retry', {
        'error': e.toString(),
      });
      _scheduleProfileRetry();
    }
  }

  void _scheduleProfileRetry() {
    if (_profileRefreshRetryScheduled) return;
    _profileRefreshRetryScheduled = true;
    Timer(retryDelay(_profileRefreshFailures++), () {
      _profileRefreshRetryScheduled = false;
      refreshProfile();
    });
  }

  void setProfile({
    required String profileEmoji,
    required String profileColorHex,
    double? bodyWeightKg,
  }) {
    _profileEmoji = normalizedProfileEmoji(profileEmoji);
    _profileColorHex = normalizedProfileColorHex(profileColorHex);
    if (bodyWeightKg != null && bodyWeightKg > 0) _bodyWeightKg = bodyWeightKg;
    notifyListeners();
  }

  /// The weight the server now holds for the user, from its answer.
  void setBodyWeightFrom(User user) {
    _bodyWeightKg = user.bodyWeightKg.toDouble();
    _bodyWeightSetAtMs = user.bodyWeightSetAtMs.toInt();
    notifyListeners();
  }

  /// A weight the person entered, onto the profile too: an older app on
  /// another phone reads it there. Whether the server took it.
  Future<bool> saveBodyWeight(double kg) async {
    if (_sessionToken == null) return false;
    try {
      final user = await UserServiceWrapper(
        _grpcClient,
      ).updateMyBodyWeight(bodyWeightKg: kg);
      setBodyWeightFrom(user);
      return true;
    } catch (e) {
      AppLogger.instance.warn('Auth', 'bodyweight save failed', {
        'error': e.toString(),
      });
      return false;
    }
  }

  /// Health's latest weight, onto the profile when it was measured after
  /// the weight the profile has (the server holds to the same rule).
  Future<BodyWeightSync> offerHealthWeight(HealthWeight health) async {
    if (_bodyWeightHealthSyncInFlight || _sessionToken == null) {
      return const BodyWeightSyncFailed();
    }
    _bodyWeightHealthSyncInFlight = true;
    try {
      // Compare against the server's body weight, not the 0 we start with.
      await _initialProfileLoad;
      final measuredAtMs = health.measuredAt.millisecondsSinceEpoch;
      if (measuredAtMs <= _bodyWeightSetAtMs) {
        AppLogger.instance.info('Auth', 'bodyweight sync skipped', {
          'reason': 'yours is newer',
        });
        return BodyWeightYoursIsNewer(_bodyWeightKg);
      }

      final user = await UserServiceWrapper(_grpcClient).updateMyBodyWeight(
        bodyWeightKg: health.kg,
        measuredAt: health.measuredAt,
      );
      _bodyWeightKg = user.bodyWeightKg.toDouble();
      _bodyWeightSetAtMs = user.bodyWeightSetAtMs.toInt();
      AppLogger.instance.info('Auth', 'bodyweight sync applied', {
        'bodyWeightKg': _bodyWeightKg,
      });
      notifyListeners();
      return BodyWeightSynced(_bodyWeightKg);
    } catch (e) {
      AppLogger.instance.warn('Auth', 'bodyweight sync failed', {
        'error': e.toString(),
      });
      return const BodyWeightSyncFailed();
    } finally {
      _bodyWeightHealthSyncInFlight = false;
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  void setError(String message) {
    _error = message;
    notifyListeners();
  }
}

/// The passkey that answered is another account's.
class _WrongAccount extends SaidError {
  @override
  String get words => copy.passkeyErrors.wrongAccount;
}

/// An auth failure as the user reads it.
String formatAuthError(Object e) {
  if (e is ExcludeCredentialsCanNotBeRegisteredException) {
    return copy.passkeyErrors.alreadyHeld;
  }
  if (e is AuthenticatorException) {
    return formatPasskeyError(e);
  }
  // Refusals the server words for anyone; said here in the app's own words.
  // The codes are `refusal_status` in src/server/auth.rs.
  if (e is GrpcError) {
    // A passkey made on the Lost passkey page and not approved yet: the
    // server names its request beside the refusal.
    if (e.code == StatusCode.permissionDenied &&
        (e.trailers?.containsKey('x-recovery-request') ?? false)) {
      return copy.passkeyErrors.notApproved;
    }
    switch (e.code) {
      case StatusCode.notFound:
        return copy.passkeyErrors.unknown;
      case StatusCode.failedPrecondition:
        return copy.passkeyErrors.notVerified;
      case StatusCode.unauthenticated:
        return copy.passkeyErrors.failed;
    }
  }
  return sayError(e);
}
