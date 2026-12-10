import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:health/health.dart';
import 'app_logger.dart';
import '../logic/clock.dart';

class HeartRateZoneProfile {
  final int? ageYears;
  final double? restingHeartRateBpm;
  final int estimatedMaxHeartRateBpm;

  const HeartRateZoneProfile({
    required this.ageYears,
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

  static Future<HeartRateZoneProfile?>? _cachedZoneProfileFuture;
  static bool _healthPermissionRequestInFlight = false;

  /// Health lives only on the phones (Health Connect, Apple Health). On any
  /// other platform — the desktop build the e2e scenarios run — every read
  /// and write here does nothing.
  static bool get available =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Every Health type the app uses, with the access it wants to each:
  /// what [requestWorkoutHealthPermissions] asks for.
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

    // The workout's heart rate, saved with it. Never read back: the watch's
    // live heart rate comes over the Data Layer, not Health.
    want(HealthDataType.HEART_RATE, HealthDataAccess.WRITE);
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
    if (Platform.isIOS) {
      want(HealthDataType.BIRTH_DATE, HealthDataAccess.READ);
    }
    // Body-weight import for calorie maths.
    want(HealthDataType.WEIGHT, HealthDataAccess.READ);

    return (types, access);
  }

  /// Whether Health is set up as the app needs: true when it is, false when
  /// something is missing, null when it can't be told or there is no Health
  /// on this phone. Never prompts. iOS hides whether reads were allowed, so
  /// there it is the workout write alone, the one it does tell.
  static Future<bool?> workoutPermissionsGranted() async {
    if (!available) return null;
    try {
      final health = Health();
      await health.configure();
      if (Platform.isAndroid &&
          await health.getHealthConnectSdkStatus() !=
              HealthConnectSdkStatus.sdkAvailable) {
        return null;
      }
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
      AppLogger.instance.warn('Health', 'workoutPermissionsGranted failed', {
        'error': e.toString(),
      });
      return null;
    }
  }

  /// Requests every Health permission the app uses, in a SINGLE system sheet.
  ///
  /// The ONLY Health prompt, and its only caller is PermissionsService: on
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
      final health = Health();
      await health.configure();

      final (types, access) = _workoutTypes(health);
      if (types.isEmpty) return;
      AppLogger.instance.info('Health', 'requestWorkoutHealthPermissions', {
        'types': types.map((t) => t.name).toList(),
      });
      await health.requestAuthorization(types, permissions: access);
    } catch (e, st) {
      debugPrint('Health: requestWorkoutHealthPermissions failed: $e\n$st');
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
      final health = Health();
      await health.configure();

      const type = HealthDataType.WEIGHT;
      if (!health.isDataTypeAvailable(type)) {
        AppLogger.instance.warn('Health', 'weight unavailable');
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
          debugPrint('Health: extended WEIGHT read failed: $e');
          AppLogger.instance.warn('Health', 'weight historical read failed', {
            'error': e.toString(),
          });
        }
      }

      AppLogger.instance.info('Health', 'readLatestBodyWeightKg', {
        'phase': 'done',
        'weightKg': latest?.kg,
      });
      return latest;
    } catch (e, st) {
      debugPrint('Health: readLatestBodyWeightKg failed: $e\n$st');
      AppLogger.instance.error('Health', 'readLatestBodyWeightKg failed', {
        'error': e.toString(),
      });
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
      AppLogger.instance.warn('Health', 'writeCompletedWorkout failed', {
        'code': e.code,
        'error': e.message,
      });
      // Declined, no Health on this phone, or a workout it won't take:
      // asking again changes nothing.
      return const {'denied', 'unavailable', 'invalid_args'}.contains(e.code)
          ? HealthWriteResult.refused
          : HealthWriteResult.failed;
    } on MissingPluginException {
      return HealthWriteResult.refused;
    }
  }

  static Future<HeartRateZoneProfile?> readHeartRateZoneProfile() async {
    if (!available) return null;
    return _cachedZoneProfileFuture ??= _readHeartRateZoneProfileImpl();
  }

  /// Never prompts: without the resting HR / birth date reads it returns null.
  static Future<HeartRateZoneProfile?> _readHeartRateZoneProfileImpl() async {
    try {
      final health = Health();
      await health.configure();

      final supportedTypes = <HealthDataType>[];
      if (health.isDataTypeAvailable(HealthDataType.RESTING_HEART_RATE)) {
        supportedTypes.add(HealthDataType.RESTING_HEART_RATE);
      }
      if (Platform.isIOS &&
          health.isDataTypeAvailable(HealthDataType.BIRTH_DATE)) {
        supportedTypes.add(HealthDataType.BIRTH_DATE);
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
            debugPrint('Health: extended RESTING_HEART_RATE read failed: $e');
          }
        }
        debugPrint('Health: selected resting HR=$restingHr');
      }

      DateTime? birthDate;
      if (supportedTypes.contains(HealthDataType.BIRTH_DATE)) {
        final birthPoints = await health.getHealthDataFromTypes(
          types: [HealthDataType.BIRTH_DATE],
          startTime: DateTime(1900, 1, 1),
          endTime: now,
        );
        birthDate = _extractBirthDate(birthPoints);
      }

      final ageYears = birthDate != null
          ? _calculateAgeYears(birthDate, now)
          : null;
      final estimatedMaxHr = ageYears != null
          ? (220 - ageYears).clamp(140, 220)
          : 200;
      debugPrint(
        'Health: zone profile ageYears=$ageYears estimatedMaxHr=$estimatedMaxHr birthDate=$birthDate',
      );

      return HeartRateZoneProfile(
        ageYears: ageYears,
        restingHeartRateBpm: restingHr,
        estimatedMaxHeartRateBpm: estimatedMaxHr,
      );
    } catch (e, st) {
      debugPrint('Health: readHeartRateZoneProfile failed: $e\n$st');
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

  static DateTime? _extractBirthDate(List<HealthDataPoint> points) {
    for (final point in points) {
      final from = point.dateFrom;
      if (_looksLikeBirthDate(from)) {
        return DateTime(from.year, from.month, from.day);
      }

      final numeric = _numericValue(point);
      final parsedFromNumeric = _birthDateFromNumeric(numeric);
      if (parsedFromNumeric != null) return parsedFromNumeric;

      final metadata = point.metadata;
      if (metadata != null) {
        final year = _toInt(metadata['year']);
        final month = _toInt(metadata['month']) ?? 1;
        final day = _toInt(metadata['day']) ?? 1;
        if (year != null && year >= 1900 && year <= Clock.now().year) {
          return DateTime(year, month.clamp(1, 12), day.clamp(1, 31));
        }
      }
    }
    return null;
  }

  static bool _looksLikeBirthDate(DateTime dt) {
    final now = Clock.now();
    return dt.year >= 1900 &&
        dt.isBefore(now) &&
        now.difference(dt).inDays > 3650;
  }

  static DateTime? _birthDateFromNumeric(num? value) {
    if (value == null) return null;
    final now = Clock.now();

    if (value >= 1900 && value <= now.year) {
      return DateTime(value.toInt(), 1, 1);
    }
    if (value > 1000000000000) {
      final dt = DateTime.fromMillisecondsSinceEpoch(value.toInt());
      return _looksLikeBirthDate(dt)
          ? DateTime(dt.year, dt.month, dt.day)
          : null;
    }
    if (value > 1000000000) {
      final dt = DateTime.fromMillisecondsSinceEpoch(value.toInt() * 1000);
      return _looksLikeBirthDate(dt)
          ? DateTime(dt.year, dt.month, dt.day)
          : null;
    }
    return null;
  }

  static int? _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static int _calculateAgeYears(DateTime birthDate, DateTime now) {
    var age = now.year - birthDate.year;
    final hadBirthdayThisYear =
        (now.month > birthDate.month) ||
        (now.month == birthDate.month && now.day >= birthDate.day);
    if (!hadBirthdayThisYear) age -= 1;
    return age.clamp(1, 120);
  }
}
