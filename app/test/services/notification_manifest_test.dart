import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Android shows a notification booked for later only through a receiver
/// the app itself declares: the plugin doesn't, and nothing fails without
/// it. The alarm goes off and no one is told.
void main() {
  final manifest = File(
    'android/app/src/main/AndroidManifest.xml',
  ).readAsStringSync();

  /// The receiver called [name], from its opening tag to its end.
  String receiver(String name) => manifest
      .split('<receiver')
      .skip(1)
      .firstWhere(
        (r) => r.contains('android:name="$name"'),
        orElse: () => fail('AndroidManifest.xml declares no receiver $name'),
      )
      .split('</receiver>')
      .first;

  test('a booked notification has its receiver', () {
    receiver(
      'com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver',
    );
  });

  test('a restart and an update book them again, past ones dropped', () {
    final again = receiver('.notifications.BookedAgainReceiver');
    expect(again, contains('android.intent.action.BOOT_COMPLETED'));
    expect(again, contains('android.intent.action.MY_PACKAGE_REPLACED'));
    expect(manifest, contains('android.permission.RECEIVE_BOOT_COMPLETED'));
    // The plugin's rings at once for every one that is past.
    expect(manifest, isNot(contains('ScheduledNotificationBootReceiver')));
  });
}
