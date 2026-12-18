import 'dart:async';

import 'package:flutter/foundation.dart';

import '../gen/workout/v1/workout.pb.dart' show BodyMeasure, BodyWeightReading;
import '../logic/clock.dart';
import '../services/app_logger.dart';
import '../services/health_service.dart';
import '../services/workout_service.dart';
import 'auth_provider.dart';

/// The person's body: their weight and every one they have had (the
/// account's `BodyWeightMeasured`, entered here or read from Health), and
/// whatever else they measure, each with its readings (`BodyMeasured`).
///
/// The server's profile keeps the latest too, for an app from before the
/// account kept them (on another phone, say): a weight entered goes there
/// as well, and one set there by such an app is carried into the account.
class BodyProvider extends ChangeNotifier {
  final WorkoutServiceWrapper _account;
  final AuthProvider _auth;

  /// Health's weight is read on opening the app, on signing in and at each
  /// workout's start; one sync at a time.
  bool _syncing = false;

  List<BodyWeightReading> _readings = const [];

  /// When a sync last brought a new weight in from Health (unix ms), and
  /// what: the finished workout shows one brought in since it started.
  int _pulledAtMs = 0;
  double _pulledKg = 0;

  /// The weight Health brought in at or after [sinceMs]; null for none.
  double? pulledSince(int sinceMs) =>
      _pulledAtMs >= sinceMs && _pulledKg > 0 ? _pulledKg : null;
  List<BodyMeasure> _measures = const [];

  BodyProvider(this._account, this._auth) {
    // The profile's weight stands in until the account has one.
    _auth.addListener(notifyListeners);
  }

  @override
  void dispose() {
    _auth.removeListener(notifyListeners);
    super.dispose();
  }

  /// The weights, oldest first.
  List<BodyWeightReading> get readings => _readings;

  /// What else they measure, in the order they added it.
  List<BodyMeasure> get measures => _measures;

  /// The person's weight in kg (0: none yet): the account's latest, or
  /// until it has one, the profile's.
  double get kg => _readings.isNotEmpty
      ? _readings.last.weightKg.toDouble()
      : _auth.bodyWeightKg;

  /// Read the account's readings again.
  Future<void> load() async {
    try {
      _readings = await _account.getBodyWeight();
      _measures = await _account.getBodyMeasures();
      notifyListeners();
    } on StaleAccountError {
      // Another account opened meanwhile: it loads its own.
    } catch (e) {
      AppLogger.instance.warn('BodyWeight', 'load failed', {
        'error': e.toString(),
      });
    }
  }

  void clear() {
    _readings = const [];
    _pulledAtMs = 0;
    _pulledKg = 0;
    _measures = const [];
    notifyListeners();
  }

  /// A weight the person entered, tapped at [atMs]: it always counts. Onto
  /// the profile too, unless the caller sends it there itself
  /// ([toProfile] false). Throws when the account won't take it.
  Future<void> enter(
    double kg, {
    required int atMs,
    bool toProfile = true,
  }) async {
    await _account.recordBodyWeight(kg, measuredAtMs: atMs);
    await load();
    if (toProfile) await _auth.saveBodyWeight(kg);
  }

  /// What the person measured at [atMs] (the tap): the weight in kg (null:
  /// not weighed), onto the profile too, and the measures' values by id.
  /// Throws when the account won't take it, and then records none of it.
  Future<void> record({
    required int atMs,
    double? weightKg,
    Map<String, double> values = const {},
  }) async {
    await _account.recordMeasurements(
      measuredAtMs: atMs,
      weightKg: weightKg,
      values: values,
    );
    await load();
    // Not waited for: the profile changing refreshes the router, which
    // must find the Record page already closed, or it opens it again.
    if (weightKg != null) unawaited(_auth.saveBodyWeight(weightKg));
  }

  /// Start measuring something: its id.
  Future<String> addMeasure(String name, String unit) async {
    final id = await _account.addBodyMeasure(name, unit);
    await load();
    return id;
  }

  Future<void> editMeasure(String id, String name, String unit) async {
    await _account.editBodyMeasure(id, name, unit);
    await load();
  }

  Future<void> removeMeasure(String id) async {
    await _account.removeBodyMeasure(id);
    await load();
  }

  /// Health's latest weight into the account, when it was measured after
  /// the latest the account has (so a reading that hasn't changed is
  /// never recorded again), and onto the profile by the profile's own
  /// rule. First, a weight the profile has that the account doesn't.
  Future<BodyWeightSync> syncFromHealth() async {
    if (_syncing) return const BodyWeightSyncFailed();
    _syncing = true;
    try {
      // Against what the account holds now.
      await load();
      await _carryOverProfile();
      final health = await HealthService.readLatestBodyWeight();
      if (health == null) return const BodyWeightNotInHealth();
      final recorded = await _account.recordBodyWeight(
        health.kg,
        measuredAtMs: health.measuredAt.millisecondsSinceEpoch,
        fromHealth: true,
        ifNewer: true,
      );
      if (recorded) {
        _pulledAtMs = Clock.nowMs();
        _pulledKg = health.kg;
        await load();
      }
      final profile = await _auth.offerHealthWeight(health);
      AppLogger.instance.info('BodyWeight', 'health sync', {
        'recorded': recorded,
        'profile': profile.runtimeType.toString(),
      });
      return recorded
          ? BodyWeightSynced(health.kg)
          : BodyWeightYoursIsNewer(kg);
    } catch (e) {
      AppLogger.instance.warn('BodyWeight', 'health sync failed', {
        'error': e.toString(),
      });
      return const BodyWeightSyncFailed();
    } finally {
      _syncing = false;
    }
  }

  /// The profile's weight into the account, when it is a different weight
  /// set after the account's latest: one an older app set. The same weight
  /// is what this app put there itself.
  Future<void> _carryOverProfile() async {
    await _auth.profileLoaded;
    final profileKg = _auth.bodyWeightKg;
    if (profileKg <= 0) return;
    final latest = _readings.isEmpty ? null : _readings.last;
    if (latest != null && (latest.weightKg - profileKg).abs() < 0.05) return;
    // Set before the server kept when: as old as the account.
    final setAtMs = _auth.bodyWeightSetAtMs > 0
        ? _auth.bodyWeightSetAtMs
        : _auth.createdAtMs;
    if (setAtMs <= 0) return;
    final recorded = await _account.recordBodyWeight(
      profileKg,
      measuredAtMs: setAtMs,
      ifNewer: true,
    );
    if (recorded) await load();
  }
}
