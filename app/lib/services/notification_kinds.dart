/// The kinds of notification the app shows, each a channel of its own on
/// Android: the phone's settings list them by name, in groups, with a
/// switch, a sound and a place on the lock screen for each. The server
/// names the pushed ones' channels (`src/push`). An iPhone has one switch
/// for the app, so there they are only listed.
library;

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../gen/copy.dart';
import '../gen/sounds.dart';
import 'app_logger.dart';
import 'audio.dart';

/// Where the phone's settings list a kind.
enum NotificationGroup {
  workout,
  people,
  schlift;

  String get label => switch (this) {
    workout => copy.notifications.groupWorkout,
    people => copy.notifications.groupPeople,
    schlift => copy.notifications.groupSchlift,
  };
}

/// One kind, in the order they are listed.
enum NotificationKind {
  /// The workout on the lock screen (`livestatus/LiveStatus.kt`): seen,
  /// never heard.
  status(
    'workout_live_status',
    NotificationGroup.workout,
    Importance.defaultImportance,
  ),
  rest('rest_timer', NotificationGroup.workout, Importance.high, sounds: true),
  timer(
    'workout_timer',
    NotificationGroup.workout,
    Importance.high,
    sounds: true,
  ),
  due('workout_due', NotificationGroup.workout, Importance.defaultImportance),

  /// `src/push` names these four.
  friends('friends', NotificationGroup.people, Importance.high),
  requests('requests', NotificationGroup.people, Importance.high),
  changes('changes', NotificationGroup.people, Importance.high),
  replies('replies', NotificationGroup.schlift, Importance.defaultImportance);

  final String _id;
  final NotificationGroup group;
  final Importance importance;

  /// It rings with the person's rest sound. Android fixes a channel's
  /// sound when the channel is made, so its id carries the sound and the
  /// bundled sounds' revision.
  final bool sounds;

  const NotificationKind(
    this._id,
    this.group,
    this.importance, {
    this.sounds = false,
  });

  /// The id of its channel, ringing [preset] if it rings.
  String channel(String preset) =>
      sounds ? '${_id}_${preset}_$soundsRevision' : _id;

  String get label {
    final c = copy.notifications;
    return switch (this) {
      status => c.status,
      rest => c.rest,
      timer => c.timer,
      due => c.due,
      friends => c.friends,
      requests => c.requests,
      changes => c.changes,
      replies => c.replies,
    };
  }

  String get description {
    final c = copy.notifications;
    return switch (this) {
      status => c.statusSub,
      rest => c.restSub,
      timer => c.timerSub,
      due => c.dueSub,
      friends => c.friendsSub,
      requests => c.requestsSub,
      changes => c.changesSub,
      replies => c.repliesSub,
    };
  }
}

class NotificationKinds {
  NotificationKinds._();

  static const _channel = MethodChannel('schlift/permissions');

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      FlutterLocalNotificationsPlugin()
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

  static Future<String> _preset() async => knownSoundPreset(
    (await SharedPreferences.getInstance()).getString('schlift-rest-sound'),
  );

  /// Make each kind's channel, as the phone's settings list them, and drop
  /// those left by a sound no longer picked. A channel there already keeps
  /// what the person chose for it. Run at launch, and when the sound
  /// changes.
  static Future<void> sync() async {
    final android = _android;
    if (android == null) return;
    try {
      final preset = await _preset();
      for (final g in NotificationGroup.values) {
        await android.createNotificationChannelGroup(
          AndroidNotificationChannelGroup(g.name, g.label),
        );
      }
      final kept = <String>{};
      for (final k in NotificationKind.values) {
        final id = k.channel(preset);
        kept.add(id);
        final quiet = k == NotificationKind.status;
        await android.createNotificationChannel(
          AndroidNotificationChannel(
            id,
            k.label,
            description: k.description,
            groupId: k.group.name,
            importance: k.importance,
            sound: k.sounds
                ? RawResourceAndroidNotificationSound('sound_$preset')
                : null,
            playSound: !quiet,
            enableVibration: !quiet,
            showBadge: !quiet,
          ),
        );
      }
      for (final c in await android.getNotificationChannels() ?? const []) {
        final stale = NotificationKind.values.any(
          (k) => k.sounds && c.id.startsWith('${k._id}_'),
        );
        if (stale && !kept.contains(c.id)) {
          await android.deleteNotificationChannel(channelId: c.id);
        }
      }
    } catch (e) {
      AppLogger.instance.warn('Notification', 'channels failed', {
        'error': e.toString(),
      });
    }
  }

  /// Whether the phone lets each kind show. Empty where it has no say on
  /// them one by one (an iPhone).
  static Future<Map<NotificationKind, bool>> states() async {
    final android = _android;
    if (android == null) return const {};
    try {
      final preset = await _preset();
      final importance = {
        for (final c in await android.getNotificationChannels() ?? const [])
          c.id: c.importance,
      };
      return {
        for (final k in NotificationKind.values)
          k: importance[k.channel(preset)] != Importance.none,
      };
    } catch (e) {
      debugPrint('Notification channels: $e');
      return const {};
    }
  }

  /// The phone's own page for [kind], or for all the app's notifications
  /// when null (an iPhone has only that one).
  static Future<void> openSettings([NotificationKind? kind]) async {
    if (Platform.isAndroid) {
      if (kind == null) {
        await _channel.invokeMethod<bool>('openNotificationSettings');
      } else {
        await _channel.invokeMethod<bool>('openChannelSettings', {
          'channel': kind.channel(await _preset()),
        });
      }
      return;
    }
    await launchUrl(Uri.parse('app-settings:notifications'));
  }
}
