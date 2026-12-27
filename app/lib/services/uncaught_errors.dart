import 'package:flutter/foundation.dart';

import 'app_logger.dart';

/// Has every error nothing caught logged (and so sent: AppLogger), Flutter's
/// own and Dart's, on top of what Flutter does with them.
void logUncaughtErrors() {
  final flutters = FlutterError.onError;
  FlutterError.onError = (details) {
    flutters?.call(details);
    AppLogger.instance.uncaught(details.exception, details.stack);
  };
  final darts = PlatformDispatcher.instance.onError;
  PlatformDispatcher.instance.onError = (error, stack) {
    AppLogger.instance.uncaught(error, stack);
    // Not handled: it is still printed as it would have been.
    return darts?.call(error, stack) ?? false;
  };
}
