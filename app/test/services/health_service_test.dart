/// A phone without Health Connect: the plugin throws at everything asked of
/// it but whether there is one.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart';
import 'package:schlift/services/failure_reporter.dart';
import 'package:schlift/services/health_service.dart';

class _NoHealthConnect implements Health {
  @override
  Future<void> configure() async {}

  @override
  Future<HealthConnectSdkStatus?> getHealthConnectSdkStatus() async =>
      HealthConnectSdkStatus.sdkUnavailable;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('Google Health Connect is not available');
}

void main() {
  test('no Health Connect is nothing to report', () async {
    HealthService.androidPluginForTest = _NoHealthConnect();
    addTearDown(() => HealthService.androidPluginForTest = null);
    FailureReporter.instance.resetForTest();

    expect(await HealthService.workoutPermissionsGranted(), isNull);
    expect(await HealthService.bodyWeightAllowed(), isNull);
    expect(await HealthService.readLatestBodyWeight(), isNull);
    expect(await HealthService.readHeartRateZoneProfile(), isNull);
    await HealthService.requestBodyWeightPermission();
    await HealthService.requestWorkoutHealthPermissions();
    expect(FailureReporter.instance.held, isEmpty);
  });
}
