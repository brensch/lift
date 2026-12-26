import 'dart:io';

import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/services/permissions_service.dart';

/// A phone whose permissions a test sets: each prompt, when shown, gives
/// what [grantOnPrompt] says; [promptable] says whether the OS still shows
/// one.
class FakePlatform extends PermissionsPlatform {
  FakePlatform(this.marker, Map<AppPermission, PermissionState> states)
    : states = Map.of(states);

  final File marker;
  final Map<AppPermission, PermissionState> states;
  final requested = <AppPermission>[];
  final opened = <AppPermission>[];
  bool grantOnPrompt = true;
  bool promptable = true;
  bool leftOut = false;

  @override
  bool get supported => true;

  @override
  Future<PermissionState> state(AppPermission p) async =>
      states[p] ?? PermissionState.unknown;

  @override
  Future<bool> neverAskedAll() async => leftOut;

  @override
  Future<void> request(AppPermission p) async {
    requested.add(p);
    if (p == AppPermission.health) leftOut = false;
    if (promptable && grantOnPrompt && states[p] == PermissionState.off) {
      states[p] = PermissionState.on;
    }
  }

  @override
  Future<void> openSettings(AppPermission p) async => opened.add(p);

  @override
  Future<File> askedMarker() async => marker;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late File marker;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('permissions');
    marker = File('${dir.path}/install/permissions_asked');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  const allOff = {
    AppPermission.notifications: PermissionState.off,
    AppPermission.liveUpdates: PermissionState.unknown,
    AppPermission.exactAlarms: PermissionState.off,
    AppPermission.health: PermissionState.off,
  };
  const allOn = {
    AppPermission.notifications: PermissionState.on,
    AppPermission.liveUpdates: PermissionState.on,
    AppPermission.exactAlarms: PermissionState.on,
    AppPermission.health: PermissionState.on,
  };

  test('a new install with everything off is asked', () async {
    final s = PermissionsService(platform: FakePlatform(marker, allOff));
    await s.load();
    expect(s.needsRequest, isTrue);
  });

  test('a reinstall whose old preferences came back is still asked: '
      'the marker is not in them', () async {
    // What Android restored is the old preferences; the marker never is.
    final s = PermissionsService(platform: FakePlatform(marker, allOff));
    await s.load();
    expect(marker.existsSync(), isFalse);
    expect(s.needsRequest, isTrue);
  });

  test('nothing off, nothing asked: the screen is skipped and the install '
      'counts as asked', () async {
    final s = PermissionsService(platform: FakePlatform(marker, allOn));
    await s.load();
    expect(s.needsRequest, isFalse);
    expect(marker.existsSync(), isTrue);
  });

  test(
    'asking once is enough: declined, the screen does not come back',
    () async {
      final platform = FakePlatform(marker, allOff)..grantOnPrompt = false;
      final s = PermissionsService(platform: platform);
      await s.load();
      await s.requestAll();
      expect(platform.requested, [
        AppPermission.notifications,
        AppPermission.health,
        AppPermission.exactAlarms,
      ]);
      expect(s.needsRequest, isFalse);
      // The next launch of the same install.
      final again = PermissionsService(platform: platform);
      await again.load();
      expect(again.needsRequest, isFalse);
      expect(again.stateOf(AppPermission.notifications), PermissionState.off);
    },
  );

  test('an install asked by a version that left something out is asked '
      'again, once', () async {
    marker
      ..createSync(recursive: true)
      ..writeAsStringSync('1');
    final platform = FakePlatform(marker, allOn)..leftOut = true;
    final s = PermissionsService(platform: platform);
    await s.load();
    expect(s.needsRequest, isTrue);
    await s.requestAll();
    expect(platform.requested, contains(AppPermission.health));
    expect(s.needsRequest, isFalse);
    // The next launch of the same install.
    final again = PermissionsService(platform: platform);
    await again.load();
    expect(again.needsRequest, isFalse);
  });

  test(
    'a phone that goes on saying it was never asked is asked once',
    () async {
      marker
        ..createSync(recursive: true)
        ..writeAsStringSync('1');
      final s = PermissionsService(
        platform: FakePlatform(marker, allOn)..leftOut = true,
      );
      await s.load();
      expect(s.needsRequest, isTrue);
      await s.requestAll();
      // Its sheet never came up: the next launch finds it still unasked.
      final again = PermissionsService(
        platform: FakePlatform(marker, allOn)..leftOut = true,
      );
      await again.load();
      expect(again.needsRequest, isFalse);
    },
  );

  test(
    'fix asks first, and opens settings only when that changed nothing',
    () async {
      final platform = FakePlatform(marker, allOff);
      final s = PermissionsService(platform: platform);
      await s.load();
      await s.fix(AppPermission.notifications);
      expect(s.stateOf(AppPermission.notifications), PermissionState.on);
      expect(platform.opened, isEmpty);

      platform.promptable = false;
      await s.fix(AppPermission.health);
      expect(platform.opened, [AppPermission.health]);
    },
  );

  test(
    'live updates and exact alarms go straight to their settings page',
    () async {
      final platform = FakePlatform(marker, {
        ...allOn,
        AppPermission.liveUpdates: PermissionState.off,
      });
      final s = PermissionsService(platform: platform);
      await s.load();
      await s.fix(AppPermission.liveUpdates);
      expect(platform.requested, isEmpty);
      expect(platform.opened, [AppPermission.liveUpdates]);
    },
  );

  test(
    'turned on in the system settings, it reads on when the app is back',
    () async {
      final platform = FakePlatform(marker, allOff);
      final s = PermissionsService(platform: platform);
      await s.load();
      platform.states[AppPermission.notifications] = PermissionState.on;
      s.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);
      expect(s.stateOf(AppPermission.notifications), PermissionState.on);
    },
  );
}
