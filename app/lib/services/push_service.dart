/// This phone's token from its platform's push service, sent to the server
/// so it can send the phone notifications (a friend starting a workout:
/// `src/push`). The token comes from the platform's own code over
/// "schlift/push": `ios/Runner/PushPlugin.swift` (Apple's service) and
/// `push/Push.kt` (Google's). A build with no push set up, or a phone that
/// hasn't allowed notifications, has none, and is sent nothing.
library;

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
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
      token = await _channel.invokeMethod<String>('token', {
        'channelName': copy.multiplayer.pushChannel,
        'channelDescription': copy.multiplayer.pushChannelBody,
      });
    } catch (e) {
      debugPrint('Push: no token: $e');
      return;
    }
    if (token == null || token.isEmpty || token == _sent) return;
    try {
      await grpc.userService.registerPushToken(
        RegisterPushTokenRequest(platform: _platform(), token: token),
      );
      _sent = token;
    } catch (e) {
      debugPrint('Push: the server was not given the token: $e');
    }
  }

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
      debugPrint('Push: the token was not taken off: $e');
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
