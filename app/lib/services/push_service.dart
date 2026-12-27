/// This phone's token from its platform's push service, sent to the server
/// so it can send the phone notifications (a friend starting a workout:
/// `src/push`). The token comes from the platform's own code over
/// "schlift/push": `ios/Runner/PushPlugin.swift` (Apple's service) and
/// `push/Push.kt` (Google's). A build with no push set up, or a phone that
/// hasn't allowed notifications, has none, and is sent nothing.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../gen/workout/v1/workout.pb.dart';
import 'app_logger.dart';
import 'grpc_client.dart';

class PushService {
  PushService._();

  static const _channel = MethodChannel('schlift/push');

  /// The token the server was last given, from this launch: sent again
  /// only when it changes.
  static String? _sent;

  /// Ask for the phone's token and give it to the server. Run once signed
  /// in, and again once notifications are allowed; quiet when there is no
  /// token to give.
  static Future<void> register(GrpcClient grpc) async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;
    final String? token;
    try {
      token = await _channel.invokeMethod<String>('token');
    } catch (e) {
      AppLogger.instance.warn(
        'Push',
        'no token from the phone',
        error: noToken(e),
      );
      return;
    }
    if (token == null || token.isEmpty || token == _sent) return;
    AppLogger.instance.keepOut(token);
    try {
      await grpc.userService.registerPushToken(
        RegisterPushTokenRequest(platform: _platform(), token: token),
      );
      _sent = token;
    } catch (e) {
      AppLogger.instance.warn(
        'Push',
        'token not given to the server',
        error: e,
      );
    }
  }

  /// Why the phone gave no token, with a code of its own where it is the
  /// phone's doing: Google's push service names its reasons only in the
  /// message (SERVICE_NOT_AVAILABLE: it couldn't be reached).
  @visibleForTesting
  static Object noToken(Object error) {
    if (error is! PlatformException) return error;
    final said = error.message ?? '';
    final code = _unreachable.hasMatch(said)
        ? 'no_network'
        : _noPlayServices.hasMatch(said)
        ? 'no_play_services'
        : null;
    return code == null ? error : PlatformException(code: code, message: said);
  }

  static final _unreachable = RegExp(
    r'\b(SERVICE_NOT_AVAILABLE|TIMEOUT|UnknownHostException)\b|'
    r'\bFirebase.*\bunavailable\b',
  );
  static final _noPlayServices = RegExp(
    r'\b(MISSING_INSTANCEID_SERVICE|'
    r'SERVICE_(MISSING|INVALID|DISABLED|VERSION_UPDATE_REQUIRED))\b',
  );

  /// Send this phone nothing more: before signing out (while the session
  /// still lets the server hear it).
  static Future<void> unregister(GrpcClient grpc) async {
    final token = _sent;
    if (token == null) return;
    _sent = null;
    try {
      await grpc.userService
          .unregisterPushToken(UnregisterPushTokenRequest(token: token))
          .timeout(const Duration(seconds: 3));
    } catch (e) {
      AppLogger.instance.warn(
        'Push',
        'token not taken off the server',
        error: e,
      );
    }
  }

  /// Hear each notification the person taps ([PushPayload]), the one that
  /// opened the app included. The platform holds a tapped one until it is
  /// taken, so one tapped before this is listening isn't lost.
  static void listen(void Function(PushPayload payload) opened) {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;
    Future<void> take() async {
      try {
        final raw = await _channel.invokeMethod<String>('takeOpened');
        final payload = PushPayload.parse(raw);
        if (payload != null) opened(payload);
      } catch (e) {
        AppLogger.instance.warn(
          'Push',
          'tapped notification not read',
          error: e,
        );
      }
    }

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'opened') await take();
    });
    unawaited(take());
  }

  /// Take the notification of [group] off the phone.
  static Future<void> dismiss(String group) async {
    if (group.isEmpty || kIsWeb || !(Platform.isAndroid || Platform.isIOS)) {
      return;
    }
    try {
      await _channel.invokeMethod<void>('dismiss', {'group': group});
    } catch (e) {
      AppLogger.instance.warn('Push', 'notification not taken away', error: e);
    }
  }

  /// Which service the token is from. A build signed for development (a
  /// debug build from Xcode) has a token from Apple's development service.
  static PushPlatform _platform() {
    if (Platform.isAndroid) return PushPlatform.PUSH_PLATFORM_FCM;
    return kDebugMode
        ? PushPlatform.PUSH_PLATFORM_APNS_SANDBOX
        : PushPlatform.PUSH_PLATFORM_APNS;
  }
}

/// What a notification from the server carries for the app (`src/push`'s
/// doc lists the fields). Built only from what the app already does, so
/// the server can send new kinds without a new app.
class PushPayload {
  final String kind;

  /// The notification it is on the phone.
  final String group;

  /// After this (unix ms) it is over: opening it says so. 0 = never.
  final int expiresAtMs;

  /// A page to open when tapped.
  final String? open;

  /// Changes sent to them (`change_sent`): tapped, they open.
  /// A change of theirs used (`change_used`) is said quietly and opens
  /// nothing more.
  final String changeId;
  final PushPrompt? prompt;

  /// Whether this tells of changes sent to them, waiting for a yes.
  bool get changesSent => kind == 'change_sent';

  const PushPayload({
    required this.kind,
    required this.group,
    required this.expiresAtMs,
    this.open,
    this.prompt,
    this.changeId = '',
  });

  /// [raw] as the server sent it; null when it isn't one (or is from a
  /// newer version this app can't read).
  static PushPayload? parse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return null;
    }
    if (decoded is! Map<String, dynamic>) return null;
    final version = decoded['v'];
    if (version is! int || version > 1) return null;
    final prompt = decoded['prompt'];
    final open = decoded['open'];
    final expires = decoded['expires_at_ms'];
    return PushPayload(
      kind: _string(decoded['kind']),
      group: _string(decoded['group']),
      expiresAtMs: expires is int ? expires : 0,
      open: open is String && open.startsWith('/') ? open : null,
      prompt: prompt is Map<String, dynamic> ? PushPrompt._parse(prompt) : null,
      changeId: _string(decoded['change_id']),
    );
  }

  bool expiredAt(int nowMs) => expiresAtMs > 0 && nowMs >= expiresAtMs;
}

/// A question the notification asks once opened, and its answers.
class PushPrompt {
  final String title;
  final String body;
  final List<PushAction> actions;

  const PushPrompt({
    required this.title,
    required this.body,
    required this.actions,
  });

  static PushPrompt _parse(Map<String, dynamic> json) {
    final actions = json['actions'];
    return PushPrompt(
      title: _string(json['title']),
      body: _string(json['body']),
      actions: [
        if (actions is List)
          for (final a in actions)
            if (a is Map<String, dynamic>) PushAction._parse(a),
      ],
    );
  }
}

/// One answer to a prompt: what it says, and what it does ([doing], one
/// of the app's own: an unknown one isn't offered).
class PushAction {
  final String label;
  final String doing;
  final Map<String, dynamic> args;
  final bool primary;

  const PushAction({
    required this.label,
    required this.doing,
    required this.args,
    required this.primary,
  });

  static PushAction _parse(Map<String, dynamic> json) {
    final args = json['args'];
    return PushAction(
      label: _string(json['label']),
      doing: _string(json['do']),
      args: args is Map<String, dynamic> ? args : const {},
      primary: json['primary'] == true,
    );
  }
}

String _string(Object? value) => value is String ? value : '';
