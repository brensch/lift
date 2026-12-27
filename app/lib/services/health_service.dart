import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:health/health.dart';
import '../gen/copy.dart';
import '../logic/failure.dart';
import 'app_logger.dart';
import '../logic/clock.dart';

class HeartRateZoneProfile {
  final double? restingHeartRateBpm;
  final int estimatedMaxHeartRateBpm;

  const HeartRateZoneProfile({
    required this.restingHeartRateBpm,
    required this.estimatedMaxHeartRateBpm,
  });

  bool get hasRestingHeartRate =>
      restingHeartRateBpm != null && restingHeartRateBpm! > 0;
}

/// A body weight Health holds, and when it was measured.
class HealthWeight {
  final double kg;
  final DateTime measuredAt;
  const HealthWeight(this.kg, this.measuredAt);
}

/// A finished workout as it goes into Health: what
/// [HealthService.writeCompletedWorkout] writes, built from the workout as
/// the account records it (`health_saves.dart`).
class HealthWorkoutRecord {
  final String workoutId;
  final int startedAtMs;
  final int endedAtMs;
  final String title;
  final int activeKcal;

  /// The heart rate heard during the workout, in time order: when (unix
  /// ms) and beats per minute, one entry each.
  final List<int> heartRateAtMs;
  final List<int> heartRateBpm;

  const HealthWorkoutRecord({
    required this.workoutId,
    required this.startedAtMs,
    required this.endedAtMs,
    required this.title,
    required this.activeKcal,
    required this.heartRateAtMs,
    required this.heartRateBpm,
  });
}

/// How a write into Health went.
enum HealthWriteResult {
  /// Health holds the workout.
  stored,

  /// Health won't take it however often it's asked: the write was
  /// declined, there is no Health on this phone, or the workout is one it
  /// can't hold.
  refused,

  /// It didn't go this time; it may next time.
  failed,
}

class HealthService {
  // MET value for traditional strength training from the 2011 Compendium of
  // Physical Activities (Ainsworth et al., Med Sci Sports Exerc 43(8):1575-81).
  // MET formula: calories = MET × 3.5 × body_weight_kg × duration_min / 200
  static const _strengthTrainingMet = 3.5;
  // Fallback flat rate when bodyweight is unknown (conservative estimate).
  static const _fallbackKcalPerMin = 5.0;

  /// Resting, in the same METs: what the body burns anyway. A workout's
  /// active calories, what Health counts as its burn, are the rest.
  static const _restingMet = 1.0;

  /// The workout into Health in one write, on Android
  /// (health/HealthWorkout.kt) and iPhone (HealthWorkoutPlugin.swift).
  static const _workoutChannel = MethodChannel('schlift/health_workout');

  static Future<HeartRateZoneProfile?>? _zoneProfile;
  static bool _healthPermissionRequestInFlight = false;

  /// Health lives only on the phones (Health Connect, Apple Health). On any
  /// other platform — the desktop build the e2e scenarios run — every read
  /// and write here does nothing.
  static bool get available =>
      androidPluginForTest != null ||
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Stands in for the plugin, on an Android phone.
  @visibleForTesting
  static Health? androidPluginForTest;

  /// The phone's Health, ready to be asked; null when it has none. Every use
  /// starts here: without Health Connect the plugin throws at any question
  /// but this one.
  static Future<Health?> _onThisPhone() async {
    if (!available) return null;
    final health = androidPluginForTest ?? Health();
    await health.configure();
    if ((androidPluginForTest != null || Platform.isAndroid) &&
        await health.getHealthConnectSdkStatus() !=
            HealthConnectSdkStatus.sdkAvailable) {
      return null;
    }
    return health;
  }

  /// Every Health type the app uses but the body weight, which is asked for
  /// on its own ([requestBodyWeightPermission]), with the access it wants to
  /// each: what [requestWorkoutHealthPermissions] asks for.
  static (List<HealthDataType>, List<HealthDataAccess>) _workoutTypes(
    Health health,
  ) {
    final types = <HealthDataType>[];
    final access = <HealthDataAccess>[];
    void want(HealthDataType type, HealthDataAccess accessLevel) {
      if (health.isDataTypeAvailable(type)) {
        types.add(type);
        access.add(accessLevel);
      }
    }

    // The workout's heart rate, saved with it. On iPhone it is read too: the
    // Apple Watch app's live heart rate comes from HealthKit, under what is
    // allowed here, and without the read it gets none and nothing says so.
    // Android's comes over the Data Layer, and is never read from Health.
    want(
      HealthDataType.HEART_RATE,
      Platform.isIOS ? HealthDataAccess.READ_WRITE : HealthDataAccess.WRITE,
    );
    // WRITE-only: we save energy burned onto the workout record but never read
    // active calories back (no getHealthDataFromTypes for this type anywhere).
    want(HealthDataType.ACTIVE_ENERGY_BURNED, HealthDataAccess.WRITE);
    // Saving the completed workout. writeWorkoutData batches the exercise
    // session together with a TotalCaloriesBurned record in a single insert, so
    // without the total-calories write grant the WHOLE workout write is rejected
    // (SecurityException) and nothing reaches Health Connect. Request it here so
    // the user is actually prompted for it — declaring it in the manifest alone
    // is not enough.
    want(HealthDataType.WORKOUT, HealthDataAccess.WRITE);
    want(HealthDataType.TOTAL_CALORIES_BURNED, HealthDataAccess.WRITE);
    // Heart-rate zone chart inputs.
    want(HealthDataType.RESTING_HEART_RATE, HealthDataAccess.READ);

    return (types, access);
  }

  /// Whether Health is set up as the app needs: true when it is, false when
  /// something is missing, null when it can't be told or there is no Health
  /// on this phone. Never prompts. iOS hides whether reads were allowed, so
  /// there it is the workout write alone, the one it does tell.
  static Future<bool?> workoutPermissionsGranted() async {
    try {
      final health = await _onThisPhone();
      if (health == null) return null;
      if (Platform.isIOS) {
        return await health.hasPermissions(
          [HealthDataType.WORKOUT],
          permissions: [HealthDataAccess.WRITE],
        );
      }
      final (types, access) = _workoutTypes(health);
      if (types.isEmpty) return null;
      return await health.hasPermissions(types, permissions: access);
    } catch (e) {
      AppLogger.instance.warn(
        'Health',
        'workoutPermissionsGranted failed',
        error: e,
      );
      return null;
    }
  }

  /// Whether this iPhone was never asked to let the heart rate be read: set
  /// up by one of the versions that forgot to (1.0.2 to 26.52.6). iOS tells
  /// this of a read, though never the answer. Never prompts.
  static Future<bool> heartRateNeverAsked() async {
    if (kIsWeb || !Platform.isIOS) return false;
    try {
      return await _workoutChannel.invokeMethod<bool>('heartRateNeverAsked') ??
          false;
    } catch (e) {
      AppLogger.instance.warn('Health', 'heartRateNeverAsked failed', error: e);
      return false;
    }
  }

  /// What the phone calls its Health: "Health Connect", "Apple Health".
  static String get storeName =>
      Platform.isIOS ? copy.health.storeIos : copy.health.storeAndroid;

  /// Whether the app may read the body weight. Null when the phone won't say:
  /// iOS never does for a read. Never prompts.
  static Future<bool?> bodyWeightAllowed() async {
    try {
      final health = await _onThisPhone();
      if (health == null) return null;
      return await health.hasPermissions(
        [HealthDataType.WEIGHT],
        permissions: [HealthDataAccess.READ],
      );
    } catch (e) {
      AppLogger.instance.warn('Health', 'bodyWeightAllowed failed', error: e);
      return null;
    }
  }

  /// Asks to read the body weight, if it hasn't been allowed: only ever from
  /// a tap that asks for Health's weight (setup's bodyweight step, Settings).
  /// The phone decides whether its sheet still shows.
  static Future<void> requestBodyWeightPermission() async {
    if (!available || _healthPermissionRequestInFlight) return;
    _healthPermissionRequestInFlight = true;
    try {
      final health = await _onThisPhone();
      if (health == null) return;
      const types = [HealthDataType.WEIGHT];
      const access = [HealthDataAccess.READ];
      if (await bodyWeightAllowed() == true) return;
      await health.requestAuthorization(types, permissions: access);
    } catch (e) {
      AppLogger.instance.warn(
        'Health',
        'requestBodyWeightPermission failed',
        error: e,
      );
    } finally {
      _healthPermissionRequestInFlight = false;
    }
  }

  /// Requests every Health permission the app uses but the body weight, in a
  /// SINGLE system sheet.
  ///
  /// The only other Health prompt, and its only caller is PermissionsService: on
  /// the first-run screen, and when the person taps Health in Settings while
  /// it is off. Never before a read or write: iOS HealthKit hides read-permission status (`hasPermissions`
  /// returns null for reads), so checking it before each read/write makes the
  /// app re-request forever; and firing several separate authorization
  /// requests (live HR read, HR-sample write, workout write, resting HR, …)
  /// makes iOS present a cascade of sheets that appear to "reset" when you
  /// grant them. We ask for the full union up front and on request only:
  /// every read/write simply attempts the operation and silently no-ops if
  /// the user declined.
  static Future<void> requestWorkoutHealthPermissions() async {
    if (!available) return;
    // Another request is mid-flight; don't stack a competing sheet.
    if (_healthPermissionRequestInFlight) return;
    _healthPermissionRequestInFlight = true;
    try {
      final health = await _onThisPhone();
      if (health == null) return;

      final (types, access) = _workoutTypes(health);
      if (types.isEmpty) return;
      AppLogger.instance.info('Health', 'requestWorkoutHealthPermissions', {
        'types': types.map((t) => t.name).toList(),
      });
      await health.requestAuthorization(types, permissions: access);
    } catch (e) {
      AppLogger.instance.warn(
        'Health',
        'requestWorkoutHealthPermissions failed',
        error: e,
      );
    } finally {
      _healthPermissionRequestInFlight = false;
    }
  }

  /// The most recent body weight in Health and when it was measured, or
  /// null when there is none or the WEIGHT read was never granted. Never
  /// prompts.
  static Future<HealthWeight?> readLatestBodyWeight() async {
    if (!available) return null;
    try {
      AppLogger.instance.info('Health', 'readLatestBodyWeightKg', {
        'phase': 'start',
        'platform': Platform.isAndroid
            ? 'android'
            : Platform.isIOS
            ? 'ios'
            : 'other',
      });
      final health = await _onThisPhone();
      if (health == null) return null;

      const type = HealthDataType.WEIGHT;
      if (!health.isDataTypeAvailable(type)) {
        AppLogger.instance.warn(
          'Health',
          'weight unavailable',
          error: Expected.noHealth,
        );
        return null;
      }

      final permissions = [HealthDataAccess.READ];
      final hasPerms = await health.hasPermissions([
        type,
      ], permissions: permissions);
      AppLogger.instance.info('Health', 'weight permissions', {
        'hasPerms': hasPerms,
      });
      // iOS reports null for reads whatever the answer was: try the read,
      // which comes back empty when it was declined.
      if (hasPerms == false) return null;

      final now = Clock.now();
      final recentPoints = await health.getHealthDataFromTypes(
        types: [type],
        startTime: now.subtract(const Duration(days: 30)),
        endTime: now,
      );
      var latest = _latestPoint(recentPoints, type);
      AppLogger.instance.info('Health', 'weight recent read', {
        'points': recentPoints.length,
        'found': latest != null,
      });

      if (latest == null && Platform.isAndroid) {
        try {
          final historicalPoints = await health.getHealthDataFromTypes(
            types: [type],
            startTime: now.subtract(const Duration(days: 365)),
            endTime: now,
          );
          latest = _latestPoint(historicalPoints, type);
          AppLogger.instance.info('Health', 'weight historical read', {
            'points': historicalPoints.length,
            'found': latest != null,
          });
        } catch (e) {
          AppLogger.instance.warn(
            'Health',
            'weight historical read failed',
            error: e,
          );
        }
      }

      AppLogger.instance.info('Health', 'readLatestBodyWeightKg', {
        'phase': 'done',
        'weightKg': latest?.kg,
      });
      return latest;
    } catch (e) {
      AppLogger.instance.error(
        'Health',
        'readLatestBodyWeightKg failed',
        error: e,
      );
      return null;
    }
  }

  static int estimateCalories({
    required double durationMinutes,
    required double bodyWeightKg,
  }) {
    if (bodyWeightKg > 0) {
      return (_strengthTrainingMet * 3.5 * bodyWeightKg * durationMinutes / 200)
          .round();
    }
    return (durationMinutes * _fallbackKcalPerMin).round();
  }

  /// The calories over resting that [estimateCalories] counts: what the
  /// training burned beyond what the body would have anyway, which is what
  /// Health counts as a workout's burn.
  static int estimateActiveCalories({
    required double durationMinutes,
    required double bodyWeightKg,
  }) {
    const activeShare =
        (_strengthTrainingMet - _restingMet) / _strengthTrainingMet;
    return (estimateCalories(
              durationMinutes: durationMinutes,
              bodyWeightKg: bodyWeightKg,
            ) *
            activeShare)
        .round();
  }

  /// The finished workout into Health in one write: the session, the
  /// active calories it burned and every heart-rate sample of it, all or
  /// nothing (HealthKit's workout builder; one Health Connect insert). Its
  /// records carry the workout's id, so writing it again replaces it rather
  /// than adding a copy: a retry after a write that did land is harmless.
  static Future<HealthWriteResult> writeCompletedWorkout(
    HealthWorkoutRecord workout,
  ) async {
    if (!available) return HealthWriteResult.refused;
    AppLogger.instance.info('Health', 'writeCompletedWorkout', {
      'minutes': ((workout.endedAtMs - workout.startedAtMs) / 60000).round(),
      'activeKcal': workout.activeKcal,
      'heartRateSamples': workout.heartRateAtMs.length,
    });
    try {
      final stored = await _workoutChannel.invokeMethod<bool>('write', {
        'workoutId': workout.workoutId,
        'startMs': workout.startedAtMs,
        'endMs': workout.endedAtMs,
        'title': workout.title,
        'activeKcal': workout.activeKcal.toDouble(),
        'heartRateAtMs': Int64List.fromList(workout.heartRateAtMs),
        'heartRateBpm': Int32List.fromList(workout.heartRateBpm),
      });
      return stored == true
          ? HealthWriteResult.stored
          : HealthWriteResult.failed;
    } on PlatformException catch (e) {
      AppLogger.instance.warn(
        'Health',
        'writeCompletedWorkout failed',
        error: e,
      );
      // Declined, no Health on this phone, or a workout it won't take:
      // asking again changes nothing.
      return const {'denied', 'unavailable', 'invalid_args'}.contains(e.code)
          ? HealthWriteResult.refused
          : HealthWriteResult.failed;
    } on MissingPluginException {
      return HealthWriteResult.refused;
    }
  }

  /// Read once, and kept once there is a resting heart rate: until then
  /// each chart asks again, as it may have been allowed or measured since.
  static Future<HeartRateZoneProfile?> readHeartRateZoneProfile() async {
    if (!available) return null;
    final reading = _zoneProfile ??= _readHeartRateZoneProfileImpl();
    final profile = await reading;
    if (!(profile?.hasRestingHeartRate ?? false) &&
        identical(_zoneProfile, reading)) {
      _zoneProfile = null;
    }
    return profile;
  }

  /// Never prompts: without the resting HR read it returns null.
  static Future<HeartRateZoneProfile?> _readHeartRateZoneProfileImpl() async {
    try {
      final health = await _onThisPhone();
      if (health == null) return null;

      final supportedTypes = <HealthDataType>[];
      if (health.isDataTypeAvailable(HealthDataType.RESTING_HEART_RATE)) {
        supportedTypes.add(HealthDataType.RESTING_HEART_RATE);
      }
      if (supportedTypes.isEmpty) return null;

      final permissions = List<HealthDataAccess>.filled(
        supportedTypes.length,
        HealthDataAccess.READ,
      );

      final hasPerms = await health.hasPermissions(
        supportedTypes,
        permissions: permissions,
      );
      // iOS reports null for reads whatever the answer was: try the read,
      // which comes back empty when it was declined.
      if (hasPerms == false) return null;

      final now = Clock.now();
      final lookback = Platform.isAndroid
          ? now.subtract(const Duration(days: 30))
          : DateTime(now.year - 2, now.month, now.day);
      double? restingHr;
      if (supportedTypes.contains(HealthDataType.RESTING_HEART_RATE)) {
        final restingPoints = await health.getHealthDataFromTypes(
          types: [HealthDataType.RESTING_HEART_RATE],
          startTime: lookback,
          endTime: now,
        );
        debugPrint(
          'Health: RESTING_HEART_RATE points (recent window)=${restingPoints.length}',
        );
        restingHr = _latestNumericValueForType(
          restingPoints,
          HealthDataType.RESTING_HEART_RATE,
        );
        if (restingHr == null && Platform.isAndroid) {
          // Nothing in the last 30 days: a year back. Health Connect hands
          // over what is from up to 30 days before the app was first allowed
          // in, and nothing older (the app asks for no history).
          try {
            final olderPoints = await health.getHealthDataFromTypes(
              types: [HealthDataType.RESTING_HEART_RATE],
              startTime: now.subtract(const Duration(days: 365)),
              endTime: now,
            );
            debugPrint(
              'Health: RESTING_HEART_RATE points (365d window)=${olderPoints.length}',
            );
            restingHr = _latestNumericValueForType(
              olderPoints,
              HealthDataType.RESTING_HEART_RATE,
            );
          } catch (e) {
            AppLogger.instance.warn(
              'Health',
              'resting heart rate historical read failed',
              error: e,
            );
          }
        }
        debugPrint('Health: selected resting HR=$restingHr');
      }

      return HeartRateZoneProfile(
        restingHeartRateBpm: restingHr,
        // No age (the app reads no date of birth): zones count from a
        // maximum of 200, on every phone.
        estimatedMaxHeartRateBpm: 200,
      );
    } catch (e) {
      AppLogger.instance.warn(
        'Health',
        'readHeartRateZoneProfile failed',
        error: e,
      );
      return null;
    }
  }

  /// The newest positive reading of [type] in [points], and when it was
  /// measured.
  static HealthWeight? _latestPoint(
    List<HealthDataPoint> points,
    HealthDataType type,
  ) {
    final matches = points.where((p) => p.type == type).toList()
      ..sort((a, b) => b.dateTo.compareTo(a.dateTo));
    for (final point in matches) {
      final v = _numericValue(point);
      if (v != null && v > 0) return HealthWeight(v.toDouble(), point.dateTo);
    }
    return null;
  }

  static double? _latestNumericValueForType(
    List<HealthDataPoint> points,
    HealthDataType type,
  ) {
    final matches = points.where((p) => p.type == type).toList()
      ..sort((a, b) => b.dateTo.compareTo(a.dateTo));
    for (final point in matches) {
      final v = _numericValue(point);
      if (v != null && v > 0) return v.toDouble();
    }
    return null;
  }

  static num? _numericValue(HealthDataPoint point) {
    final value = point.value;
    if (value is NumericHealthValue) return value.numericValue;
    final json = value.toJson();
    final dynamic numeric = json['numericValue'];
    if (numeric is num) return numeric;
    return null;
  }
}
