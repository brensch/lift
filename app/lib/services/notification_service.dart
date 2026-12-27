import 'dart:math' show max;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../logic/clock.dart';
import '../logic/session_state.dart' show restEndCueWindowMs;
import 'app_logger.dart';
import 'live_status.dart';
import 'notification_kinds.dart';

export 'notification_kinds.dart' show NotificationKind;

class NotificationService {
  static Future<FlutterLocalNotificationsPlugin>? _setUp;

  /// The plugin, set up the first time anything needs it (each kind of
  /// notification with it): nothing reaches it any other way, so nothing
  /// uses it unready, and the app's start waits for none of it.
  static Future<FlutterLocalNotificationsPlugin> get _plugin =>
      _setUp ??= _initialize();

  static bool _zones = false;

  /// The timezone database, built the first time a notification is booked
  /// for a moment: building it holds up the app's thread, and most starts
  /// book nothing.
  static void _knowZones() {
    if (_zones) return;
    tz.initializeTimeZones();
    _zones = true;
  }

  // Every notification id the app uses, on both phones. Two that share one
  // take each other down, so a new one is added here, whoever shows it.

  /// What is resting or being held: one at a time.
  static const restId = 1;

  /// The workout's status on Android, shown by `LiveStatus.kt`.
  static const liveStatusId = 2;

  /// The year being ready.
  static const yearId = 3;

  /// The next workout being due. It was 2 once ([_dropOldDue]).
  static const dueId = 4;

  /// A Time page timer's: 1001 and up.
  static int timerId(int timer) => _timerIds + timer;
  static const _timerIds = 1000;

  /// Past any timer's. A push has no number of its own: Android shows it by
  /// its tag (`PushService.kt`), an iPhone by its collapse id.
  static const _otherIds = 100000;

  /// Whether [id] is of something that ends in a workout (`EndAlerts`).
  static bool _isEnd(int id) =>
      id == restId || (id >= _timerIds && id < _otherIds);

  /// What was booked by this run of the app.
  static final _ours = <int>{};

  /// Bookings and takings back, one after another in the order asked: one
  /// taken back is never booked after.
  static Future<void> _queue = Future.value();

  /// Runs [run] after all that was asked before it.
  ///
  /// Each has [_patience] for its answer, so that one the phone never gives
  /// doesn't hold up every alert after it. Setting the plugin up isn't
  /// counted, and nothing here asks the person anything.
  static Future<void> _inOrder(String operation, Future<void> Function() run) {
    final done = _queue.then(
      (_) => _bestEffort(operation, () async {
        await _plugin;
        // Not a TimeoutException: those are the network's, and nobody is
        // told of them. A phone that never answers this is worth knowing of.
        await run().timeout(
          _patience,
          onTimeout: () => throw StateError('no answer from the phone'),
        );
      }),
    );
    _queue = done;
    return done;
  }

  static const _patience = Duration(seconds: 5);

  /// The last word on each id, booked or taken back: a booking that was given
  /// up on, and is answered after all, doesn't go on over a later word.
  static final _word = <int, Object>{};

  /// How to show the ones the phone wouldn't book to the second, by id.
  static final _late = <int, Future<void> Function()>{};

  /// [id] has just run out, and the app is off screen but still running. If
  /// the phone wouldn't book it to the second, it may ring minutes from now
  /// (Android gives itself three quarters of the wait again): so it is shown
  /// now, in place of the one booked, unless that has come already.
  static Future<void> ringLate(int id) => _inOrder('ringLate', () async {
    final show = _late[id];
    if (show == null) return;
    final shown = await getActiveNotifications();
    if (shown.any((n) => n.id == id)) return;
    await _cancel(id);
    await show();
  });

  static Future<void> _cancel(int id) async {
    _late.remove(id);
    await (await _plugin).cancel(id: id);
  }

  /// Books [title] and [body] with the phone for [atMs], in place of any
  /// [id] booked or showing: shown even if the app is closed by then.
  /// Every notification for later goes this way.
  ///
  /// A kind that rings does so to the second if the phone allows it, and
  /// with [sound]. One already past isn't booked, unless its moment came
  /// while it waited its turn here: then it is due now.
  static Future<void> book({
    required int id,
    required NotificationKind kind,
    required int atMs,
    required String title,
    required String body,
    String sound = '',
  }) {
    if (kind.sounds) _ours.add(id);
    final word = _word[id] = Object();
    return _inOrder('book ${kind.name}', () async {
      _knowZones();
      final plugin = await _plugin;
      await _cancel(id);
      final nowMs = Clock.nowMs();
      final grace = kind.sounds ? restEndCueWindowMs : 0;
      if (atMs < nowMs - grace) return;
      // The phone keeps whole seconds, and an iPhone never shows one whose
      // second is past: the next that isn't, by the time it is asked.
      final next = ((nowMs + 300) ~/ 1000 + 1) * 1000;
      final when = tz.TZDateTime.fromMillisecondsSinceEpoch(
        tz.local,
        max(atMs, atMs ~/ 1000 * 1000 < next ? next : 0),
      );
      Future<void> schedule({required bool exact, required String sound}) =>
          plugin.zonedSchedule(
            id: id,
            title: title,
            body: body,
            scheduledDate: when,
            notificationDetails: _details(kind, sound),
            androidScheduleMode: exact
                ? AndroidScheduleMode.exactAllowWhileIdle
                : AndroidScheduleMode.inexactAllowWhileIdle,
            payload: '$atMs',
          );
      // The phone may not let the app book to the second (common on Android
      // 14+), and refuses a sound the build doesn't have: late, or with the
      // phone's own sound, is better than never.
      var exact = kind.sounds;
      while (_word[id] == word) {
        try {
          return await schedule(exact: exact, sound: sound);
        } on PlatformException catch (e) {
          if (e.code == 'invalid_sound' && sound.isNotEmpty) {
            AppLogger.instance.error(
              'Notification',
              'sound missing',
              error: e,
              fields: {'sound': sound},
            );
            sound = '';
          } else if (exact) {
            exact = false;
            _late[id] = () => plugin.show(
              id: id,
              title: title,
              body: body,
              notificationDetails: _details(kind, sound),
              payload: '$atMs',
            );
          } else {
            rethrow;
          }
        }
      }
    });
  }

  /// [id] taken back if it is still to come; one that is showing stays.
  static Future<void> takeBackBooked(int id) {
    _word.remove(id);
    return _inOrder('takeBackBooked', () async {
      final booked = await (await _plugin).pendingNotificationRequests();
      if (booked.any((p) => p.id == id)) await _cancel(id);
    });
  }

  /// [id] taken back: not shown if it hasn't been, gone if it has.
  static Future<void> takeBack(int id) {
    _word.remove(id);
    return _inOrder('takeBack', () => _cancel(id));
  }

  /// How a [kind] shows and sounds. One that rings does with the preset
  /// [sound], or the phone's own if that is empty.
  static NotificationDetails _details(NotificationKind kind, String sound) {
    final rings = kind.sounds;
    final custom = rings && sound.isNotEmpty;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        custom || !rings ? kind.channel(sound) : kind.plainChannel,
        kind.label,
        channelDescription: kind.description,
        importance: rings ? Importance.high : Importance.defaultImportance,
        priority: rings ? Priority.high : Priority.defaultPriority,
        sound: custom
            ? RawResourceAndroidNotificationSound('sound_$sound')
            : null,
        category: rings
            ? AndroidNotificationCategory.alarm
            : AndroidNotificationCategory.reminder,
      ),
      iOS: DarwinNotificationDetails(
        // At the top of the app's bundle, where Xcode puts every resource: a
        // name it doesn't find there, an iPhone rings its own sound for.
        sound: custom ? 'sound_$sound.wav' : null,
        presentSound: rings ? true : null,
        presentAlert: true,
      ),
      linux: const LinuxNotificationDetails(defaultActionName: 'Open'),
    );
  }

  /// What ends in a workout and was booked by an earlier run of the app,
  /// taken back: its timers are gone with it, and the app has its rest's
  /// cue again.
  static Future<void> takeBackOld() =>
      _inOrder('takeBackOld', () => _takeBackEnds((id) => !_ours.contains(id)));

  static Future<void> _takeBackEnds(bool Function(int id) which) async {
    final plugin = await _plugin;
    final ids = {
      for (final p in await plugin.pendingNotificationRequests()) p.id,
      for (final shown in await getActiveNotifications()) ?shown.id,
    };
    for (final id in ids) {
      if (_isEnd(id) && which(id)) await _cancel(id);
    }
  }

  /// Sets the plugin up now rather than when first needed. Asks for
  /// nothing: the prompts are [requestPermissions] and
  /// [requestExactAlarms], which only PermissionsService calls.
  static Future<void> init() => _plugin;

  static Future<FlutterLocalNotificationsPlugin> _initialize() async {
    final plugin = FlutterLocalNotificationsPlugin();

    // The status bar's small icon: the one-colour mark the server's pushes
    // and the live status use, not the launcher icon (Android draws a
    // full-colour icon there as a blank circle).
    const androidSettings = AndroidInitializationSettings(
      '@drawable/ic_stat_schlift',
    );
    // The plugin's iOS defaults prompt at initialize(); turn them all off.
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestSoundPermission: false,
      requestBadgePermission: false,
    );
    const linuxSettings = LinuxInitializationSettings(
      defaultActionName: 'Open',
    );
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      linux: linuxSettings,
    );
    // Best-effort, as every notification is: a plugin that won't set up
    // is still handed out, and each use fails (and is logged) on its own.
    await _bestEffort(
      'initialize',
      () => plugin.initialize(settings: initSettings),
    );
    // Each kind as the phone's settings list it, before anything shows one.
    await NotificationKinds.sync();
    return plugin;
  }

  /// The notification permission prompt (iOS alert, Android 13+ dialog).
  static Future<void> requestPermissions() =>
      _bestEffort('requestPermissions', () async {
        await (await _plugin)
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, sound: true);
        await (await _plugin)
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
      });

  /// Whether the app may post notifications at all, or null when the
  /// phone won't say. Never prompts. iOS's "not asked yet" reads as off.
  static Future<bool?> notificationsEnabled() async {
    final android = (await _plugin)
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) return android.areNotificationsEnabled();
    final ios = (await _plugin)
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) return (await ios.checkPermissions())?.isEnabled;
    return null;
  }

  /// Whether rest alerts can be exact (Android 12+'s alarms setting), or
  /// null off Android, where there is no such setting.
  static Future<bool?> canScheduleExactAlarms() async {
    final android = (await _plugin)
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return android?.canScheduleExactNotifications();
  }

  /// Android 14+ denies exact alarms by default, and without them the rest
  /// notification can land minutes late while the phone sleeps. Granting
  /// is a settings page, not a dialog, so this skips it when already held.
  static Future<void> requestExactAlarms() =>
      _bestEffort('requestExactAlarms', () async {
        final android = (await _plugin)
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        if (android == null) return;
        if (await android.canScheduleExactNotifications() ?? false) return;
        await android.requestExactAlarmsPermission();
      });

  /// The reminder that the next workout is due: [title] and [body] at
  /// [at], replacing the last one. None when [at] has passed.
  static Future<void> scheduleDue({
    required DateTime at,
    required String title,
    required String body,
  }) {
    _dropOldDue();
    return book(
      id: dueId,
      kind: NotificationKind.due,
      atMs: at.millisecondsSinceEpoch,
      title: title,
      body: body,
    );
  }

  /// A reminder booked before it had an id of its own, dropped the first time
  /// this run books or takes back one, so that it never comes twice. The tag
  /// is no notification's: with it Android drops the booking and leaves
  /// what is showing under the id, the workout's status.
  static void _dropOldDue() {
    if (_oldDueDropped) return;
    _oldDueDropped = true;
    _inOrder(
      'dropOldDue',
      () async => (await _plugin).cancel(id: liveStatusId, tag: 'old_due'),
    );
  }

  static var _oldDueDropped = false;

  /// As a new run of the app has it.
  @visibleForTesting
  static void newRun() => _oldDueDropped = false;

  /// What the due reminder is booked as (`DueReminder`); null when it was
  /// taken back with the rest ([cancelAll]).
  static String? dueBooked;

  /// When the year's notification is booked for; null when it isn't, or
  /// was taken back with the rest ([cancelAll]).
  static DateTime? yearBooked;

  /// That the year is done and counted, said once at [at].
  static Future<void> scheduleYear({
    required DateTime at,
    required String title,
    required String body,
  }) {
    yearBooked = at;
    return book(
      id: yearId,
      kind: NotificationKind.year,
      atMs: at.millisecondsSinceEpoch,
      title: title,
      body: body,
    );
  }

  /// The due reminder, taken back.
  static Future<void> cancelDue() {
    _dropOldDue();
    return takeBack(dueId);
  }

  /// Notifications are best-effort everywhere: a plugin failure (revoked
  /// permission, missing platform implementation, OEM quirks) must never
  /// abort the workout flow that triggered it.
  static Future<void> _bestEffort(
    String operation,
    Future<void> Function() run,
  ) async {
    try {
      await run();
    } catch (e) {
      AppLogger.instance.warn('Notification', '$operation failed', error: e);
    }
  }

  /// Plays an in-app haptic when rest finishes while the app is active.
  /// Background delivery is still handled by the scheduled OS notification.
  static Future<void> playRestCompletionHaptic() =>
      _bestEffort('haptic', () async {
        for (var i = 0; i < 5; i++) {
          await HapticFeedback.vibrate();
          if (i < 4) {
            await Future<void>.delayed(const Duration(milliseconds: 220));
          }
        }
      });

  /// Comprehensive cleanup of all notifications.
  /// A workout's own, taken back when it is over or the next begins: its
  /// status, its rest, its timers. Not the reminders booked for later.
  static Future<void> cancelWorkout() async {
    // Asked for first: what the next workout books comes after.
    _word.removeWhere((id, _) => _isEnd(id));
    final ends = _inOrder('takeBackEnds', () => _takeBackEnds((_) => true));
    await LiveStatus.cancel();
    // A workout starts and ends whether or not the phone answers.
    await ends.timeout(_patience, onTimeout: () {});
  }

  static Future<void> cancelAll() async {
    yearBooked = null;
    dueBooked = null;
    await LiveStatus.cancel();
    _word.clear();
    await _inOrder('cancelAll', () async {
      _late.clear();
      await (await _plugin).cancelAll();
    });
  }

  static Future<List<PendingNotificationRequest>>
  getPendingNotifications() async {
    return (await _plugin).pendingNotificationRequests();
  }

  static Future<List<ActiveNotification>> getActiveNotifications() async {
    final android = (await _plugin)
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return android.getActiveNotifications();
    }
    // On iOS/Darwin, this is also available via the general plugin in newer versions,
    // but getActiveNotifications is specifically an Android-heavy API in some versions.
    // However, the latest flutter_local_notifications supports it.
    return (await _plugin).getActiveNotifications();
  }
}
