/// No two of the app's notifications share an id, and the reminder that was
/// booked under the workout status's goes without taking the status down.
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/services/notification_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every id is its own', () {
    final ids = [
      NotificationService.restId,
      NotificationService.liveStatusId,
      NotificationService.yearId,
      NotificationService.dueId,
      NotificationService.timerId(1),
      NotificationService.timerId(2),
    ];
    expect(ids.toSet(), hasLength(ids.length));
  });

  test('the live status is shown under the id listed for it', () {
    final kotlin = File(
      'android/app/src/main/kotlin/com/brensch/schlift/livestatus/LiveStatus.kt',
    ).readAsStringSync();
    expect(
      kotlin,
      contains('const val ID = ${NotificationService.liveStatusId}\n'),
    );
    expect(kotlin, contains('.notify(ID, '));
  });

  test('Android takes a rest back under the id it is booked with', () {
    final kotlin = File(
      'android/app/src/main/kotlin/com/brensch/schlift/notifications/BookedNotifications.kt',
    ).readAsStringSync();
    expect(
      kotlin,
      contains('const val REST = ${NotificationService.restId}\n'),
    );
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    test('${platform.name}: the old reminder goes before the new', () async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final asked = <(String, Object?, Object?)>[];
      if (platform == TargetPlatform.iOS) {
        IOSFlutterLocalNotificationsPlugin.registerWith();
      } else {
        AndroidFlutterLocalNotificationsPlugin.registerWith();
      }
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('dexterous.com/flutter/local_notifications'),
            (call) async {
              final args = call.arguments;
              if (call.method == 'cancel' || call.method == 'zonedSchedule') {
                asked.add((
                  call.method,
                  args is Map ? args['id'] : args,
                  args is Map ? args['tag'] : null,
                ));
              }
              return null;
            },
          );
      NotificationService.newRun();
      Future<void> book() => NotificationService.scheduleDue(
        at: DateTime.now().add(const Duration(days: 2)),
        title: 'Due',
        body: 'Body',
      );
      await book();
      const old = NotificationService.liveStatusId;
      const own = NotificationService.dueId;
      expect(asked, [
        // With a tag Android leaves the live status up; an iPhone has none.
        ('cancel', old, platform == TargetPlatform.android ? 'old_due' : null),
        ('cancel', own, null),
        ('zonedSchedule', own, null),
      ]);
      asked.clear();
      await book();
      await NotificationService.cancelDue();
      expect(asked.where((a) => a.$2 == old), isEmpty, reason: 'once a run');
    });
  }
}
