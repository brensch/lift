/// The finished workouts this phone still owes Health (Health Connect,
/// Apple Health), kept until each is written.
///
/// A workout is owed the moment it ends, before the write is tried, so a
/// write cut off by the app closing is tried again when it next opens or
/// comes back on screen. Each try builds the write from the workout as the
/// account records it (its times, its sets, the heart rate saved with it),
/// so a retry writes exactly what the first try would have; and Health
/// keeps one copy per workout id, so a retry of a write that did land
/// changes nothing.
///
/// Device storage, not the account: Health is this phone's, and what it
/// holds isn't something the account decided. Keyed per account, like
/// [FirstWorkout], since a workout is looked up in the account it is in.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:fixnum/fixnum.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/clock.dart';
import '../logic/exercise_blocks.dart';
import '../logic/exercises.dart';
import '../logic/heart_rate.dart';
import '../theme/schlift_spec.dart';
import 'app_logger.dart';
import 'health_service.dart';
import 'local_core.dart';
import 'toast.dart';
import 'workout_service.dart';

/// Writes a finished workout into Health.
typedef HealthWriter =
    Future<HealthWriteResult> Function(HealthWorkoutRecord workout);

/// A workout owed to Health, and what its write needs beyond the account.
class OwedHealthSave {
  final String workoutId;

  /// The body weight when it ended, which its calories are counted from:
  /// a retry counts the same calories whatever the weight is by then.
  final double bodyWeightKg;

  /// The writes tried and failed so far.
  final int attempts;

  const OwedHealthSave({
    required this.workoutId,
    required this.bodyWeightKg,
    this.attempts = 0,
  });

  factory OwedHealthSave.fromJson(Map<String, dynamic> json) => OwedHealthSave(
    workoutId: json['workout_id'] as String,
    bodyWeightKg: (json['body_weight_kg'] as num?)?.toDouble() ?? 0,
    attempts: (json['attempts'] as num?)?.toInt() ?? 0,
  );

  Map<String, dynamic> toJson() => {
    'workout_id': workoutId,
    'body_weight_kg': bodyWeightKg,
    'attempts': attempts,
  };
}

class HealthSaves {
  final WorkoutServiceWrapper _service;
  final HealthWriter _write;

  /// After this many failed writes a workout is given up on, so a Health
  /// that never takes it isn't asked forever.
  static const maxAttempts = 10;

  /// How long a write is waited for. Its answer can be lost (the app
  /// paused mid-write), and the writes after it wait their turn: past
  /// this it has failed, and is tried again like any other.
  static const defaultPatience = Duration(minutes: 1);
  final Duration _patience;

  /// Says on screen how a save went.
  final void Function(String message, {required bool ok}) _say;

  HealthSaves(
    this._service, {
    HealthWriter? write,
    Duration patience = defaultPatience,
    void Function(String message, {required bool ok})? say,
  }) : _write = write ?? HealthService.writeCompletedWorkout,
       _patience = patience,
       _say = say ?? _toast;

  /// The flushes in order: one at a time, so a workout is never written
  /// twice at once.
  Future<void> _queue = Future.value();

  /// Done when every flush asked for so far is.
  Future<void> get settled => _queue;

  static String _key(String userId) => 'health_saves_owed_v1.$userId';

  /// The workouts [userId] owes Health on this phone.
  static Future<List<OwedHealthSave>> owed(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return _read(prefs, userId);
  }

  static List<OwedHealthSave> _read(SharedPreferences prefs, String userId) {
    final raw = prefs.getString(_key(userId));
    if (raw == null) return [];
    try {
      return [
        for (final entry in jsonDecode(raw) as List<dynamic>)
          OwedHealthSave.fromJson(entry as Map<String, dynamic>),
      ];
    } catch (e) {
      AppLogger.instance.warn('Health', 'owed saves unreadable', {
        'error': e.toString(),
      });
      return [];
    }
  }

  /// Replace [workoutId]'s entry with [entry], or drop it when null. Read
  /// and written with no wait between, so an entry added meanwhile stays.
  static Future<void> _put(
    SharedPreferences prefs,
    String userId,
    String workoutId,
    OwedHealthSave? entry,
  ) async {
    final all = _read(prefs, userId)
      ..removeWhere((e) => e.workoutId == workoutId);
    if (entry != null) all.add(entry);
    if (all.isEmpty) {
      await prefs.remove(_key(userId));
    } else {
      await prefs.setString(
        _key(userId),
        jsonEncode([for (final e in all) e.toJson()]),
      );
    }
  }

  /// Record that [workoutId], ending, owes Health its write.
  Future<void> owe(
    String userId,
    String workoutId, {
    required double bodyWeightKg,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await _put(
      prefs,
      userId,
      workoutId,
      OwedHealthSave(workoutId: workoutId, bodyWeightKg: bodyWeightKg),
    );
  }

  /// Try every workout [userId] owes Health. How [announce] (the workout
  /// that just ended) went is said on screen. One owed from before is
  /// written without a word, and spoken of only when it is given up on.
  /// [isOpen] is whether [userId]'s is still the account open.
  Future<void> flush(
    String userId, {
    String? announce,
    bool Function()? isOpen,
  }) {
    final asked = Clock.now();
    final next = _queue.then(
      (_) => _flush(userId, announce, asked, isOpen ?? () => true),
    );
    _queue = next.catchError((Object e) {
      AppLogger.instance.error('Health', 'owed saves flush failed', {
        'error': e.toString(),
      });
    });
    return _queue;
  }

  /// How long after a workout ends how its save went is still news: later
  /// (the app left mid-write) it would be said of nothing on screen.
  static const _newsFor = Duration(seconds: 30);

  Future<void> _flush(
    String userId,
    String? announce,
    DateTime asked,
    bool Function() isOpen,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    // The one just ended first: it is the one being waited for.
    final all = _read(prefs, userId);
    final inTurn = [
      ...all.where((o) => o.workoutId == announce),
      ...all.where((o) => o.workoutId != announce),
    ];
    for (final owed in inTurn) {
      // Another account is open: these are looked up in their own.
      if (!isOpen()) return;
      var lost = false;
      var result = HealthWriteResult.failed;
      try {
        final record = await recordFor(
          _service,
          owed.workoutId,
          bodyWeightKg: owed.bodyWeightKg,
        );
        // Not ended yet: owed from just before its end, which comes (or
        // the app closed first, and the workout is still under way).
        if (record == null) continue;
        result = await _write(record).timeout(_patience);
      } on CoreException catch (e) {
        if (!isOpen()) return;
        // Thrown away since it was owed: nothing to write, nothing failed.
        if (e.code == 'not_found') {
          await _put(prefs, userId, owed.workoutId, null);
          continue;
        }
        AppLogger.instance.warn('Health', 'owed save failed', {
          'workoutId': owed.workoutId,
          'error': e.toString(),
        });
      } on StaleAccountError {
        return;
      } catch (e) {
        // No answer in time: it may well have been written.
        lost = e is TimeoutException;
        AppLogger.instance.warn('Health', 'owed save failed', {
          'workoutId': owed.workoutId,
          'error': e.toString(),
        });
      }
      final isNews =
          owed.workoutId == announce &&
          Clock.now().difference(asked) < _newsFor;
      final attempts = owed.attempts + 1;
      final givenUp =
          result == HealthWriteResult.refused ||
          (result == HealthWriteResult.failed && attempts >= maxAttempts);
      if (result == HealthWriteResult.stored || givenUp) {
        await _put(prefs, userId, owed.workoutId, null);
      } else {
        await _put(
          prefs,
          userId,
          owed.workoutId,
          OwedHealthSave(
            workoutId: owed.workoutId,
            bodyWeightKg: owed.bodyWeightKg,
            attempts: attempts,
          ),
        );
      }
      if (result == HealthWriteResult.stored) {
        AppLogger.instance.info('Health', 'owed save written', {
          'workoutId': owed.workoutId,
          'attempts': attempts,
        });
        if (isNews) _say(copy.health.uploaded, ok: true);
      } else if (givenUp || (isNews && !lost)) {
        if (givenUp) {
          AppLogger.instance.warn('Health', 'owed save given up', {
            'workoutId': owed.workoutId,
            'result': result.name,
            'attempts': attempts,
          });
        }
        // Declined, or no Health here: the person knows, and isn't told so
        // after every workout.
        if (result == HealthWriteResult.refused) continue;
        _say(copy.health.uploadFailed, ok: false);
      }
    }
  }

  static void _toast(String message, {required bool ok}) {
    final store = Platform.isIOS
        ? copy.health.storeIos
        : copy.health.storeAndroid;
    showToast(
      msg: message.replaceAll('{store}', store),
      backgroundColor: ok ? schliftSpec.success : schliftSpec.error,
      textColor: schliftSpec.onPrimary,
    );
  }

  /// A workout's name in Health: the lifts done in it, in order; not those
  /// planned and never lifted. Nothing lifted, the workout's own name: a
  /// session in Health is never nameless.
  static String liftedTitle(GetWorkoutResponse response) {
    final done = {
      for (final c in response.completedSets)
        if (c.endedAtMs != Int64.ZERO) c.proposedSetId,
    };
    final sets = List<ProposedSet>.of(response.proposedSets)
      ..sort((a, b) => a.workoutOrder.compareTo(b.workoutOrder));
    final lifted = blocksFromSets(sets)
        .where((b) => b.sets.any((s) => done.contains(s.id)))
        .map((b) => exerciseShortName(b.exercise))
        .join(', ');
    return lifted.isNotEmpty ? lifted : response.workout.name;
  }

  /// [workoutId] as Health is given it, from the account: its start and
  /// end, its lifts for a title, the calories [bodyWeightKg] burned over
  /// it and the heart rate saved with it that falls inside it. Null when
  /// the account has it but not ended: there is nothing to write yet.
  static Future<HealthWorkoutRecord?> recordFor(
    WorkoutServiceWrapper service,
    String workoutId, {
    required double bodyWeightKg,
  }) async {
    final response = await service.getWorkout(workoutId);
    final workout = response.workout;
    if (workout.endedAtMs == Int64.ZERO) return null;
    ExerciseCatalog.learn(response.exercises.map(CatalogExercise.from));
    final startMs = workout.startedAtMs.toInt();
    final endMs = workout.endedAtMs.toInt();

    final title = liftedTitle(response);

    // The beats within the workout, once each, in time order: its end may
    // have been trimmed to shortly after the last set.
    final beats = <int, int>{};
    for (final s in await service.getWorkoutHeartRate(workoutId)) {
      final at = s.sampledAtMs.toInt();
      final bpm = s.bpm.round();
      // No reading a heart can't give: an older watch's 0 may be stored.
      if (at >= startMs && at < endMs && isPlausibleBpm(s.bpm)) {
        beats[at] = bpm;
      }
    }
    final times = beats.keys.toList()..sort();

    return HealthWorkoutRecord(
      workoutId: workout.id,
      startedAtMs: startMs,
      endedAtMs: endMs,
      title: title,
      activeKcal: HealthService.estimateActiveCalories(
        durationMinutes: (endMs - startMs) / 60000,
        bodyWeightKg: bodyWeightKg,
      ),
      heartRateAtMs: times,
      heartRateBpm: [for (final t in times) beats[t]!],
    );
  }
}
