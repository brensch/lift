/// What the server holds that this phone keeps a copy of, so a past workout
/// opens with it: heart rate an account sent whole left out, and who
/// trained in each session. Kept in the account file (`workout_heart_rate`,
/// `session_roster`); filled in the background, best effort.
library;

import 'dart:async';
import 'dart:math';

import 'package:grpc/grpc.dart';

import '../gen/workout/v1/group.pb.dart';
import '../gen/workout/v1/workout.pb.dart';
import 'app_logger.dart';
import 'grpc_client.dart';
import 'multiplayer_service.dart';
import 'workout_service.dart';

class ServerFill {
  ServerFill._();

  static const _tag = 'ServerFill';

  /// Workouts asked of the server a call: it allows 50.
  static const _batch = 50;

  static final _options = CallOptions(timeout: const Duration(seconds: 20));

  static Future<void>? _filling;

  /// Workouts the server said it holds no heart rate for while the app
  /// runs: not asked about again until it is opened again (one ended
  /// within the hour isn't kept as none on the phone yet).
  static final _toldNone = <String>{};

  /// Heart rate for every finished workout this phone keeps none for:
  /// first which the server holds any for (its index alone; the others
  /// are kept as none), then theirs, newest first, a batch at a time. One
  /// run at a time; a run while one is going joins it.
  static Future<void> heartRate(WorkoutServiceWrapper local, GrpcClient grpc) =>
      _filling ??= _heartRate(local, grpc).whenComplete(() => _filling = null);

  static Future<void> _heartRate(
    WorkoutServiceWrapper local,
    GrpcClient grpc,
  ) async {
    try {
      final missing = [
        for (final id in await local.workoutsWithoutHeartRate())
          if (!_toldNone.contains(id)) id,
      ];
      if (missing.isEmpty) return;
      final held = (await grpc.workoutService.listHeartRates(
        ListHeartRatesRequest(),
        options: _options,
      )).workoutIds.toSet();
      final none = [
        for (final id in missing)
          if (!held.contains(id)) id,
      ];
      _toldNone.addAll(none);
      await local.keepHeartRates(none: none);
      final wanted = [
        for (final id in missing)
          if (held.contains(id)) id,
      ];
      for (var i = 0; i < wanted.length; i += _batch) {
        await _fetch(
          local,
          grpc,
          wanted.sublist(i, min(i + _batch, wanted.length)),
          _options,
        );
      }
    } catch (e) {
      AppLogger.instance.warn(_tag, 'heart rate', {'error': e.toString()});
    }
  }

  /// [workoutIds]'s heart rate from the server, kept; one it sends none for
  /// is kept as none.
  static Future<void> _fetch(
    WorkoutServiceWrapper local,
    GrpcClient grpc,
    List<String> workoutIds,
    CallOptions options,
  ) async {
    final sent = (await grpc.workoutService.getHeartRates(
      GetHeartRatesRequest(workoutIds: workoutIds),
      options: options,
    )).heartRates;
    final got = {for (final h in sent) h.workoutId};
    final none = [
      for (final id in workoutIds)
        if (!got.contains(id)) id,
    ];
    _toldNone.addAll(none);
    await local.keepHeartRates(heartRates: sent, none: none);
  }

  /// One workout's heart rate, now, for a page about to open: false if it
  /// couldn't be had within [wait].
  static Future<bool> workoutHeartRate(
    WorkoutServiceWrapper local,
    GrpcClient grpc,
    String workoutId, {
    required Duration wait,
  }) async {
    try {
      await _fetch(local, grpc, [
        workoutId,
      ], CallOptions(timeout: wait)).timeout(wait);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// The server's rosters of [sessionIds], kept. Within [wait] if given.
  static Future<bool> rosters(
    WorkoutServiceWrapper local,
    GrpcClient grpc,
    Iterable<String> sessionIds, {
    Duration? wait,
  }) async {
    final ids = sessionIds.toSet();
    if (ids.isEmpty) return true;
    try {
      Future<List<SessionRoster>> ask() =>
          MultiplayerServiceWrapper(grpc).getSessionRosters(ids);
      final rosters = wait == null ? await ask() : await ask().timeout(wait);
      await local.keepSessionRosters(ids, rosters);
      return true;
    } catch (e) {
      AppLogger.instance.warn(_tag, 'rosters', {'error': e.toString()});
      return false;
    }
  }
}
