import 'dart:async';

import 'package:flutter/services.dart';

/// Keeps the phone's screen from going to sleep while a paced set counts.
class ScreenOn {
  ScreenOn._();

  static const _channel = MethodChannel('schlift/screen_on');

  static void keep(bool on) => unawaited(
    _channel.invokeMethod<void>('keep', {'on': on}).catchError((Object _) {}),
  );
}
