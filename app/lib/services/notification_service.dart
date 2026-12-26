import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../gen/copy.dart';
import 'package:flutter/services.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'app_logger.dart';
import 'live_status.dart';
import 'notification_kinds.dart';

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

  static const _restNotificationId = 1;
  static const _dueNotificationId = 2;
  static const _yearNotificationId = 3;

  /// A Time page timer's notification: this plus the timer's id.
  static const _timerNotificationIds = 1000;

  /// Past any timer's: what others show (a push's).
  static const _otherIds = 100000;

  /// The timers' bookings, showings and cancels, one after another in the
  /// order asked: a cancel never overtakes the booking it takes back.
  static Future<void> _timerOps = Future.value();

  static Future<void> _timerOp(String operation, Future<void> Function() run) {
    final done = _timerOps.then((_) => _bestEffort(operation, run));
    _timerOps = done;
    return done;
  }

  /// Timers live only while the app does: any booked by an earlier run of
  /// it are taken back, so none rings for a timer that is gone.
  static Future<void> cancelStaleTimers() =>
      _timerOp('cancelStaleTimers', () async {
        final plugin = await _plugin;
        for (final p in await plugin.pendingNotificationRequests()) {
          if (p.id >= _timerNotificationIds) await plugin.cancel(id: p.id);
        }
        for (final shown in await getActiveNotifications()) {
          final id = shown.id;
          if (id != null && id >= _timerNotificationIds && id < _otherIds) {
            await plugin.cancel(id: id);
          }
        }
      });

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

  /// Schedules a rest-complete notification for the future.
  /// Used when the app might go into the background.
  static Future<void> scheduleRest({
    required int restUntilMs,
    required String soundPresetId,
    String? title,
    required String body,
  }) => _bestEffort('scheduleRest', () async {
    _knowZones();
    // Clear any existing rest notifications first
    await cancelRest();

    final scheduledTime = tz.TZDateTime.fromMillisecondsSinceEpoch(
      tz.local,
      restUntilMs,
    );

    // Don't schedule if already in the past
    if (scheduledTime.isBefore(tz.TZDateTime.now(tz.local))) return;

    const kind = NotificationKind.rest;
    final androidSound = RawResourceAndroidNotificationSound(
      'sound_$soundPresetId',
    );

    final androidDetails = AndroidNotificationDetails(
      kind.channel(soundPresetId),
      kind.label,
      channelDescription: kind.description,
      importance: Importance.high,
      priority: Priority.high,
      sound: androidSound,
      playSound: true,
      enableVibration: true,
      category: AndroidNotificationCategory.alarm,
    );

    final darwinDetails = DarwinNotificationDetails(
      sound: 'sounds/sound_$soundPresetId.wav',
      presentSound: true,
      presentAlert: true,
    );

    const linuxDetails = LinuxNotificationDetails(defaultActionName: 'Open');

    final details = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      linux: linuxDetails,
    );
    Future<void> schedule(AndroidScheduleMode mode) async =>
        (await _plugin).zonedSchedule(
          id: _restNotificationId,
          title: title ?? copy.restNotification.title,
          body: body,
          scheduledDate: scheduledTime,
          notificationDetails: details,
          androidScheduleMode: mode,
          matchDateTimeComponents: null,
          payload: '$restUntilMs',
        );
    // Exact alarms need a permission the user may not have granted
    // (common on Android 14+); fall back to inexact. Any other failure —
    // including the fallback's — is _bestEffort's to swallow.
    try {
      await schedule(AndroidScheduleMode.exactAllowWhileIdle);
    } catch (e) {
      await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
    }
  });

  /// A Time page timer's notification: like the rest timer's (its sound,
  /// an alarm), one for each timer by its id.
  static NotificationDetails _timerDetails(String soundPresetId) {
    const kind = NotificationKind.timer;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        kind.channel(soundPresetId),
        kind.label,
        channelDescription: kind.description,
        importance: Importance.high,
        priority: Priority.high,
        sound: RawResourceAndroidNotificationSound('sound_$soundPresetId'),
        playSound: true,
        enableVibration: true,
        category: AndroidNotificationCategory.alarm,
      ),
      iOS: DarwinNotificationDetails(
        sound: 'sounds/sound_$soundPresetId.wav',
        presentSound: true,
        presentAlert: true,
      ),
      linux: const LinuxNotificationDetails(defaultActionName: 'Open'),
    );
  }

  /// A timer that has just run out: its notification, now, in place of
  /// the one booked for it.
  static Future<void> showTimer({
    required int timerId,
    required String soundPresetId,
  }) => _timerOp('showTimer', () async {
    // The one booked for this moment goes: shown once, not again when
    // the phone gets round to it.
    await (await _plugin).cancel(id: _timerNotificationIds + timerId);
    await (await _plugin).show(
      id: _timerNotificationIds + timerId,
      title: copy.timerNotification.title,
      body: copy.timerNotification.body,
      notificationDetails: _timerDetails(soundPresetId),
    );
  });

  /// A timer running out at [atMs], booked with the phone: shown even if
  /// the app is closed by then. Without the exact-alarm permission the
  /// phone may show it late; while the app is open, [showTimer] shows it
  /// on time in its place.
  static Future<void> scheduleTimer({
    required int timerId,
    required int atMs,
    required String soundPresetId,
  }) => _timerOp('scheduleTimer', () async {
    _knowZones();
    final id = _timerNotificationIds + timerId;
    await (await _plugin).cancel(id: id);
    final when = tz.TZDateTime.fromMillisecondsSinceEpoch(tz.local, atMs);
    if (when.isBefore(tz.TZDateTime.now(tz.local))) return;
    final details = _timerDetails(soundPresetId);
    Future<void> schedule(AndroidScheduleMode mode) async =>
        (await _plugin).zonedSchedule(
          id: id,
          title: copy.timerNotification.title,
          body: copy.timerNotification.body,
          scheduledDate: when,
          notificationDetails: details,
          androidScheduleMode: mode,
        );
    try {
      await schedule(AndroidScheduleMode.exactAllowWhileIdle);
    } catch (e) {
      await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
    }
  });

  /// A timer's notification, taken back: not yet shown, or shown.
  static Future<void> cancelTimer(int timerId) => _timerOp(
    'cancelTimer',
    () async => (await _plugin).cancel(id: _timerNotificationIds + timerId),
  );

  /// The reminder that the next workout is due: [title] and [body] at
  /// [at], replacing the last one. None when [at] has passed.
  static Future<void> scheduleDue({
    required DateTime at,
    required String title,
    required String body,
  }) => _remind(
    _dueNotificationId,
    NotificationKind.due,
    at: at,
    title: title,
    body: body,
  );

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
    return _remind(
      _yearNotificationId,
      NotificationKind.year,
      at: at,
      title: title,
      body: body,
    );
  }

  static Future<void> _remind(
    int id,
    NotificationKind kind, {
    required DateTime at,
    required String title,
    required String body,
  }) => _bestEffort('remind ${kind.name}', () async {
    _knowZones();
    await (await _plugin).cancel(id: id);
    final when = tz.TZDateTime.fromMillisecondsSinceEpoch(
      tz.local,
      at.millisecondsSinceEpoch,
    );
    if (when.isBefore(tz.TZDateTime.now(tz.local))) return;
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        kind.channel(''),
        kind.label,
        channelDescription: kind.description,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        category: AndroidNotificationCategory.reminder,
      ),
      iOS: const DarwinNotificationDetails(presentAlert: true),
      linux: const LinuxNotificationDetails(defaultActionName: 'Open'),
    );
    // A reminder needn't be to the second: no exact alarm asked for.
    await (await _plugin).zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: when,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  });

  /// The due reminder, taken back.
  static Future<void> cancelDue() => _bestEffort(
    'cancelDue',
    () async => (await _plugin).cancel(id: _dueNotificationId),
  );

  /// Notifications are best-effort everywhere: a plugin failure (revoked
  /// permission, missing platform implementation, OEM quirks) must never
  /// abort the workout flow that triggered it. scheduleRest carries its
  /// own two-step fallback; everything else funnels through here.
  static Future<void> _bestEffort(
    String operation,
    Future<void> Function() run,
  ) async {
    try {
      await run();
    } catch (e) {
      AppLogger.instance.warn('Notification', '$operation failed', {
        'error': e.toString(),
      });
    }
  }

  /// Cancels any pending or active rest notifications.
  static Future<void> cancelRest() => _bestEffort(
    'cancelRest',
    () async => (await _plugin).cancel(id: _restNotificationId),
  );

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
    await LiveStatus.cancel();
    await cancelRest();
    await cancelStaleTimers();
  }

  static Future<void> cancelAll() async {
    yearBooked = null;
    dueBooked = null;
    await LiveStatus.cancel();
    await _bestEffort('cancelAll', () async => (await _plugin).cancelAll());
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
