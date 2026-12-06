import 'dart:async';

import 'package:flutter/services.dart';

import 'app_logger.dart';

/// A file another app gave Schlift: a Hevy or Strong export sent with
/// Share (Android) or the share sheet (iPhone), as its text. The phone side
/// (MainActivity.kt's and AppDelegate.swift's "schlift/shared_file") reads
/// the file and keeps it until asked; one that comes while the app is open
/// is pushed here as well.
class SharedFileService {
  SharedFileService._();
  static final instance = SharedFileService._();

  static const _channel = MethodChannel('schlift/shared_file');

  void Function(String text)? _onFile;

  /// Starts listening, and hands [onFile] the file the app was opened with,
  /// if it was. Each file is handed over once.
  Future<void> start(void Function(String text) onFile) async {
    _onFile = onFile;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'shared') unawaited(_take());
    });
    await _take();
  }

  Future<void> _take() async {
    try {
      final text = await _channel.invokeMethod<String>('take');
      if (text == null || text.isEmpty) return;
      AppLogger.instance.info('SharedFile', 'received', {
        'chars': text.length,
      });
      _onFile?.call(text);
    } on MissingPluginException {
      // Desktop and tests: nothing shares to them.
    } catch (e) {
      AppLogger.instance.warn('SharedFile', 'take failed', {
        'error': e.toString(),
      });
    }
  }
}
