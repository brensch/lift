import 'dart:async';
import 'dart:io' show Directory, File, Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleState, WidgetsBinding, WidgetsBindingObserver;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_logger.dart';
import 'health_service.dart';
import 'notification_service.dart';
import '../logic/clock.dart';

/// A permission the app uses.
enum AppPermission {
  /// Notifications at all: the workout on the lock screen, rest alerts.
  notifications,

  /// Android 16's Live Updates: the workout as a chip in the status bar.
  liveUpdates,

  /// Android 12+'s exact alarms: the rest alert on time while asleep.
  exactAlarms,

  /// Health Connect / HealthKit: workouts saved, heart rate. The body
  /// weight is asked for where it's used.
  health,
}

/// What the phone says of a permission: on, off, or nothing to say (this
/// phone has no such thing, or won't tell).
enum PermissionState { on, off, unknown }

/// How the app reaches the OS: the plugins and its own channel. A test
/// gives its own.
class PermissionsPlatform {
  const PermissionsPlatform();

  static const _channel = MethodChannel('schlift/permissions');

  /// Phones only; desktop has neither Health nor these prompts.
  bool get supported => Platform.isAndroid || Platform.isIOS;

  Future<PermissionState> state(AppPermission p) async {
    switch (p) {
      case AppPermission.notifications:
        return _from(await NotificationService.notificationsEnabled());
      case AppPermission.liveUpdates:
        if (!Platform.isAndroid) return PermissionState.unknown;
        return _from(await _channel.invokeMethod<bool>('liveUpdatesEnabled'));
      case AppPermission.exactAlarms:
        return _from(await NotificationService.canScheduleExactAlarms());
      case AppPermission.health:
        return _from(await HealthService.workoutPermissionsGranted());
    }
  }

  static PermissionState _from(bool? on) => switch (on) {
    true => PermissionState.on,
    false => PermissionState.off,
    null => PermissionState.unknown,
  };

  /// Whether the app needs something this install was never asked for,
  /// though it was asked for the rest.
  Future<bool> neverAskedAll() => HealthService.heartRateNeverAsked();

  /// The OS's own prompt for [p], where it still has one.
  Future<void> request(AppPermission p) async {
    switch (p) {
      case AppPermission.notifications:
        await NotificationService.requestPermissions();
      case AppPermission.health:
        await HealthService.requestWorkoutHealthPermissions();
      case AppPermission.exactAlarms:
        // A settings page, not a dialog: it is the same as opening it.
        await NotificationService.requestExactAlarms();
      case AppPermission.liveUpdates:
        break;
    }
  }

  /// The system page where [p] is turned on by hand: for when its prompt
  /// won't show again (declined, or declined twice on Android).
  Future<void> openSettings(AppPermission p) async {
    if (Platform.isAndroid) {
      final method = switch (p) {
        AppPermission.notifications => 'openNotificationSettings',
        AppPermission.liveUpdates => 'openLiveUpdatesSettings',
        AppPermission.health => 'openHealthSettings',
        AppPermission.exactAlarms => null,
      };
      if (method == null) {
        await NotificationService.requestExactAlarms();
      } else {
        await _channel.invokeMethod<bool>(method);
      }
      return;
    }
    // iOS: the app's page in Settings, or the Health app, where the app's
    // access is under Sharing.
    final url = p == AppPermission.health
        ? Uri.parse('x-apple-health://')
        : Uri.parse('app-settings:');
    await launchUrl(url);
  }

  /// The file that says this install has been asked for its permissions:
  /// somewhere a backup never carries to a reinstall or a new phone
  /// (Android excludes install/ from backups; iOS never backs up Caches).
  Future<File> askedMarker() async {
    final Directory dir = Platform.isAndroid
        ? Directory('${(await getApplicationSupportDirectory()).path}/install')
        : await getApplicationCacheDirectory();
    return File('${dir.path}/permissions_asked');
  }
}

/// The app's permissions: asked for once per install, and watched after.
///
/// Right after sign-in the router shows PermissionsScreen when this install
/// hasn't been asked yet AND something the app needs is off; its button asks
/// for everything back to back (notifications, then every Health type in a
/// single sheet, then on Android the exact-alarm page). Whether this install
/// was asked is a file no backup carries: Android restores an app's
/// preferences after a reinstall but not the permissions, so a flag kept
/// there said "asked" to an install that never was, and notifications stayed
/// off with nothing to say so.
///
/// After that, the real state of each is read again whenever the app comes
/// to the front, for Settings' Permissions rows and the workout's notice
/// when notifications are off; [fix] turns one on, by its prompt while the
/// OS still shows it and by its settings page after.
class PermissionsService extends ChangeNotifier with WidgetsBindingObserver {
  PermissionsService({
    PermissionsPlatform platform = const PermissionsPlatform(),
  }) : _platform = platform;

  /// A test gives its own.
  static PermissionsService instance = PermissionsService();

  final PermissionsPlatform _platform;

  // Until load() runs nothing is pending, so a caller that skips main() —
  // the e2e harness pumps the app directly — never sees the screen and its
  // native dialogs, which would hang an integration_test.
  bool _asked = true;
  bool _neverAskedAll = false;
  bool _loaded = false;
  final Map<AppPermission, PermissionState> _states = {
    for (final p in AppPermission.values) p: PermissionState.unknown,
  };

  PermissionState stateOf(AppPermission p) => _states[p]!;

  /// The permissions the first-run screen asks for: the rest (Live Updates)
  /// come with notifications.
  static const _firstRun = [
    AppPermission.notifications,
    AppPermission.health,
    AppPermission.exactAlarms,
  ];

  bool get _anyMissing =>
      _firstRun.any((p) => _states[p] == PermissionState.off);

  /// Whether the router should show PermissionsScreen.
  bool get needsRequest => !_asked && (_anyMissing || _neverAskedAll);

  bool _reading = false;

  /// Whether [needsRequest] doesn't know yet: [load] is under way and this
  /// install may never have been asked.
  bool get reading => _reading;

  /// Reads whether this install has been asked, and the state of each
  /// permission.
  /// Asked before, the states (each a question to a plugin, which on
  /// Android answers on the thread that draws) wait for [quiet].
  Future<void> load({Future<void>? quiet}) async {
    if (!_platform.supported) return;
    _reading = true;
    try {
      await _read(quiet);
    } finally {
      _reading = false;
      notifyListeners();
    }
  }

  Future<void> _read(Future<void>? quiet) async {
    try {
      _asked = await (await _platform.askedMarker()).exists();
    } catch (e) {
      _asked = false;
      _warn('marker read failed', e);
    }
    // Asked by a version that left something out: asked again, once, on the
    // same screen. The OS shows only what it hasn't asked.
    if (_asked && !await _askedAgain()) {
      try {
        _neverAskedAll = await _platform.neverAskedAll();
      } catch (e) {
        _warn('never asked read failed', e);
      }
      if (_neverAskedAll) _asked = false;
    }
    // Asked before: nothing is asked again, whatever the states are, so
    // the router needn't wait for them (each is a question to the phone).
    if (_asked) {
      _reading = false;
      notifyListeners();
      await quiet;
    }
    await refresh();
    // Nothing to ask: everything is on already (allowed on an earlier
    // install, or given in Settings). Say so, so a later "off" is taken as
    // chosen, not as never asked.
    if (!_asked && !_anyMissing && !_neverAskedAll) await _markAsked();
    if (!_loaded) {
      _loaded = true;
      WidgetsBinding.instance.addObserver(this);
    }
    AppLogger.instance.info('Permissions', 'loaded', {
      'asked': _asked,
      for (final e in _states.entries) e.key.name: e.value.name,
    });
  }

  /// The file that says what an older version left out has been asked for:
  /// the phone can go on saying it never was (its sheet never came up), and
  /// the page is shown for it once.
  Future<File> _againMarker() async {
    final asked = await _platform.askedMarker();
    return File('${asked.path}_again');
  }

  Future<bool> _askedAgain() async {
    try {
      return await (await _againMarker()).exists();
    } catch (e) {
      _warn('marker read failed', e);
      return false;
    }
  }

  /// Reads each permission's state again.
  Future<void> refresh() async {
    var changed = false;
    for (final p in AppPermission.values) {
      PermissionState s;
      try {
        s = await _platform.state(p);
      } catch (e) {
        s = PermissionState.unknown;
        _warn('${p.name} state failed', e);
      }
      if (_states[p] != s) {
        _states[p] = s;
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  /// Back from the system's settings, or from anywhere: what changed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(refresh());
  }

  /// Asks for every permission, one system UI after the other. Each step is
  /// best-effort: a decline or a failure moves on to the next.
  Future<void> requestAll() async {
    AppLogger.instance.info('Permissions', 'requestAll');
    for (final p in _firstRun) {
      try {
        await _platform.request(p);
      } catch (e) {
        _warn('${p.name} request failed', e);
      }
    }
    _neverAskedAll = false;
    await _markAsked(all: true);
    await refresh();
    notifyListeners();
  }

  /// Turns [p] on: its prompt, where the OS still shows one; its settings
  /// page when that changed nothing. The state is read again on return.
  Future<void> fix(AppPermission p) async {
    AppLogger.instance.info('Permissions', 'fix', {'permission': p.name});
    try {
      if (p != AppPermission.liveUpdates && p != AppPermission.exactAlarms) {
        await _platform.request(p);
        await refresh();
        if (_states[p] != PermissionState.off) return;
      }
      await _platform.openSettings(p);
    } catch (e) {
      _warn('${p.name} fix failed', e);
    }
    await refresh();
  }

  /// The phone's page for the app's notifications. Where the app was never
  /// allowed any, its prompt comes first.
  Future<void> openNotifications() async {
    if (_states[AppPermission.notifications] == PermissionState.off) {
      return fix(AppPermission.notifications);
    }
    try {
      await _platform.openSettings(AppPermission.notifications);
    } catch (e) {
      _warn('notification settings failed', e);
    }
  }

  Future<void> _markAsked({bool all = false}) async {
    _asked = true;
    try {
      final marker = await _platform.askedMarker();
      await marker.parent.create(recursive: true);
      await marker.writeAsString('${Clock.nowMs()}');
      if (all) await (await _againMarker()).writeAsString('${Clock.nowMs()}');
    } catch (e) {
      _warn('marker write failed', e);
    }
  }

  void _warn(String what, Object e) =>
      AppLogger.instance.warn('Permissions', what, error: e);
}
