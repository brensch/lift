import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/services/app_logger.dart';

void main() {
  test('a report takes what was logged lately, oldest first', () async {
    final log = AppLogger.instance;
    await log.clear();
    log.info('Test', 'first');
    log.warn('Test', 'second', fields: {'n': 2});
    final sent = await log.since(const Duration(minutes: 5));
    final lines = sent.split('\n');
    expect(lines, hasLength(2));
    expect(lines[0], contains('[INFO] Test: first'));
    expect(lines[1], contains('[WARN] Test: second {"n":2}'));
  });
}
