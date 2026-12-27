/// The log once its file is open. Apart from app_logger_test.dart: the one
/// logger can't be put back to before.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/services/app_logger.dart';

import '../support/provider_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('memory is let go once the file is open, and nothing lost', () async {
    await loadCore();
    final dir = Directory.systemTemp.createTempSync('schlift-logs');
    addTearDown(() => dir.deleteSync(recursive: true));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => dir.path,
        );
    final log = AppLogger.instance;
    for (var n = 0; n < 50; n++) {
      log.info('Test', 'before $n');
    }
    expect(log.inMemory, greaterThanOrEqualTo(50));

    await log.attach();
    expect(log.persisted, isTrue);
    expect(log.inMemory, 0);

    for (var n = 0; n < 50; n++) {
      log.info('Test', 'after $n');
    }
    log.warn('Test', 'after all');
    await log.flush();
    expect(log.inMemory, 0);

    // The log page, its export, and what a bug report sends.
    final page = await log.read(tag: 'Test', limit: 200);
    expect(page, hasLength(101));
    expect(page.first.message, 'after all');
    expect(page.last.message, 'before 0');
    expect((await log.export()).split('\n'), hasLength(101));
    final report = await log.since(const Duration(minutes: 5));
    expect(report.split('\n'), hasLength(101));
  });
}
